-- Consortium (ig_consortium) Lua bridge & helper module for X4: Foundations 9.00
-- Optional runtime hooks for Extra UI API (ws_3839783822) and Lua Log API (ws_3823580916).
-- Hard dependencies: none beyond sn_mod_support_apis (Lua Loader / Simple Menu / Interact Menu).

local okFfi, ffi = pcall(require, "ffi")
local C = okFfi and ffi.C or nil

if okFfi and ffi then
  pcall(ffi.cdef, [[
    double GetCurrentGameTime(void);
  ]])
end

local Consortium = {
  version = "0.7.7",
  hasExtraUI = false,
  hasLuaLog = false,
}

local function safeLog(msg)
  local line = "[IG_Consortium] " .. tostring(msg)
  if type(UIInfo) == "function" then
    pcall(UIInfo, line)
  elseif Consortium.hasLuaLog and type(LuaLog) == "table" and type(LuaLog.Info) == "function" then
    pcall(LuaLog.Info, "ig_consortium", line)
  elseif type(DebugError) == "function" then
    DebugError(line)
  end
end

local function onRequestProbe()
  Consortium.hasExtraUI = (type(ExtraUI) == "table" and type(ExtraUI.GetEconomyTradeLog) == "function")
  Consortium.hasLuaLog = (type(UIInfo) == "function") or (type(LuaLog) == "table" and type(LuaLog.Info) == "function")
  local status = string.format("extraui=%s,lualog=%s,ver=%s",
    tostring(Consortium.hasExtraUI),
    tostring(Consortium.hasLuaLog),
    Consortium.version)
  if type(AddUITriggeredEvent) == "function" then
    AddUITriggeredEvent("IG_Consortium", "BridgeReady", status)
    AddUITriggeredEvent("IG_Consortium", "ExtraUIState", Consortium.hasExtraUI and "1" or "0")
  end
end

local function idKey(v)
  if v == nil or v == 0 then return nil end
  local s = tostring(v):gsub("[UuLl]+$", "")
  if s == "" or s == "0" then return nil end
  return s
end

local function onRequestStationTrades(_, param)
  local ok, err = pcall(function()
    Consortium.hasExtraUI = (type(ExtraUI) == "table" and type(ExtraUI.GetEconomyTradeLog) == "function")
    local okTime, now = false, nil
    if C ~= nil then
      okTime, now = pcall(function() return C.GetCurrentGameTime() end)
    end
    if not Consortium.hasExtraUI or not okTime or type(now) ~= "number" then
      if type(AddUITriggeredEvent) == "function" then
        AddUITriggeredEvent("IG_Consortium", "StationTrades", "unavailable")
      end
      return
    end

    local function toIdPair(val)
      if val == nil or val == 0 then return nil, nil end
      local raw = nil
      if type(val) == "number" then
        raw = val
      elseif type(ConvertStringTo64Bit) == "function" then
        local okS, resS = pcall(ConvertStringTo64Bit, tostring(val))
        if okS and resS ~= nil and resS ~= 0 then raw = resS end
      end
      if raw == nil and type(ConvertIDTo64Bit) == "function" then
        local okI, resI = pcall(ConvertIDTo64Bit, val)
        if okI and resI ~= nil and resI ~= 0 then raw = resI end
      end
      if raw == nil then raw = val end
      local k = idKey(raw)
      if k == nil then return nil, nil end
      return tonumber(raw) or raw, k
    end

    local stRaw, stKey = toIdPair(param)

    if not stKey then
      if type(AddUITriggeredEvent) == "function" then
        AddUITriggeredEvent("IG_Consortium", "StationTrades", "empty")
      end
      return
    end

    local bsRaw, bsKey = nil, nil
    if type(GetComponentData) == "function" then
      local okBs, bsId = pcall(GetComponentData, param, "buildstorage")
      if okBs and bsId ~= nil and bsId ~= 0 then
        bsRaw, bsKey = toIdPair(bsId)
      end
    end

    local function matchesTarget(id)
      if id == nil or id == 0 then return false end
      local numId = tonumber(id)
      if (stRaw ~= nil and (id == stRaw or (numId ~= nil and numId == stRaw)))
        or (bsRaw ~= nil and (id == bsRaw or (numId ~= nil and numId == bsRaw))) then
        return true
      end
      local k = idKey(id)
      return k ~= nil and (k == stKey or (bsKey ~= nil and k == bsKey))
    end

    local startTime = math.max(0, now - 3600)
    local salesCnt, salesCr = 0, 0
    local buysCnt, buysCr = 0, 0
    local recent = {}

    local function onTrade(_, ware, buyerId, sellerId, priceCents, amount)
      local isSale = matchesTarget(sellerId)
      local isBuy = matchesTarget(buyerId)
      if not isSale and not isBuy then
        return
      end
      local amt = tonumber(amount) or 0
      local pCents = tonumber(priceCents) or 0
      local cr = math.floor((pCents * amt) / 100)
      if isSale then
        salesCnt = salesCnt + 1
        salesCr = salesCr + cr
      end
      if isBuy then
        buysCnt = buysCnt + 1
        buysCr = buysCr + cr
      end
      table.insert(recent, {
        dir = isSale and "S" or "B",
        ware = tostring(ware or "?"),
        amount = amt,
        cr = cr,
      })
      if #recent > 4 then
        table.remove(recent, 1)
      end
    end

    local read, _ = ExtraUI.GetEconomyTradeLog(onTrade, startTime)
    if read == nil then
      if type(AddUITriggeredEvent) == "function" then
        AddUITriggeredEvent("IG_Consortium", "StationTrades", "unavailable")
      end
      return
    end

    if salesCnt == 0 and buysCnt == 0 then
      if type(AddUITriggeredEvent) == "function" then
        AddUITriggeredEvent("IG_Consortium", "StationTrades", "empty")
      end
      return
    end

    local parts = {}
    for i = #recent, 1, -1 do
      local item = recent[i]
      local wName = item.ware
      if type(GetWareData) == "function" then
        local wok, resolved = pcall(GetWareData, item.ware, "name")
        if wok and type(resolved) == "string" and resolved ~= "" then
          wName = resolved
        end
      end
      parts[#parts + 1] = string.format("[%s] %d %s", item.dir, item.amount, wName)
    end

    local summary = string.format("60m: +%d (%d Cr) / -%d (%d Cr) | %s",
      salesCnt, salesCr, buysCnt, buysCr, table.concat(parts, "; "))
    if type(AddUITriggeredEvent) == "function" then
      AddUITriggeredEvent("IG_Consortium", "StationTrades", summary)
    end
  end)

  if not ok then
    safeLog("RequestStationTrades error: " .. tostring(err))
    if type(AddUITriggeredEvent) == "function" then
      AddUITriggeredEvent("IG_Consortium", "StationTrades", "unavailable")
    end
  end
end

local function init()
  if type(RegisterEvent) == "function" then
    RegisterEvent("IG_Consortium.Probe", function(_, _) onRequestProbe() end)
    RegisterEvent("IG_Consortium.Log", function(_, param) safeLog(param) end)
    RegisterEvent("IG_Consortium.RequestStationTrades", onRequestStationTrades)
  end

  Consortium.hasExtraUI = (type(ExtraUI) == "table" and type(ExtraUI.GetEconomyTradeLog) == "function")
  Consortium.hasLuaLog = (type(UIInfo) == "function") or (type(LuaLog) == "table" and type(LuaLog.Info) == "function")
  onRequestProbe()
  safeLog("Lua bridge initialized (v" .. Consortium.version .. ", ExtraUI=" .. tostring(Consortium.hasExtraUI) .. ", LuaLog=" .. tostring(Consortium.hasLuaLog) .. ")")
end

Consortium.safeLog = safeLog

if type(Register_Require_With_Init) == "function" then
  Register_Require_With_Init("extensions.ig_consortium.ui.ig_consortium", Consortium, init)
elseif type(Register_OnLoad_Init) == "function" then
  Register_OnLoad_Init(init, "ig_consortium")
else
  init()
end
