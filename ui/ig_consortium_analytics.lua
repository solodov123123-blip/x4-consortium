-- Consortium (ig_consortium) Unified Native X4 Helper UI (v0.7.7)
-- Combines the full Consortium Terminal (Exchange, Portfolio/IPO, Senate,
-- Auctions/Tenders, Settings) and all 4 Analytics & Charts sub-tabs
-- (Macro & Fund, Influence Race, Station Dynamics, Cross-Holdings Network)
-- in one native X4 9.00 Helper window styled after vanilla X4 menus.

local okFfi, ffi = pcall(require, "ffi")
local C = okFfi and ffi.C or nil

if okFfi and ffi then
  pcall(ffi.cdef, [[
    typedef uint64_t UniverseID;
    UniverseID GetPlayerID(void);
  ]])
end

local PAGE = 998422
local BB_UI = "$IG_CON_UI"
local BB_ANALYTICS = "$IG_CON_Analytics"
local TOP_LEVEL_ID = "ig_consortium"

local config = {
  infoLayer = 4,
  minGraphHeight = 110,
}

local MAIN_TABS = {
  { id = "exchange",  icon = "mapst_objectlist",    textId = 1101 },
  { id = "portfolio", icon = "mapst_propertyowned", textId = 1102 },
  { id = "council",   icon = "mapst_diplomacy",     textId = 1103 },
  { id = "auctions",  icon = "mapst_mission_offers",textId = 1104 },
  { id = "analytics", icon = "mapst_information",   textId = 2101 },
  { id = "news",      icon = "mapst_events",        textId = 1106 },
  { id = "settings",  icon = "menu_options",        textId = 1105 },
  { id = "guide",     icon = "menu_questionmark",   textId = 1107 },
}

local ANALYTICS_TABS = {
  { id = "macro",     textId = 2104 },
  { id = "influence", textId = 2105 },
  { id = "station",   textId = 2106 },
  { id = "network",   textId = 2107 },
}

local MACRO_SERIES = {
  { key = "fundM",  textId = 2110, colorKey = "graph_data_5" },
  { key = "portM",  textId = 2111, colorKey = "graph_data_4" },
  { key = "bondsM", textId = 2112, colorKey = "transactionlog_graph_data" },
  { key = "loanM",  textId = 2113, colorKey = "graph_data_1" },
}

local menu = {
  name = "IG_ConsortiumAnalyticsMenu",
  updateInterval = 0.2,
  open = false,
  tab = "exchange",
  subTab = "macro",
  view = nil,
  infoFrame = nil,
  selectedStationKey = "",
  newsFilter = "all",
  hiddenMacro = {},
  selectedMembers = nil,
  refreshQueued = false,
}

local state = {
  playerId = 0,
  isV9 = true,
  showTopLevelBtn = true,
}

-- ---------------------------------------------------------------------------
-- Safe helpers & formatting
-- ---------------------------------------------------------------------------

local function safeLog(msg)
  local line = "[IG_Consortium UI] " .. tostring(msg)
  if type(UIInfo) == "function" then
    pcall(UIInfo, line)
  elseif type(LuaLog) == "table" and type(LuaLog.Info) == "function" then
    pcall(LuaLog.Info, "ig_consortium", line)
  elseif type(DebugError) == "function" then
    DebugError(line)
  end
end

local function safeErr(msg)
  local line = "[IG_Consortium UI] ERROR: " .. tostring(msg)
  if type(UIError) == "function" then
    pcall(UIError, line)
  elseif type(DebugError) == "function" then
    DebugError(line)
  end
end

local function emitCmd(control, param)
  if type(AddUITriggeredEvent) == "function" then
    local arg = (param == nil) and "" or param
    if type(arg) ~= "number" and type(arg) ~= "string" then
      arg = tostring(arg)
    end
    AddUITriggeredEvent("IG_Consortium", control, arg)
  end
end

local function t(id)
  if type(ReadText) == "function" then
    local ok, s = pcall(ReadText, PAGE, id)
    if ok and type(s) == "string" and s ~= "" then
      return s
    end
  end
  return "#" .. tostring(id)
end

local function tf(id, ...)
  local fmt = t(id)
  local ok, res = pcall(string.format, fmt, ...)
  if ok then
    return res
  end
  return fmt
end

local function isFinite(n)
  return type(n) == "number" and n == n and n > -1e300 and n < 1e300
end

local function num(v, fallback)
  local n = tonumber(v)
  if not isFinite(n) then return fallback or 0 end
  return n
end

local function fmtNum(val, decimals)
  local n = num(val, 0)
  if decimals == 0 then
    return string.format("%.0f", n)
  end
  return string.format("%." .. tostring(decimals or 1) .. "f", n)
end

local function fmtCrShort(cr)
  local n = num(cr, 0)
  local sign = ""
  if n < 0 then
    sign = "-"
    n = -n
  end
  if n >= 1e9 then
    return string.format("%s%.2fB Cr", sign, n / 1e9)
  elseif n >= 1e6 then
    return string.format("%s%.1fM Cr", sign, n / 1e6)
  elseif n >= 1e3 then
    return string.format("%s%.0fK Cr", sign, n / 1e3)
  end
  return string.format("%s%.0f Cr", sign, n)
end

local function fmtCrNoUnit(cr)
  return (fmtCrShort(cr):gsub(" Cr$", ""))
end

local function fmtCountdown(sec)
  local s = math.max(0, math.floor(num(sec, 0)))
  local m = math.floor(s / 60)
  local rem = s % 60
  return string.format("%02d:%02d", m, rem)
end

local function colorOf(key, fallback)
  if type(Color) == "table" then
    if Color[key] then return Color[key] end
    if fallback and Color[fallback] then return Color[fallback] end
    if Color["text_normal"] then return Color["text_normal"] end
  end
  return { r = 220, g = 220, b = 220, a = 100, glow = 0 }
end

local function copyColor(c, alphaOverride)
  return {
    r = c.r or 220,
    g = c.g or 220,
    b = c.b or 220,
    a = alphaOverride or c.a or 100,
    glow = c.glow or 0,
  }
end

local function panelBg()
  return colorOf("table_background_3d_editor", "frame_background_semitransparent")
end

local function ratingColor(rating)
  if rating == "AAA" or rating == "AA" then
    return colorOf("text_positive")
  elseif rating == "A" or rating == "BBB" then
    return colorOf("text_normal")
  elseif rating == "BB" or rating == "B" then
    return colorOf("text_warning")
  end
  return colorOf("text_negative")
end

local function factionColor(factionId, fallbackIdx)
  if factionId == "player" then
    return colorOf("graph_data_4", "text_positive")
  end
  if type(GetFactionData) == "function" and factionId and factionId ~= "" then
    local ok, c = pcall(GetFactionData, factionId, "color")
    if ok and type(c) == "table" and type(c.r) == "number" then
      local r, g, b = c.r, c.g, c.b
      if (r + g + b) < 130 then
        r = math.min(255, r + 65)
        g = math.min(255, g + 65)
        b = math.min(255, b + 65)
      end
      return { r = r, g = g, b = b, a = 100, glow = 0.2 }
    end
  end
  local slot = (((num(fallbackIdx, 1)) - 1) % 8) + 1
  return colorOf("graph_data_" .. tostring(slot), "text_normal")
end

local function wareIcon(wareId)
  if type(GetWareData) == "function" and wareId and wareId ~= "" then
    local ok, icon = pcall(GetWareData, wareId, "icon")
    if ok and type(icon) == "string" and icon ~= "" then
      return icon
    end
  end
  return nil
end

local function rowHApprox()
  return math.max(18, Helper.scaleY(Helper.standardTextHeight) + Helper.borderSize)
end

local function showStationOnMap(comp)
  if comp == nil then return end
  if type(ConvertIDTo64Bit) ~= "function" then return end
  local okId, id64 = pcall(ConvertIDTo64Bit, comp)
  if not okId or id64 == nil or id64 == 0 then return end
  if type(IsValidComponent) == "function" then
    local okVal, valid = pcall(IsValidComponent, id64)
    if not okVal or not valid then return end
  end
  local luaId = (type(ConvertStringToLuaID) == "function") and ConvertStringToLuaID(tostring(id64)) or comp
  Helper.closeMenuAndOpenNewMenu(menu, "MapMenu", { 0, 0, true, luaId })
  menu.cleanup()
end

-- ---------------------------------------------------------------------------
-- Graph axis math (hardened against NaN/zero/inverted bounds)
-- ---------------------------------------------------------------------------

local function niceStep(span, targetTicks)
  local s = math.abs(num(span, 0))
  if s <= 1e-6 then return 1 end
  local ticks = math.max(2, num(targetTicks, 6))
  local raw = s / ticks
  local mag = 10 ^ math.floor(math.log(raw) / math.log(10))
  if not isFinite(mag) or mag <= 0 then return 1 end
  local norm = raw / mag
  local mult
  if norm <= 1 then
    mult = 1
  elseif norm <= 2 then
    mult = 2
  elseif norm <= 2.5 then
    mult = 2.5
  elseif norm <= 5 then
    mult = 5
  else
    mult = 10
  end
  local step = mult * mag
  if not isFinite(step) or step <= 0 then return 1 end
  return step
end

local function niceAxisRange(minVal, maxVal, allowNegative, targetTicks)
  local lo = num(minVal, 0)
  local hi = num(maxVal, 0)
  if lo > hi then lo, hi = hi, lo end
  if not allowNegative and lo < 0 then lo = 0 end
  if math.abs(hi - lo) < 0.001 then
    if hi == 0 then
      lo = allowNegative and -1 or 0
      hi = 2
    else
      local pad = math.max(math.abs(hi) * 0.25, 1)
      lo = allowNegative and (lo - pad) or math.max(0, lo - pad)
      hi = hi + pad
    end
  end
  local step = niceStep(hi - lo, targetTicks or 5)
  local axisStart = math.floor(lo / step) * step
  local axisEnd = math.ceil(hi / step) * step
  if not allowNegative and axisStart < 0 then axisStart = 0 end
  if axisEnd <= axisStart then axisEnd = axisStart + step end
  return axisStart, axisEnd, step
end

local function xAxisBounds(cycles)
  if type(cycles) ~= "table" or #cycles == 0 then
    return 0, 2, 1
  end
  local minC = num(cycles[1], 0)
  local maxC = minC
  for i = 2, #cycles do
    local c = num(cycles[i], minC)
    if c < minC then minC = c end
    if c > maxC then maxC = c end
  end
  if maxC <= minC then
    return math.max(0, minC - 1), maxC + 1, 1
  end
  local step = math.max(1, math.floor(niceStep(maxC - minC, 8) + 0.5))
  return minC, maxC, step
end

local function applyGraphAxes(graph, xStart, xEnd, xStep, yStart, yEnd, yStep, xLabel, yLabel)
  if xEnd <= xStart then xEnd = xStart + 1 end
  if yEnd <= yStart then yEnd = yStart + 1 end
  local xProps = {
    startvalue = xStart,
    endvalue = xEnd,
    granularity = math.max(0.1, num(xStep, 1)),
    offset = 0,
    gridcolor = colorOf("graph_grid"),
  }
  local yProps = {
    startvalue = yStart,
    endvalue = yEnd,
    granularity = math.max(0.01, num(yStep, 1)),
    offset = 0,
    gridcolor = colorOf("graph_grid"),
  }
  graph:setXAxis(xProps)
  if xLabel and xLabel ~= "" then
    graph:setXAxisLabel(xLabel, { fontsize = 9 })
  end
  graph:setYAxis(yProps)
  if yLabel and yLabel ~= "" then
    graph:setYAxisLabel(yLabel, { fontsize = 9 })
  end
end

local function safeAddGraphTable(tabOrder, x, y, w, h, title, buildFn)
  local tbl = menu.infoFrame:addTable(1, {
    tabOrder = tabOrder,
    x = x,
    y = y,
    width = w,
    reserveScrollBar = false,
    highlightMode = "off",
    backgroundID = "solid",
    backgroundColor = panelBg(),
  })
  local tRow = tbl:addRow(false, { fixed = true, bgColor = colorOf("row_background_blue") })
  tRow[1]:createText(title, Helper.headerRowCenteredProperties)
  local hdrH = math.max(rowHApprox(), Helper.scaleY(Helper.headerRow1Height or 20) + Helper.borderSize)
  local gH = math.max(80, math.floor(h - hdrH - Helper.borderSize))
  local gRow = tbl:addRow(false, { fixed = true })
  local ok, err = pcall(function()
    local graph = gRow[1]:createGraph({ height = gH, scaling = false })
    buildFn(graph)
  end)
  if not ok then
    safeErr("Graph error [" .. tostring(title) .. "]: " .. tostring(err))
    local errTbl = menu.infoFrame:addTable(1, {
      tabOrder = tabOrder + 100,
      x = x,
      y = y + hdrH + Helper.borderSize,
      width = w,
      reserveScrollBar = false,
      highlightMode = "off",
      backgroundID = "solid",
      backgroundColor = panelBg(),
    })
    local er = errTbl:addRow(false, {})
    er[1]:createText(t(2172), { halign = "center", wordwrap = true, color = colorOf("text_negative") })
  end
  return tbl
end

local function addSectionHeader(ftable, cols, text, bgKey, isFixed)
  local fixed = (isFixed ~= nil) and isFixed or (#ftable.rows == 0)
  local row = ftable:addRow(false, { fixed = fixed, bgColor = colorOf(bgKey or "row_background_blue") })
  row[1]:setColSpan(cols):createText(text, Helper.headerRowCenteredProperties)
  return row
end

local function addNoticeRow(ftable, cols, text, colOverride)
  local row = ftable:addRow(false, { bgColor = colorOf("row_background_unselectable") })
  row[1]:setColSpan(cols):createText(text, { halign = "center", wordwrap = true, color = colOverride or colorOf("text_inactive") })
  return row
end

local function addPanelTable(cols, opts)
  opts = opts or {}
  if opts.highlightMode == nil then opts.highlightMode = "off" end
  if opts.backgroundID == nil then opts.backgroundID = "solid" end
  if opts.backgroundColor == nil then opts.backgroundColor = panelBg() end
  return menu.infoFrame:addTable(cols, opts)
end

-- ---------------------------------------------------------------------------
-- Snapshot parsing (GetNPCBlackboard strips leading '$' from MD keys)
-- ---------------------------------------------------------------------------

local function resolvePlayerId()
  if state.playerId ~= 0 then return state.playerId end
  if C ~= nil then
    local okRaw, rawId = pcall(function() return C.GetPlayerID() end)
    if okRaw and rawId ~= nil and rawId ~= 0 then
      local okConv, res = pcall(ConvertStringTo64Bit, tostring(rawId))
      if okConv and res ~= nil and res ~= 0 then
        state.playerId = res
      end
    end
  end
  return state.playerId
end

local function countVisibleTopLevel()
  if not (Helper and type(Helper.topLevelMenus) == "table" and type(Helper.checkTopLevelConditions) == "function") then
    return 0
  end
  local shown = 0
  for _, entry in ipairs(Helper.topLevelMenus) do
    local ok, vis = pcall(Helper.checkTopLevelConditions, entry)
    if ok and vis then
      shown = shown + 1
    end
  end
  return shown
end

-- Vanilla Helper.createTopLevelTab builds a single row of (shown + 2) columns;
-- exceeding Helper.maxTableCols crashes top-level menus unless scrolling is enabled.
local function ensureTopLevelOverflowSafe()
  local cfg = Helper and Helper.topLevelConfig or nil
  if not cfg then return end
  local maxShown = (Helper.maxTableCols or 13) - 2
  local shown = countVisibleTopLevel()
  if shown > maxShown then
    if not cfg.scrolling then
      cfg.scrolling = true
      cfg.igConsortiumScrolling = true
    end
  elseif cfg.igConsortiumScrolling then
    cfg.scrolling = false
    cfg.igConsortiumScrolling = nil
  end
end

local function registerTopLevelEntry()
  if not (Helper and type(Helper.topLevelMenus) == "table") then
    return false
  end
  local list = Helper.topLevelMenus
  local pos = #list + 1
  for i, entry in ipairs(list) do
    if entry.id == TOP_LEVEL_ID then
      ensureTopLevelOverflowSafe()
      return true
    end
    if entry.id == "map" then
      pos = i + 1
    end
  end
  table.insert(list, pos, {
    id = TOP_LEVEL_ID,
    name = t(1001),
    icon = "mapst_embassyaction",
    shortcut = "",
    menu = menu.name,
    helpOverlayID = "toplevel_ig_consortium",
    helpOverlayText = t(1920),
    param = { 0, 0, "toplevel" },
  })
  ensureTopLevelOverflowSafe()
  return true
end

local function unregisterTopLevelEntry()
  if not (Helper and type(Helper.topLevelMenus) == "table") then
    return false
  end
  local list = Helper.topLevelMenus
  for i = #list, 1, -1 do
    if list[i].id == TOP_LEVEL_ID then
      table.remove(list, i)
    end
  end
  ensureTopLevelOverflowSafe()
  return true
end

local function applyTopLevelToggle(show)
  state.showTopLevelBtn = show and true or false
  if state.showTopLevelBtn then
    pcall(registerTopLevelEntry)
  else
    pcall(unregisterTopLevelEntry)
  end
end

local function loadSnapshot()
  resolvePlayerId()
  if state.playerId == 0 or type(GetNPCBlackboard) ~= "function" then
    safeErr("loadSnapshot: playerId=" .. tostring(state.playerId) .. " GetNPCBlackboard=" .. type(GetNPCBlackboard))
    return nil
  end
  local okBb, raw = pcall(GetNPCBlackboard, state.playerId, BB_UI)
  if not okBb or type(raw) ~= "table" then
    local okOld, oldRaw = pcall(GetNPCBlackboard, state.playerId, BB_ANALYTICS)
    if not okOld or type(oldRaw) ~= "table" then
      safeErr("loadSnapshot: blackboard missing (okBb=" .. tostring(okBb) .. ", type=" .. type(raw) .. ", okOld=" .. tostring(okOld) .. ")")
      return nil
    end
    safeLog("loadSnapshot: using legacy BB_ANALYTICS fallback")
    raw = oldRaw
    raw.tab = "analytics"
    raw.analyticsSubTab = raw.startTab or "macro"
    raw.analyticsStations = raw.stations or {}
    raw.selectedAnalyticsStationKey = raw.selectedStationKey or ""
  else
    safeLog("loadSnapshot: BB_UI loaded tab=" .. tostring(raw.tab) .. " ex=" .. tostring(type(raw.exchangeStations) == "table" and #raw.exchangeStations or 0))
  end

  local view = {
    cycle = num(raw.cycle, 0),
    tab = tostring(raw.tab or "exchange"),
    analyticsSubTab = tostring(raw.analyticsSubTab or raw.startTab or "macro"),
    focusMode = num(raw.focusMode, 0),
    tier = num(raw.tier, 1),
    tierText = tostring(raw.tierText or ""),
    playerInfPct = num(raw.playerInfPct, 0),
    playerRank = num(raw.playerRank, 0),
    portfolioCr = num(raw.portfolioCr, 0),
    playerMoneyCr = num(raw.playerMoneyCr, 0),
    fundCr = num(raw.fundCr, 0),
    clearingFeePct = num(raw.clearingFeePct, 2),
    memberCount = num(raw.memberCount, 0),
    playerMember = num(raw.playerMember, 0),
    senateMinInfPct = num(raw.senateMinInfPct, 5),
    senateUnlocked = num(raw.senateUnlocked, 0),
    playerStatusText = tostring(raw.playerStatusText or ""),
    isApplicant = num(raw.isApplicant, 0),
    entryDepositCr = num(raw.entryDepositCr, 1000000),
    antitrustActive = num(raw.antitrustActive, 0),
    antitrustSurchargePct = num(raw.antitrustSurchargePct, 0),
    antitrustLeaderIsPlayer = num(raw.antitrustLeaderIsPlayer, 0),
    statusMsg = tostring(raw.statusMsg or ""),
    shareStep = num(raw.shareStep, 10),
    hasExtraUI = num(raw.hasExtraUI, 0),
    stationCount = num(raw.stationCount, 0),
    ownedStakesCount = num(raw.ownedStakesCount, 0),
    auctionCount = num(raw.auctionCount, 0),
    lastDivNetCr = num(raw.lastDivNetCr, 0),
    enabled = num(raw.enabled, 1),
    cycleMinutes = num(raw.cycleMinutes, 15),
    nextCycleSec = num(raw.nextCycleSec, 0),
    notifyPlayer = num(raw.notifyPlayer, 1),
    debugLog = num(raw.debugLog, 0),
    warShock = num(raw.warShock, 1),
    antitrustEnabled = num(raw.antitrustEnabled, 1),
    useSimpleFallback = num(raw.useSimpleFallback, 0),
    showTopLevelBtn = num(raw.showTopLevelBtn, 1),
    bridgeStatus = tostring(raw.bridgeStatus or "pending"),
    filter = tostring(raw.filter or "all"),
    factionFilterId = tostring(raw.factionFilterId or ""),
    factionFilterName = tostring(raw.factionFilterName or t(1301)),
    sortMode = tostring(raw.sortMode or "cap"),
    page = num(raw.page, 1),
    maxPage = math.max(1, num(raw.maxPage, 1)),
    totalMatches = num(raw.totalMatches, 0),
    exchangeStations = {},
    selectedStation = raw.selectedStation or { has = 0 },
    portfolio = raw.portfolio or {},
    council = raw.council or {},
    members = {},
    auctions = raw.auctions or {},
    contracts = raw.contracts or {},
    fundM = num(raw.fundM, 0),
    portM = num(raw.portM, 0),
    divK = num(raw.divK, 0),
    bondsM = num(raw.bondsM, 0),
    loanM = num(raw.loanM, 0),
    macroHist = {},
    edges = {},
    wars = {},
    newsFeed = {},
    analyticsStations = {},
    selectedAnalyticsStationKey = tostring(raw.selectedAnalyticsStationKey or raw.selectedStationKey or ""),
  }

  local wantTop = (view.showTopLevelBtn == 1)
  if wantTop ~= state.showTopLevelBtn then
    applyTopLevelToggle(wantTop)
  end

  for _, n in ipairs(raw.newsFeed or {}) do
    view.newsFeed[#view.newsFeed + 1] = {
      cycle = num(n.cycle, 0),
      tone = tostring(n.tone or "neutral"),
      cat = tostring(n.cat or "price"),
      text = tostring(n.text or ""),
      stationKey = tostring(n.stationKey or ""),
      stationName = tostring(n.stationName or ""),
      deltaPct = num(n.deltaPct, 0),
      comp = n.comp,
    }
  end

  for _, st in ipairs(raw.exchangeStations or {}) do
    view.exchangeStations[#view.exchangeStations + 1] = st
  end

  for _, pt in ipairs(raw.macroHist or {}) do
    local facs = {}
    for _, fp in ipairs(pt.facs or {}) do
      local fid = tostring(fp.id or "")
      if fid ~= "" then
        facs[fid] = { pct = num(fp.pct, 0), pts = num(fp.pts, 0) }
      end
    end
    view.macroHist[#view.macroHist + 1] = {
      c = num(pt.c, 0),
      fundM = num(pt.fundM, 0),
      portM = num(pt.portM, 0),
      divK = num(pt.divK, 0),
      bondsM = num(pt.bondsM, 0),
      loanM = num(pt.loanM, 0),
      pInf = num(pt.pInf, 0),
      facs = facs,
    }
  end

  for _, m in ipairs(raw.members or {}) do
    view.members[#view.members + 1] = {
      id = tostring(m.id or ""),
      name = tostring(m.name or "?"),
      bloc = tostring(m.bloc or "independent"),
      blocText = tostring(m.blocText or ""),
      infPct = num(m.infPct, 0),
      infPts = num(m.infPts, 0),
      rank = num(m.rank, 0),
      status = tostring(m.status or "member"),
      statusText = tostring(m.statusText or ""),
      voteText = tostring(m.voteText or "-"),
      lobbied = num(m.lobbied, 0),
      canLobby = num(m.canLobby, 0),
      lobbyCostCr = num(m.lobbyCostCr, 250000),
      canTarget = num(m.canTarget, 0),
      sanctions = num(m.sanctions, 0),
      warPlayer = num(m.warPlayer, 0),
      warMembers = num(m.warMembers, 0),
      frozenStakes = num(m.frozenStakes, 0),
      assetsM = num(m.assetsM, 0),
      treasuryM = num(m.treasuryM, 0),
      debtM = num(m.debtM, 0),
      netK = num(m.netK, 0),
      rating = tostring(m.rating or "A"),
      creditScore = num(m.creditScore, 70),
    }
  end

  for _, e in ipairs(raw.edges or {}) do
    view.edges[#view.edges + 1] = {
      from = tostring(e.from or ""),
      to = tostring(e.to or ""),
      fromName = tostring(e.fromName or "?"),
      toName = tostring(e.toName or "?"),
      totalPct = num(e.totalPct, 0),
      count = num(e.count, 0),
      valueM = num(e.valueM, 0),
      frozen = num(e.frozen, 0),
    }
  end

  for _, w in ipairs(raw.wars or {}) do
    view.wars[#view.wars + 1] = {
      a = tostring(w.a or ""),
      aName = tostring(w.aName or "?"),
      b = tostring(w.b or ""),
      bName = tostring(w.bName or "?"),
    }
  end

  for _, s in ipairs(raw.analyticsStations or raw.stations or {}) do
    local sh = {}
    for _, pt in ipairs(s.hist or {}) do
      sh[#sh + 1] = {
        c = num(pt.c, 0),
        pk = num(pt.pk, 0),
        nk = num(pt.nk, 0),
        pp = num(pt.pp, 0),
        np = num(pt.np, 0),
      }
    end
    view.analyticsStations[#view.analyticsStations + 1] = {
      comp = s.comp,
      key = tostring(s.key or ""),
      name = tostring(s.name or "?"),
      sector = tostring(s.sector or "?"),
      ownerId = tostring(s.ownerId or ""),
      ownerName = tostring(s.ownerName or "?"),
      valM = num(s.valM, 0),
      priceK = num(s.priceK, 0),
      avgProfitK = num(s.avgProfitK, 0),
      playerPct = num(s.playerPct, 0),
      npcPct = num(s.npcPct, 0),
      ownerPct = num(s.ownerPct, 0),
      warDisc = num(s.warDisc, 0),
      onAuction = num(s.onAuction, 0),
      isStrategic = num(s.isStrategic, 0),
      freeFloat = num(s.freeFloat, 0),
      marketMult = num(s.marketMult, 100),
      pe = num(s.pe, 0),
      hist = sh,
    }
  end

  if menu.selectedMembers == nil then
    menu.selectedMembers = {}
    for i = 1, math.min(6, #view.members) do
      menu.selectedMembers[view.members[i].id] = true
    end
  end

  if (menu.selectedStationKey == "" or menu.selectedStationKey == nil) and view.selectedAnalyticsStationKey ~= "" then
    menu.selectedStationKey = view.selectedAnalyticsStationKey
  end

  return view
end

-- ---------------------------------------------------------------------------
-- Chrome: Left Icon Rail & Top KPI Header
-- ---------------------------------------------------------------------------

local function createIconRail(x, y, railW)
  local rtbl = addPanelTable(1, {
    tabOrder = 1,
    x = x,
    y = y,
    width = railW,
    reserveScrollBar = false,
    highlightMode = "off",
    borderEnabled = false,
  })
  local btnH = math.max(36, railW)
  for _, tb in ipairs(MAIN_TABS) do
    local isAct = (menu.tab == tb.id)
    local row = rtbl:addRow(true, { fixed = true, bgColor = colorOf("row_background_blue") })
    row[1]:createButton({
      width = railW - 2,
      height = btnH,
      scaling = false,
      bgColor = isAct and colorOf("row_background_selected") or colorOf("row_title_background"),
      mouseOverText = t(tb.textId),
    }):setIcon(tb.icon, { width = btnH - 8, height = btnH - 8, x = 4, y = 4, scaling = false })
    row[1].handlers.onClick = function()
      menu.tab = tb.id
      if tb.id ~= "guide" then
        emitCmd("Cmd_SwitchTab", tb.id)
      end
      menu.createFrame()
    end
  end
  return rtbl
end

local function createHeader(x, y, width)
  local view = menu.view
  local htbl = addPanelTable(6, {
    tabOrder = 2,
    x = x,
    y = y,
    width = width,
    reserveScrollBar = false,
    highlightMode = "off",
  })
  htbl:setColWidthPercent(1, 22)
  htbl:setColWidthPercent(2, 18)
  htbl:setColWidthPercent(3, 18)
  htbl:setColWidthPercent(4, 18)
  htbl:setColWidthPercent(5, 14)
  htbl:setColWidthPercent(6, 10)

  local titleRow = htbl:addRow(true, { fixed = true, bgColor = colorOf("row_background_blue") })
  local activeLabel = t(1001)
  for _, tb in ipairs(MAIN_TABS) do
    if tb.id == menu.tab then
      activeLabel = t(1001) .. "  -  " .. t(tb.textId)
      break
    end
  end
  titleRow[1]:setColSpan(5):createText(activeLabel, Helper.headerRowCenteredProperties)
  titleRow[6]:createButton({ height = Helper.scaleY(Helper.standardTextHeight) + 2, scaling = false }):setText(t(1009), { halign = "center", scaling = true })
  titleRow[6].handlers.onClick = function()
    emitCmd("Cmd_Refresh", "")
  end

  local kr = htbl:addRow(false, { fixed = true, bgColor = colorOf("row_background_unselectable") })
  if view then
    local memCol = (view.playerMember == 1) and colorOf("text_positive") or colorOf("text_warning")
    local cycleTimer = (view.enabled == 1) and fmtCountdown(view.nextCycleSec) or t(2178)
    local cycleTip = (view.enabled == 1) and tf(2177, cycleTimer, view.cycleMinutes) or t(2178)
    kr[1]:createText(view.tierText .. "  (" .. view.playerStatusText .. ")", { halign = "left", color = memCol, mouseOverText = t(2301) })
    kr[2]:createText(t(2166) .. ": " .. tostring(view.playerInfPct) .. "% (#" .. tostring(view.playerRank) .. ")", { halign = "center", color = colorOf("graph_data_5"), mouseOverText = t(2302) })
    kr[3]:createText(t(2165) .. ": " .. fmtCrShort(view.portfolioCr), { halign = "center", color = colorOf("graph_data_4"), mouseOverText = t(2303) })
    kr[4]:createText(t(2164) .. ": " .. fmtCrShort(view.playerMoneyCr), { halign = "center", color = colorOf("text_positive"), mouseOverText = t(2304) })
    kr[5]:setColSpan(2):createText(t(2110) .. ": " .. fmtCrShort(view.fundCr) .. "  |  C" .. tostring(view.cycle) .. " (" .. cycleTimer .. ")", { halign = "right", color = (view.enabled == 1) and colorOf("transactionlog_graph_data") or colorOf("text_warning"), mouseOverText = t(2305) .. "\n" .. cycleTip })

    if view.antitrustActive == 1 and view.antitrustLeaderIsPlayer == 1 then
      local ar = htbl:addRow(false, { fixed = true, bgColor = { r = 90, g = 25, b = 15, a = 86, glow = 0 } })
      ar[1]:setColSpan(6):createText(tf(1827, view.antitrustSurchargePct), { halign = "center", color = colorOf("text_negative") })
    end
    if view.statusMsg ~= "" then
      local sr = htbl:addRow(false, { fixed = true, bgColor = { r = 20, g = 55, b = 85, a = 86, glow = 0 } })
      sr[1]:setColSpan(6):createText(view.statusMsg, { halign = "center", wordwrap = true, color = colorOf("text_normal") })
    end
  else
    kr[1]:setColSpan(6):createText(t(2152), { halign = "center", color = colorOf("text_inactive") })
  end

  return y + htbl:getFullHeight() + Helper.borderSize
end

-- ---------------------------------------------------------------------------
-- Tab: Exchange (Master-Detail: Station List | Live Station Detail Card)
-- ---------------------------------------------------------------------------

local function renderStationChartPair(x, y, width, height, stAnalytics, baseTabOrder)
  local halfH = math.floor((math.max(200, height) - Helper.borderSize) / 2)
  local sh = (stAnalytics and stAnalytics.hist) or {}
  local cycles = {}
  for _, pt in ipairs(sh) do cycles[#cycles + 1] = pt.c end
  local xStart, xEnd, xStep = xAxisBounds(cycles)
  local mSize = (#sh > 16) and 4 or 6

  safeAddGraphTable(baseTabOrder, x, y, width, halfH, t(2124), function(pGraph)
    local pCol = copyColor(colorOf("graph_data_6"))
    local pRec = pGraph:addDataRecord({
      markertype = "square", markersize = mSize, markercolor = pCol,
      linetype = "normal", linewidth = 2, linecolor = pCol,
      mouseOverText = t(2124),
    })
    local pMin, pMax = 0, 1
    for i, pt in ipairs(sh) do
      local v = num(pt.pk, 0)
      if i == 1 then pMin = v; pMax = v end
      if v < pMin then pMin = v end
      if v > pMax then pMax = v end
      pRec:addData(num(pt.c, 0), v, nil, string.format("C%d: %s %s", num(pt.c, 0), fmtNum(v, 1), t(2147)))
    end
    local pyMin, pyMax, pyStep = niceAxisRange(pMin * 0.9, pMax, false, 5)
    applyGraphAxes(pGraph, xStart, xEnd, xStep, pyMin, pyMax, pyStep, t(2145), t(2147))
  end)

  local nY = y + halfH + Helper.borderSize
  local nH = math.max(95, (y + height) - nY)
  safeAddGraphTable(baseTabOrder + 1, x, nY, width, nH, t(2125), function(nGraph)
    local nCol = copyColor(colorOf("graph_data_4"))
    local nRec = nGraph:addDataRecord({
      markertype = "square", markersize = mSize, markercolor = nCol,
      linetype = "normal", linewidth = 2, linecolor = nCol,
      mouseOverText = t(2125),
    })
    local nMin, nMax = 0, 1
    for _, pt in ipairs(sh) do
      local v = num(pt.nk, 0)
      if v < nMin then nMin = v end
      if v > nMax then nMax = v end
      nRec:addData(num(pt.c, 0), v, nil, string.format("C%d: %s %s", num(pt.c, 0), fmtNum(v, 1), t(2147)))
    end
    local nyMin, nyMax, nyStep = niceAxisRange(nMin, nMax, nMin < 0, 5)
    applyGraphAxes(nGraph, xStart, xEnd, xStep, nyMin, nyMax, nyStep, t(2145), t(2147))
  end)
end

local function renderStationDetailPanel(x, y, width, height, inFocusMode)
  local view = menu.view
  local s = view.selectedStation or { has = 0 }
  local tbl = addPanelTable(6, {
    tabOrder = 5,
    x = x,
    y = y,
    width = width,
    maxVisibleHeight = height,
    reserveScrollBar = true,
  })
  -- variable width for reserveScrollBar: tbl:setColWidthPercent(1, 20)
  tbl:setColWidthPercent(2, 16)
  tbl:setColWidthPercent(3, 14)
  tbl:setColWidthPercent(4, 16)
  tbl:setColWidthPercent(5, 17)
  tbl:setColWidthPercent(6, 17)

  if num(s.has, 0) ~= 1 then
    addSectionHeader(tbl, 6, t(1401))
    addNoticeRow(tbl, 6, t(2167))
    return
  end

  if num(s.unregistered, 0) == 1 then
    addSectionHeader(tbl, 6, tostring(s.name or "?"))
    local secTxt = tostring(s.sector or "?")
    local sr = tbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
    sr[1]:setColSpan(6):createText(tf(1402, tostring(s.ownerName or "?"), "-", secTxt), { halign = "center" })
    addNoticeRow(tbl, 6, tf(1421, tostring(s.ownerName or "?")), colorOf("text_warning"))
    local br = tbl:addRow(true, {})
    br[1]:setColSpan(3):createButton({}):setText(t(1103), { halign = "center" })
    br[1].handlers.onClick = function()
      menu.tab = "council"
      emitCmd("Cmd_SwitchTab", "council")
      menu.createFrame()
    end
    br[4]:setColSpan(3):createButton({ active = (s.comp ~= nil), mouseOverText = t(2176) }):setText(t(2173), { halign = "center" })
    br[4].handlers.onClick = function()
      showStationOnMap(s.comp)
    end
    return
  end

  local isPlayer = (num(s.isPlayerOwner, 0) == 1)
  local isFrozen = (num(s.isFrozen, 0) == 1)
  local sTag = (num(s.isStrategic, 0) == 1) and (" " .. t(1314)) or ""
  if isFrozen then sTag = sTag .. " " .. t(1321) end

  local hdrTip = tostring(s.name or "?") .. sTag .. "\n" .. t(1306) .. ": " .. tostring(s.sector or "?")
  local hdr = tbl:addRow(true, { fixed = true, bgColor = colorOf("row_background_blue") })
  if inFocusMode then
    hdr[1]:setColSpan(4):createText(tostring(s.name or "?") .. sTag, { halign = "center", font = Helper.headerRow1Font, fontsize = Helper.headerRow1FontSize, mouseOverText = hdrTip })
    hdr[5]:setColSpan(2):createButton({ active = (s.comp ~= nil), height = Helper.scaleY(Helper.standardTextHeight) + 2, scaling = false, mouseOverText = t(2176) }):setText(t(2173), { halign = "center", scaling = true })
    hdr[5].handlers.onClick = function()
      showStationOnMap(s.comp)
    end
  else
    hdr[1]:setColSpan(3):createText(tostring(s.name or "?") .. sTag, { halign = "center", font = Helper.headerRow1Font, fontsize = Helper.headerRow1FontSize, mouseOverText = hdrTip })
    hdr[4]:createButton({ active = (s.comp ~= nil), height = Helper.scaleY(Helper.standardTextHeight) + 2, scaling = false, mouseOverText = t(2176) }):setText(t(2173), { halign = "center", scaling = true })
    hdr[4].handlers.onClick = function()
      showStationOnMap(s.comp)
    end
    hdr[5]:setColSpan(2):createButton({ height = Helper.scaleY(Helper.standardTextHeight) + 2, scaling = false }):setText(t(2168), { halign = "center", scaling = true })
    hdr[5].handlers.onClick = function()
      menu.selectedStationKey = tostring(s.key or "")
      menu.tab = "analytics"
      menu.subTab = "station"
      emitCmd("Cmd_OpenStationCharts", tostring(s.key or ""))
      menu.createFrame()
    end
  end

  if isFrozen then
    addNoticeRow(tbl, 6, tf(1419, tostring(s.ownerName or "?")), colorOf("text_negative"))
  end
  if num(s.sanctions, 0) > 0 then
    addNoticeRow(tbl, 6, tf(1420, tostring(s.ownerName or "?"), num(s.sanctions, 0)), colorOf("text_warning"))
  end

  local actionBtnH = Helper.scaleY(Helper.standardTextHeight) + Helper.scaleY(6)
  local ownerCol = factionColor(tostring(s.ownerId or ""), 1)
  local r1 = tbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
  r1[1]:setColSpan(4):createText(tf(1402, tostring(s.ownerName or "?"), tostring(s.rating or "A"), tostring(s.sector or "?")), { color = ownerCol })
  r1[5]:setColSpan(2):createText(t(1337) .. ": " .. tostring(s.freeFloat or 0) .. "%", { halign = "right", color = ratingColor(tostring(s.rating or "A")), mouseOverText = t(2310) })

  -- Ownership StatusBar
  local pPct = num(s.playerPct, 0)
  local nPct = num(s.npcPct, 0)
  local oPct = num(s.ownerPct, 0)
  local ownTxt = tf(2140, pPct, nPct, oPct)
  local barRow = tbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
  barRow[1]:setColSpan(6):createStatusBar({
    start = pPct,
    current = math.min(100, pPct + nPct),
    max = 100,
    valueColor = colorOf("statusbar_value_default"),
    posChangeColor = colorOf("statusbar_value_orange"),
    negChangeColor = colorOf("statusbar_diff_neg_default"),
    markerColor = colorOf("statusbar_marker_default"),
    mouseOverText = ownTxt,
  })
  local barLbl = tbl:addRow(false, {})
  barLbl[1]:setColSpan(6):createText(ownTxt, { halign = "center", color = colorOf("text_inactive") })

  -- Valuation & P&L
  local v1 = tbl:addRow(false, {})
  v1[1]:setColSpan(3):createText(tf(1403, fmtCrNoUnit(s.baseValCr)))
  v1[4]:setColSpan(3):createText(tf(1404, fmtCrNoUnit(s.valCr), fmtCrNoUnit(s.avgProfitCr)), { halign = "right" })

  local netCr = num(s.netCycleCr, 0)
  local v2 = tbl:addRow(false, {})
  v2[1]:setColSpan(6):createText(tf(1406, fmtCrNoUnit(s.revCycleCr), fmtCrNoUnit(s.costCycleCr), fmtCrNoUnit(netCr)), {
    color = (netCr > 0) and colorOf("text_positive") or ((netCr < 0) and colorOf("text_negative") or colorOf("text_normal")),
  })

  local peTxt = (num(s.pe, 0) > 0) and tostring(num(s.pe, 0)) or "-"
  local v3 = tbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
  v3[1]:setColSpan(6):createText(tf(1439, peTxt, num(s.marketMult, 100), num(s.freeFloat, 0)), { halign = "center", mouseOverText = t(2311) })

  -- Named State Shareholders
  if type(s.npcHolders) == "table" and #s.npcHolders > 0 then
    local parts = {}
    for _, h in ipairs(s.npcHolders) do
      local fz = (num(h.frozen, 0) == 1) and (" " .. t(1321)) or ""
      parts[#parts + 1] = string.format("%s %d%% [%s]%s", tostring(h.name or "?"), num(h.pct, 0), tostring(h.rating or "A"), fz)
    end
    local nhr = tbl:addRow(false, {})
    nhr[1]:setColSpan(6):createText(tf(isPlayer and 1438 or 1430, table.concat(parts, ", ")), { wordwrap = true })
  end

  if not isPlayer then
    -- Sovereign Finance line
    local finR = tbl:addRow(false, {})
    finR[1]:setColSpan(6):createText(tf(1440, tostring(s.ownerName or "?"), tostring(s.rating or "A"), fmtCrNoUnit(s.oTreasCr), fmtCrNoUnit(s.oDebtCr), fmtCrNoUnit(s.oNetCr)), {
      wordwrap = true,
      color = ratingColor(tostring(s.rating or "A")),
    })

    if num(s.freeFloat, 0) <= 0 then
      addNoticeRow(tbl, 6, t(1437), colorOf("text_warning"))
    end
    if num(s.hasControlPrem, 0) == 1 and num(s.freeFloat, 0) > 0 then
      addNoticeRow(tbl, 6, t(1409), colorOf("text_warning"))
    end
    if num(s.antitrustFeePct, 0) > 0 then
      addNoticeRow(tbl, 6, tf(1417, num(s.antitrustFeePct, 0)), colorOf("text_negative"))
    end
    if num(s.warDiscPct, 0) > 0 then
      addNoticeRow(tbl, 6, tf(1418, num(s.warDiscPct, 0)), colorOf("text_positive"))
    end

    -- Buy / Sell buttons
    local buyBlock = num(s.buyBlock, view.shareStep)
    local isOnAuc = (num(s.onAuction, 0) == 1)
    local canBuy = (not isFrozen and not isOnAuc and num(s.freeFloat, 0) > 0)
    local canSell = (not isFrozen and not isOnAuc and pPct > 0)
    local actRow = tbl:addRow(true, {})
    actRow[1]:setColSpan(3):createButton({
      active = canBuy,
      height = actionBtnH,
      scaling = false,
      mouseOverText = t(2312),
      bgColor = canBuy and { r = 28, g = 92, b = 52, a = 90, glow = 0 } or colorOf("button_background_inactive"),
    }):setText(tf(1407, buyBlock, fmtCrNoUnit(s.buyCostCr)), { halign = "center", scaling = true })
    actRow[1].handlers.onClick = function()
      emitCmd("Cmd_BuySelected", buyBlock)
    end
    actRow[4]:setColSpan(3):createButton({
      active = canSell,
      height = actionBtnH,
      scaling = false,
      mouseOverText = t(2313),
      bgColor = canSell and { r = 110, g = 45, b = 32, a = 90, glow = 0 } or colorOf("button_background_inactive"),
    }):setText(tf(1408, view.shareStep, fmtCrNoUnit(s.sellRevCr)), { halign = "center", scaling = true })
    actRow[4].handlers.onClick = function()
      emitCmd("Cmd_SellSelected", view.shareStep)
    end

    -- Managing Partner Directives (50%+)
    local mode = tostring(s.controlMode or "balanced")
    addSectionHeader(tbl, 6, t(2171), "row_title_background")
    if pPct >= 50 and not isFrozen then
      local m1 = tbl:addRow(true, {})
      m1[1]:setColSpan(3):createButton({ height = actionBtnH, scaling = false, mouseOverText = t(2314), bgColor = (mode == "balanced") and colorOf("row_background_selected") or colorOf("button_background_default") }):setText(t(1502), { halign = "center", scaling = true })
      m1[1].handlers.onClick = function() emitCmd("Cmd_SetMode", "balanced") end
      m1[4]:setColSpan(3):createButton({ height = actionBtnH, scaling = false, mouseOverText = t(2315), bgColor = (mode == "sales") and colorOf("row_background_selected") or colorOf("button_background_default") }):setText(t(1503), { halign = "center", scaling = true })
      m1[4].handlers.onClick = function() emitCmd("Cmd_SetMode", "sales") end

      local m2 = tbl:addRow(true, {})
      m2[1]:setColSpan(3):createButton({ height = actionBtnH, scaling = false, mouseOverText = t(2316), bgColor = (mode == "supply") and colorOf("row_background_selected") or colorOf("button_background_default") }):setText(t(1504), { halign = "center", scaling = true })
      m2[1].handlers.onClick = function() emitCmd("Cmd_SetMode", "supply") end
      m2[4]:setColSpan(3):createButton({ height = actionBtnH, scaling = false, mouseOverText = t(2317), bgColor = (mode == "defense_repair") and colorOf("row_background_selected") or colorOf("button_background_default") }):setText(t(1505), { halign = "center", scaling = true })
      m2[4].handlers.onClick = function() emitCmd("Cmd_SetMode", "defense_repair") end
    else
      local mTxtId = 1513
      if mode == "sales" then mTxtId = 1514
      elseif mode == "supply" then mTxtId = 1515
      elseif mode == "defense_repair" then mTxtId = 1516 end
      addNoticeRow(tbl, 6, tf(1506, t(mTxtId)))
    end

    -- 90%+ Takeover
    local tkRow = tbl:addRow(true, {})
    tkRow[1]:setColSpan(3):createText(tf(1509, fmtCrNoUnit(s.takeFeeCr)))
    local canAcq = (num(s.canAcquire, 0) == 1)
    tkRow[4]:setColSpan(3):createButton({ active = canAcq, height = actionBtnH, scaling = false, mouseOverText = t(2318) }):setText(t(1507), { halign = "center", scaling = true })
    tkRow[4].handlers.onClick = function() emitCmd("Cmd_AcquireSelected", "") end

    -- Direct Senate Proposals
    local spRow = tbl:addRow(true, {})
    spRow[1]:setColSpan(3):createButton({ active = (num(s.canPropSt, 0) == 1), height = actionBtnH, scaling = false, mouseOverText = t(2319) }):setText(t(1870), { halign = "center", scaling = true })
    spRow[1].handlers.onClick = function() emitCmd("Cmd_ProposeStRes", "subsidy") end
    spRow[4]:setColSpan(3):createButton({ active = (num(s.canAucSt, 0) == 1), height = actionBtnH, scaling = false, mouseOverText = t(2320) }):setText(t(1871), { halign = "center", scaling = true })
    spRow[4].handlers.onClick = function() emitCmd("Cmd_ProposeStRes", "auction") end
  else
    -- Player-owned station IPO / Auction / Buyback
    local ipoRow = tbl:addRow(true, {})
    local isMem = (view.playerMember == 1)
    ipoRow[1]:setColSpan(2):createButton({ active = isMem, height = actionBtnH, scaling = false, mouseOverText = t(2321) }):setText(t(1603), { halign = "center", scaling = true })
    ipoRow[1].handlers.onClick = function() emitCmd("Cmd_LaunchIPO20", tostring(s.key or "")) end
    ipoRow[3]:setColSpan(2):createButton({ active = isMem, height = actionBtnH, scaling = false, mouseOverText = t(2322) }):setText(t(1604), { halign = "center", scaling = true })
    ipoRow[3].handlers.onClick = function() emitCmd("Cmd_LaunchIPO30", tostring(s.key or "")) end
    ipoRow[5]:setColSpan(2):createButton({ active = isMem, height = actionBtnH, scaling = false, mouseOverText = t(2323) }):setText(t(1605), { halign = "center", scaling = true })
    ipoRow[5].handlers.onClick = function() emitCmd("Cmd_ListAuction", "") end

    if num(s.ipoPct, 0) > 0 then
      local bbRow = tbl:addRow(true, {})
      bbRow[1]:setColSpan(3):createText(tf(1610, num(s.ipoPct, 0)))
      bbRow[4]:setColSpan(3):createButton({ height = actionBtnH, scaling = false, mouseOverText = t(2324) }):setText(tf(1607, 10, fmtCrNoUnit(s.ipoBuybackCostCr)), { halign = "center", scaling = true })
      bbRow[4].handlers.onClick = function() emitCmd("Cmd_BuybackIPO", "") end
    end
  end

  -- Optional Extra UI API trade log
  if view.hasExtraUI == 1 then
    local tlRow = tbl:addRow(true, {})
    tlRow[1]:setColSpan(4):createText(t(1431))
    tlRow[5]:setColSpan(2):createButton({ height = actionBtnH, scaling = false }):setText(t(1432), { halign = "center", scaling = true })
    tlRow[5].handlers.onClick = function() emitCmd("Cmd_RequestTradeLog", "") end
    local tlRaw = tostring(s.tradeLogText or "")
    if tlRaw ~= "" then
      local tlDisp = tlRaw
      if tlRaw == "loading" then tlDisp = t(1433)
      elseif tlRaw == "empty" then tlDisp = t(1434)
      elseif tlRaw == "unavailable" then tlDisp = t(1435) end
      addNoticeRow(tbl, 6, tlDisp, colorOf("text_normal"))
    end
  end

  -- Recent linked news for this station (up to 3 entries)
  local stKey = tostring(s.key or "")
  if stKey ~= "" and view.newsFeed then
    addSectionHeader(tbl, 6, t(2209), "row_title_background")
    local shownStNews = 0
    for _, nv in ipairs(view.newsFeed) do
      if nv.stationKey == stKey then
        local nCol = (nv.tone == "bullish") and colorOf("text_positive")
          or ((nv.tone == "bearish") and colorOf("text_negative") or colorOf("text_inactive"))
        local tag = (nv.tone == "bullish") and "[+]" or ((nv.tone == "bearish") and "[-]" or "[=]")
        local nr = tbl:addRow(false, {})
        nr[1]:setColSpan(6):createText(string.format("C%d %s %s", nv.cycle, tag, nv.text), { wordwrap = true, color = nCol })
        shownStNews = shownStNews + 1
        if shownStNews >= 3 then break end
      end
    end
    if shownStNews == 0 then
      addNoticeRow(tbl, 6, t(2210))
    end
  end
end

local function renderExchangeTab(x, y, width, height)
  local view = menu.view
  local gap = Helper.borderSize * 2

  if num(view.focusMode, 0) == 1 then
    local sel = view.selectedStation or { has = 0 }
    local selName = tostring(sel.name or "?")
    local selSector = tostring(sel.sector or "?")
    local fBarTbl = addPanelTable(3, {
      tabOrder = 3,
      x = x,
      y = y,
      width = width,
      reserveScrollBar = false,
      highlightMode = "off",
    })
    fBarTbl:setColWidthPercent(1, 28)
    fBarTbl:setColWidthPercent(2, 48)
    fBarTbl:setColWidthPercent(3, 24)
    local fbRow = fBarTbl:addRow(true, { fixed = true, bgColor = colorOf("row_title_background") })
    fbRow[1]:createButton({}):setText(t(2174), { halign = "center" })
    fbRow[1].handlers.onClick = function()
      emitCmd("Cmd_ExitFocusMode", "")
    end
    fbRow[2]:createText(t(2175) .. ": " .. selName .. " (" .. selSector .. ")", Helper.headerRowCenteredProperties)
    fbRow[3]:createButton({ active = (sel.comp ~= nil), mouseOverText = t(2176) }):setText(t(2173), { halign = "center" })
    fbRow[3].handlers.onClick = function()
      showStationOnMap(sel.comp)
    end

    local cardY = y + fBarTbl:getFullHeight() + Helper.borderSize
    local cardH = math.max(160, height - fBarTbl:getFullHeight() - Helper.borderSize)
    local leftW = math.floor((width - gap) * 0.55)
    local rightX = x + leftW + gap
    local rightW = width - leftW - gap

    renderStationDetailPanel(x, cardY, leftW, cardH, true)

    local stAnalytics = nil
    local selKeyStr = tostring(sel.key or "")
    for _, ast in ipairs(view.analyticsStations or {}) do
      if tostring(ast.key or "") == selKeyStr then
        stAnalytics = ast
        break
      end
    end
    if stAnalytics then
      renderStationChartPair(rightX, cardY, rightW, cardH, stAnalytics, 6)
    else
      local nTbl = addPanelTable(1, { tabOrder = 6, x = rightX, y = cardY, width = rightW, reserveScrollBar = false })
      addSectionHeader(nTbl, 1, t(2124))
      addNoticeRow(nTbl, 1, t(2158))
    end
    return
  end

  local leftW = math.floor((width - gap) * 0.52)
  local rightX = x + leftW + gap
  local rightW = width - leftW - gap

  -- Left Filter Bar
  local fTbl = addPanelTable(6, {
    tabOrder = 3,
    x = x,
    y = y,
    width = leftW,
    reserveScrollBar = false,
  })
  fTbl:setColWidthPercent(1, 16)
  fTbl:setColWidthPercent(2, 19)
  fTbl:setColWidthPercent(3, 19)
  fTbl:setColWidthPercent(4, 18)
  fTbl:setColWidthPercent(5, 14)
  fTbl:setColWidthPercent(6, 14)

  local fr1 = fTbl:addRow(true, { fixed = true })
  local filters = {
    { id = "all",      textId = 1301, tipId = 2306 },
    { id = "profit",   textId = 1302, tipId = 2307 },
    { id = "mine",     textId = 1303, tipId = 2308 },
    { id = "discount", textId = 1304, tipId = 2309 },
  }
  for i, f in ipairs(filters) do
    local isAct = (view.filter == f.id)
    fr1[i]:createButton({ bgColor = isAct and colorOf("row_background_selected") or colorOf("button_background_default"), mouseOverText = t(f.tipId) }):setText(t(f.textId), { halign = "center" })
    fr1[i].handlers.onClick = function() emitCmd("Cmd_SetFilter", f.id) end
  end
  fr1[5]:createButton({ active = (view.page > 1) }):setText(t(1318), { halign = "center" })
  fr1[5].handlers.onClick = function() emitCmd("Cmd_PageDelta", "-1") end
  fr1[6]:createButton({ active = (view.page < view.maxPage) }):setText(t(1319), { halign = "center" })
  fr1[6].handlers.onClick = function() emitCmd("Cmd_PageDelta", "1") end

  local sortMap = { cap = 1332, roi = 1333, mine = 1334, discount = 1335, float = 1337, pe = 1338 }
  local sortLbl = t(sortMap[view.sortMode] or 1332)
  local fr2 = fTbl:addRow(true, { fixed = true })
  fr2[1]:setColSpan(2):createButton({}):setText(tf(1330, view.factionFilterName), { halign = "center" })
  fr2[1].handlers.onClick = function() emitCmd("Cmd_CycleFactionFilter", "") end
  fr2[3]:setColSpan(3):createButton({}):setText(tf(1331, sortLbl), { halign = "center" })
  fr2[3].handlers.onClick = function() emitCmd("Cmd_CycleSortMode", "") end
  fr2[6]:createText(tf(1320, view.page, view.maxPage), { halign = "center", color = colorOf("text_inactive") })

  local listY = y + fTbl:getFullHeight() + Helper.borderSize
  local listH = math.max(120, height - fTbl:getFullHeight() - Helper.borderSize)

  local lTbl = addPanelTable(6, {
    tabOrder = 4,
    x = x,
    y = listY,
    width = leftW,
    maxVisibleHeight = listH,
    reserveScrollBar = true,
    highlightMode = "on",
  })
  -- variable width for reserveScrollBar: col 1
  lTbl:setColWidthPercent(2, 19)
  lTbl:setColWidthPercent(3, 14)
  lTbl:setColWidthPercent(4, 14)
  lTbl:setColWidthPercent(5, 16)
  lTbl:setColWidth(6, Helper.scaleX(28))

  local ch = lTbl:addRow(false, { fixed = true, bgColor = colorOf("row_background_blue") })
  ch[1]:createText(t(1305), Helper.headerRowCenteredProperties)
  ch[2]:createText(t(1306), Helper.headerRowCenteredProperties)
  ch[3]:createText(t(1307), Helper.headerRowCenteredProperties)
  ch[4]:createText(tf(1308, view.shareStep), Helper.headerRowCenteredProperties)
  ch[5]:createText(t(1309), { halign = "center", font = Helper.headerRow1Font, fontsize = Helper.headerRow1FontSize, mouseOverText = t(2310) })
  ch[6]:createText("", Helper.headerRowCenteredProperties)

  local selKey = (view.selectedStation and view.selectedStation.key) or ""
  if #view.exchangeStations == 0 then
    addNoticeRow(lTbl, 6, t(1312))
  else
    for idx, st in ipairs(view.exchangeStations) do
      local isSel = (tostring(st.key or "") == tostring(selKey))
      local rowBg = isSel and colorOf("row_background_selected") or nil
      local row = lTbl:addRow(true, { bgColor = rowBg })
      local fCol = factionColor(tostring(st.ownerId or ""), idx)
      local tag = tostring(st.tag or "")
      local nameTxt = tostring(st.name or "?") .. tag
      local secTxt = tostring(st.sector or "?")
      local clusTxt = tostring(st.cluster or "")
      local ownerName = tostring(st.ownerName or "?")
      local secTip = (clusTxt ~= "" and clusTxt ~= secTxt) and (secTxt .. " (" .. clusTxt .. ")") or secTxt
      row[1]:createButton({
        bgColor = { r = 0, g = 0, b = 0, a = 0, glow = 0 },
        mouseOverText = nameTxt .. "\n" .. t(1306) .. ": " .. secTip .. " (" .. ownerName .. ")",
      }):setText(nameTxt, { halign = "left", color = (num(st.isFrozen, 0) == 1) and colorOf("text_negative") or colorOf("text_normal") })
      row[1].handlers.onClick = function()
        emitCmd("Cmd_SelectStation", tostring(st.key or ""))
      end
      row[2]:createText(secTxt, { halign = "left", color = colorOf("text_normal"), mouseOverText = secTip })
      row[3]:createText(ownerName .. " [" .. tostring(st.rating or "A") .. "]", { halign = "left", color = fCol })
      local d = num(st.mktDelta, 0)
      local dStr = (d > 0) and (" +" .. d .. "%") or ((d < 0) and (" " .. d .. "%") or "")
      row[4]:createText(fmtCrShort(st.priceBlockCr):gsub(" Cr", "") .. dStr, { halign = "right", color = (d > 0) and colorOf("text_positive") or ((d < 0) and colorOf("text_warning") or colorOf("text_normal")) })
      local peTxt = (num(st.pe, 0) > 0) and tostring(num(st.pe, 0)) or "-"
      row[5]:createText(string.format("%d%% | F:%d%% | %s", num(st.playerPct, 0), num(st.freeFloat, 0), peTxt), {
        halign = "right",
        color = (num(st.playerPct, 0) > 0) and colorOf("text_positive") or colorOf("text_normal"),
        mouseOverText = tf(1441, fmtCrNoUnit(st.avgProfitCr)),
      })
      row[6]:createButton({
        active = (st.comp ~= nil),
        width = Helper.scaleX(24),
        height = Helper.scaleY(20),
        scaling = false,
        mouseOverText = t(2173) .. ": " .. secTip,
      }):setIcon("missiontype_find", { width = Helper.scaleX(18), height = Helper.scaleY(18), x = Helper.scaleX(3), y = Helper.scaleY(1), scaling = false })
      row[6].handlers.onClick = function()
        showStationOnMap(st.comp)
      end
    end
  end

  -- Right: Live Station Detail Card
  renderStationDetailPanel(rightX, y, rightW, height, false)
end

-- ---------------------------------------------------------------------------
-- Tab: Portfolio / IPO / Guarantee Fund Finances
-- ---------------------------------------------------------------------------

local function renderPortfolioTab(x, y, width, height)
  local view = menu.view
  local p = view.portfolio or {}
  local held = p.heldStakes or {}
  local pSts = p.playerStations or {}
  local gap = Helper.borderSize * 2
  local leftW = math.floor((width - gap) * 0.52)
  local rightX = x + leftW + gap
  local rightW = width - leftW - gap

  -- Left Top: Equity Portfolio
  local topH = math.floor((height - Helper.borderSize) * 0.52)
  local hTbl = addPanelTable(4, {
    tabOrder = 3, x = x, y = y, width = leftW, maxVisibleHeight = topH, reserveScrollBar = true,
  })
  -- variable width for reserveScrollBar: hTbl:setColWidthPercent(1, 44)
  hTbl:setColWidthPercent(2, 16)
  hTbl:setColWidthPercent(3, 24)
  hTbl:setColWidthPercent(4, 16)
  addSectionHeader(hTbl, 4, t(1601) .. "  (" .. fmtCrShort(view.portfolioCr) .. ")")
  if #held == 0 then
    addNoticeRow(hTbl, 4, t(1608))
  else
    for idx, h in ipairs(held) do
      local fCol = factionColor(tostring(h.ownerId or ""), idx)
      local fz = (num(h.frozen, 0) == 1) and (" " .. t(1321)) or ""
      local hSec = tostring(h.sector or "?")
      local hName = tostring(h.name or "?") .. fz
      local r = hTbl:addRow(true, {})
      r[1]:createText(hName .. " (" .. hSec .. ")", { color = (num(h.frozen, 0) == 1) and colorOf("text_negative") or fCol, mouseOverText = hName .. "\n" .. t(1306) .. ": " .. hSec })
      r[2]:createText(tostring(num(h.playerPct, 0)) .. "%", { halign = "right" })
      r[3]:createText(fmtCrShort(h.valCr), { halign = "right", color = colorOf("text_positive") })
      r[4]:createButton({}):setText(t(1311), { halign = "center" })
      r[4].handlers.onClick = function()
        emitCmd("Cmd_SelectStation", tostring(h.key or ""))
      end
    end
  end

  -- Left Bottom: Player Stations (IPO / Auction)
  local botY = y + topH + Helper.borderSize
  local botH = math.max(100, height - topH - Helper.borderSize)
  local pTbl = addPanelTable(4, {
    tabOrder = 4, x = x, y = botY, width = leftW, maxVisibleHeight = botH, reserveScrollBar = true,
  })
  -- variable width for reserveScrollBar: pTbl:setColWidthPercent(1, 36)
  pTbl:setColWidthPercent(2, 22)
  pTbl:setColWidthPercent(3, 24)
  pTbl:setColWidthPercent(4, 18)
  addSectionHeader(pTbl, 4, t(1602))
  for _, ps in ipairs(pSts) do
    local r = pTbl:addRow(true, {})
    r[1]:createText(tostring(ps.name or "?"))
    r[2]:createText(tostring(ps.sector or "?"), { color = colorOf("text_inactive") })
    local ipoLbl = (num(ps.ipoPct, 0) > 0) and ("IPO " .. tostring(num(ps.ipoPct, 0)) .. "%") or "-"
    r[3]:createButton({ active = (view.playerMember == 1), mouseOverText = tostring(ps.ipoTip or "") }):setText((num(ps.ipoPct, 0) > 0) and ipoLbl or t(1603), { halign = "center" })
    r[3].handlers.onClick = function() emitCmd("Cmd_LaunchIPO20", tostring(ps.key or "")) end
    r[4]:createButton({}):setText(t(1311), { halign = "center" })
    r[4].handlers.onClick = function() emitCmd("Cmd_SelectStation", tostring(ps.key or "")) end
  end

  -- Right: Guarantee Fund Credit Line & Bonds
  local fTbl = addPanelTable(3, {
    tabOrder = 5, x = rightX, y = y, width = rightW, maxVisibleHeight = height, reserveScrollBar = true,
  })
  -- variable width for reserveScrollBar: fTbl:setColWidthPercent(1, 34)
  fTbl:setColWidthPercent(2, 33)
  fTbl:setColWidthPercent(3, 33)
  addSectionHeader(fTbl, 3, t(1620))

  if view.playerMember ~= 1 then
    addNoticeRow(fTbl, 3, t(1637), colorOf("text_warning"))
  else
    local loanPrinc = num(p.loanPrincipalCr, 0)
    local loanAllow = (num(p.loanAllowed, 1) == 1)
    local pRating = tostring(p.playerRating or "A")
    local maxLtv = num(p.maxLtvPct, 50)
    if loanPrinc <= 0 then
      local r1 = fTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
      if loanAllow then
        r1[1]:setColSpan(3):createText(tf(1621, fmtCrNoUnit(p.maxLoanCr), pRating, fmtNum(p.offerRatePct or 2.0, 1), maxLtv), { wordwrap = true, mouseOverText = t(2325) })
      else
        r1[1]:setColSpan(3):createText(tf(1642, pRating), { wordwrap = true, color = colorOf("text_negative"), mouseOverText = t(2325) })
      end
      local br = fTbl:addRow(true, {})
      br[1]:setColSpan(2):createButton({ active = (loanAllow and num(p.loan25Cr, 0) >= 500000), mouseOverText = t(2325) }):setText(tf(1623, fmtCrNoUnit(p.loan25Cr)), { halign = "center" })
      br[1].handlers.onClick = function() emitCmd("Cmd_TakeLoan", 25) end
      br[3]:createButton({ active = (loanAllow and num(p.loan50Cr, 0) >= 500000), mouseOverText = t(2325) }):setText(tf(1624, maxLtv, fmtCrNoUnit(p.loan50Cr)), { halign = "center" })
      br[3].handlers.onClick = function() emitCmd("Cmd_TakeLoan", maxLtv) end
    else
      local r1 = fTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
      r1[1]:setColSpan(3):createText(tf(1622, fmtCrNoUnit(loanPrinc), fmtNum(p.loanRatePct or 2.0, 1), num(p.loanCyclesLeft, 0)), { color = colorOf("text_warning"), mouseOverText = t(2325) })
      local covPct = num(p.covPct, 0)
      local ltvPct = num(p.ltvPct, 0)
      local covTxt = tf(2141, covPct)
      local barR = fTbl:addRow(false, {})
      barR[1]:setColSpan(3):createStatusBar({
        start = 125,
        current = math.min(250, math.max(0, covPct)),
        max = 250,
        valueColor = colorOf("statusbar_value_default"),
        posChangeColor = colorOf("statusbar_diff_pos_default"),
        negChangeColor = colorOf("statusbar_diff_neg_default"),
        markerColor = colorOf("statusbar_marker_default"),
        mouseOverText = covTxt,
      })
      addNoticeRow(fTbl, 3, covTxt, (covPct >= 125) and colorOf("text_positive") or colorOf("text_negative"))
      if ltvPct > 80 then
        addNoticeRow(fTbl, 3, tf(1644, ltvPct), colorOf("text_negative"))
      end
      local halfDebt = math.floor(loanPrinc / 2)
      local br = fTbl:addRow(true, {})
      br[1]:setColSpan(2):createButton({ active = (view.playerMoneyCr >= halfDebt) }):setText(tf(1625, fmtCrNoUnit(halfDebt)), { halign = "center" })
      br[1].handlers.onClick = function() emitCmd("Cmd_RepayLoan", "half") end
      br[3]:createButton({ active = (view.playerMoneyCr >= loanPrinc) }):setText(tf(1626, fmtCrNoUnit(loanPrinc)), { halign = "center" })
      br[3].handlers.onClick = function() emitCmd("Cmd_RepayLoan", "full") end
    end

    addSectionHeader(fTbl, 3, t(2112), "row_title_background")
    local bd = num(p.bondsPrincipalCr, 0)
    local bondCap = num(p.bondsCapCr, 40000000)
    local bondRoom = math.max(0, bondCap - bd)
    local b1 = fTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
    b1[1]:setColSpan(3):createText(tf(1627, fmtCrNoUnit(bd), fmtNum(p.bondsCouponPct or 0.4, 1), num(p.bondsInfBonus, 0)), { wordwrap = true, mouseOverText = t(2326) })
    local bb = fTbl:addRow(true, {})
    bb[1]:createButton({ active = (bondRoom > 0 and view.playerMoneyCr >= math.min(5000000, bondRoom)), mouseOverText = t(2326) }):setText(t(1628), { halign = "center" })
    bb[1].handlers.onClick = function() emitCmd("Cmd_BuyBond", "5") end
    bb[2]:createButton({ active = (bondRoom > 0 and view.playerMoneyCr >= math.min(25000000, bondRoom)), mouseOverText = t(2326) }):setText(t(1629), { halign = "center" })
    bb[2].handlers.onClick = function() emitCmd("Cmd_BuyBond", "25") end
    bb[3]:createButton({ active = (bd > 0 and num(p.redeemAvailCr, 0) > 0), mouseOverText = t(2326) }):setText(tf(1630, fmtCrNoUnit(bd)), { halign = "center" })
    bb[3].handlers.onClick = function() emitCmd("Cmd_RedeemBonds", "") end
  end

  if num(p.divArrearsToPlayerCr, 0) > 0 then
    addNoticeRow(fTbl, 3, tf(1645, fmtCrNoUnit(p.divArrearsToPlayerCr)), colorOf("text_warning"))
  end

  -- Last Cycle Player P&L Breakdown (gross - clearing - IPO - dues = net)
  addSectionHeader(fTbl, 3, t(1646), "row_title_background")
  local divGross = num(p.lastDivGrossCr, 0)
  local plrClr = num(p.lastPlayerClearingCr, 0)
  local ipoPaid = num(p.lastIpoPaidCr, 0)
  local duesPaid = num(p.lastDuesPaidCr, 0)
  local duesDue = num(p.lastDuesDueCr, 0)
  local netCycle = num(p.lastNetCr, divGross - plrClr - ipoPaid - duesPaid)
  local rawDivItems = (type(p.lastDivItems) == "table") and p.lastDivItems or {}

  if divGross <= 0 and plrClr <= 0 and ipoPaid <= 0 and duesPaid <= 0 and duesDue <= 0 and #rawDivItems == 0 then
    addNoticeRow(fTbl, 3, t(1652))
  else
    local rGross = fTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
    rGross[1]:setColSpan(2):createText(t(1647))
    rGross[3]:createText((divGross > 0 and "+" or "") .. fmtCrShort(divGross), { halign = "right", color = (divGross > 0) and colorOf("text_positive") or colorOf("text_inactive") })

    if plrClr > 0 then
      local rClr = fTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
      rClr[1]:setColSpan(2):createText(t(1648))
      rClr[3]:createText("-" .. fmtCrShort(plrClr), { halign = "right", color = colorOf("text_negative") })
    end

    if ipoPaid > 0 then
      local rIpo = fTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
      rIpo[1]:setColSpan(2):createText(t(1649))
      rIpo[3]:createText("-" .. fmtCrShort(ipoPaid), { halign = "right", color = colorOf("text_negative") })
    end

    if duesPaid > 0 or duesDue > 0 then
      local rDue = fTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
      rDue[1]:setColSpan(2):createText(t(1650))
      if duesPaid < duesDue then
        rDue[3]:createText("-" .. fmtCrNoUnit(duesPaid) .. " / " .. fmtCrNoUnit(duesDue) .. " Cr", { halign = "right", color = colorOf("text_warning") })
      else
        rDue[3]:createText("-" .. fmtCrShort(duesPaid), { halign = "right", color = colorOf("text_negative") })
      end
    end

    local rNet = fTbl:addRow(false, { bgColor = colorOf("row_background_selected") })
    rNet[1]:setColSpan(2):createText(t(1651), { color = colorOf("text_normal") })
    rNet[3]:createText((netCycle > 0 and "+" or "") .. fmtCrShort(netCycle), {
      halign = "right",
      color = (netCycle >= 0) and colorOf("text_positive") or colorOf("text_negative"),
    })

    if #rawDivItems > 0 then
      local sortedItems = {}
      for _, it in ipairs(rawDivItems) do
        sortedItems[#sortedItems + 1] = it
      end
      table.sort(sortedItems, function(a, b)
        return num(a.netCr, 0) > num(b.netCr, 0)
      end)
      local limit = math.min(#sortedItems, 10)
      for i = 1, limit do
        local it = sortedItems[i]
        local itName = tostring(it.name or "?")
        local itSec = tostring(it.sector or "?")
        local itKind = tostring(it.kind or "div")
        local itTag = (itKind == "mgmt") and ("[" .. t(1653) .. "]") or (tostring(num(it.pct, 0)) .. "%")
        local itTip = itName .. " (" .. itSec .. ")\n" .. tf(1654, fmtCrNoUnit(it.grossCr), fmtCrNoUnit(it.clrCr))
        local itKey = tostring(it.key or "")
        local ir = fTbl:addRow(itKey ~= "", {})
        if itKey ~= "" then
          ir[1]:createButton({ bgColor = { r = 0, g = 0, b = 0, a = 0, glow = 0 }, mouseOverText = itTip }):setText(itName .. " (" .. itSec .. ")", { halign = "left" })
          ir[1].handlers.onClick = function() emitCmd("Cmd_SelectStation", itKey) end
        else
          ir[1]:createText(itName .. " (" .. itSec .. ")", { mouseOverText = itTip })
        end
        ir[2]:createText(itTag, { halign = "right", color = (itKind == "mgmt") and colorOf("text_warning") or colorOf("text_inactive"), mouseOverText = itTip })
        ir[3]:createText("+" .. fmtCrShort(it.netCr), { halign = "right", color = colorOf("text_positive"), mouseOverText = itTip })
      end
    end
  end
end

-- ---------------------------------------------------------------------------
-- Tab: Senate (Council, Membership, Resolutions, Event Log)
-- ---------------------------------------------------------------------------

local function renderCouncilTab(x, y, width, height)
  local view = menu.view
  local minInf = num(view.senateMinInfPct, 5)
  local curInf = num(view.playerInfPct, 0)
  local senateUnlocked = (view.playerMember == 1 and curInf >= minInf)

  if not senateUnlocked then
    local lockTbl = addPanelTable(3, {
      tabOrder = 3, x = x, y = y, width = width, maxVisibleHeight = height, reserveScrollBar = false,
    })
    lockTbl:setColWidthPercent(2, 26)
    lockTbl:setColWidthPercent(3, 28)
    addSectionHeader(lockTbl, 3, t(1801))

    local memR = lockTbl:addRow(true, {})
    memR[1]:setColSpan(2):createText(view.playerStatusText, { color = (view.playerMember == 1) and colorOf("text_positive") or colorOf("text_warning") })
    if view.playerMember == 1 then
      memR[3]:createButton({}):setText(t(1847), { halign = "center" })
      memR[3].handlers.onClick = function() emitCmd("Cmd_LeaveConsortium", "") end
    else
      memR[3]:createButton({ active = (view.isApplicant ~= 1) }):setText((view.isApplicant == 1) and t(1863) or tf(1846, fmtCrNoUnit(view.entryDepositCr)), { halign = "center" })
      memR[3].handlers.onClick = function() emitCmd("Cmd_ApplyMembership", "") end
    end

    addNoticeRow(lockTbl, 3, tf(1890, minInf, curInf), colorOf("text_negative"))
    local gateTxt = tf(1892, curInf, minInf)
    local barR = lockTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
    barR[1]:createText(gateTxt, { halign = "left", color = colorOf("text_warning") })
    barR[2]:setColSpan(2):createStatusBar({
      start = 0,
      current = math.min(minInf, math.max(0, curInf)),
      max = math.max(1, minInf),
      valueColor = colorOf("statusbar_value_default"),
      posChangeColor = colorOf("statusbar_diff_pos_default"),
      negChangeColor = colorOf("statusbar_diff_neg_default"),
      markerColor = colorOf("statusbar_marker_default"),
      mouseOverText = gateTxt,
    })
    addNoticeRow(lockTbl, 3, t(1891), colorOf("text_inactive"))
    return
  end

  local c = view.council or {}
  local members = view.members or {}
  local gap = Helper.borderSize * 2
  local leftW = math.floor((width - gap) * 0.44)
  local rightX = x + leftW + gap
  local rightW = width - leftW - gap

  -- Left: Membership + Active Vote / Proposals + Effects + Applications
  local lTbl = addPanelTable(3, {
    tabOrder = 3, x = x, y = y, width = leftW, maxVisibleHeight = height, reserveScrollBar = true,
  })
  -- variable width for reserveScrollBar: lTbl:setColWidthPercent(1, 34)
  lTbl:setColWidthPercent(2, 33)
  lTbl:setColWidthPercent(3, 33)
  addSectionHeader(lTbl, 3, t(1801))

  local memR = lTbl:addRow(true, {})
  memR[1]:setColSpan(2):createText(view.playerStatusText, { color = (view.playerMember == 1) and colorOf("text_positive") or colorOf("text_warning") })
  if view.playerMember == 1 then
    memR[3]:createButton({}):setText(t(1847), { halign = "center" })
    memR[3].handlers.onClick = function() emitCmd("Cmd_LeaveConsortium", "") end
  else
    memR[3]:createButton({ active = (view.isApplicant ~= 1) }):setText((view.isApplicant == 1) and t(1863) or tf(1846, fmtCrNoUnit(view.entryDepositCr)), { halign = "center" })
    memR[3].handlers.onClick = function() emitCmd("Cmd_ApplyMembership", "") end
  end

  if num(c.active, 0) == 1 then
    local forPct = num(c.forPct, 50)
    local agPct = num(c.agPct, 50)
    local rTitle = lTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
    rTitle[1]:setColSpan(3):createText(tostring(c.resTitle or ""), { halign = "center", color = colorOf("text_warning") })
    addNoticeRow(lTbl, 3, tf(1829, tostring(c.proposerName or ""), tostring(c.targetName or "")) .. "  |  " .. tf(1818, forPct, agPct, num(c.minsLeft, 0)))

    local barTxt = tf(2142, forPct, agPct)
    local vBar = lTbl:addRow(false, {})
    vBar[1]:setColSpan(3):createStatusBar({
      start = 50,
      current = math.min(100, math.max(0, forPct)),
      max = 100,
      valueColor = colorOf("statusbar_value_default"),
      posChangeColor = colorOf("statusbar_diff_pos_default"),
      negChangeColor = colorOf("statusbar_diff_neg_default"),
      markerColor = colorOf("statusbar_marker_default"),
      mouseOverText = barTxt,
    })

    local vb = lTbl:addRow(true, {})
    vb[1]:createButton({ active = (view.playerMember == 1), bgColor = { r = 28, g = 92, b = 52, a = 90, glow = 0 } }):setText(t(1803), { halign = "center" })
    vb[1].handlers.onClick = function() emitCmd("Cmd_CastVote", "1") end
    vb[2]:createButton({ active = (view.playerMember == 1), bgColor = { r = 110, g = 40, b = 32, a = 90, glow = 0 } }):setText(t(1804), { halign = "center" })
    vb[2].handlers.onClick = function() emitCmd("Cmd_CastVote", "-1") end
    local vCd = num(c.vetoCdLeft, 0)
    vb[3]:createButton({ active = (num(c.canVeto, 0) == 1) }):setText((vCd > 0) and tf(1835, vCd) or t(1806), { halign = "center" })
    vb[3].handlers.onClick = function() emitCmd("Cmd_Veto", "") end
  else
    addNoticeRow(lTbl, 3, tf(1802, num(c.minsNext, 0)))
    local tr = lTbl:addRow(true, {})
    tr[1]:setColSpan(2):createButton({}):setText(tf(1872, tostring(c.selFacName or t(1013))), { halign = "center" })
    tr[1].handlers.onClick = function() emitCmd("Cmd_CycleResFaction", "") end
    tr[3]:createButton({}):setText(tf(1873, tostring(c.selSecName or t(1013))), { halign = "center" })
    tr[3].handlers.onClick = function() emitCmd("Cmd_CycleResSector", "") end

    local pr1 = lTbl:addRow(true, {})
    pr1[1]:createButton({ mouseOverText = t(2329) }):setText(t(1808), { halign = "center" })
    pr1[1].handlers.onClick = function() emitCmd("Cmd_ProposeRes", "subsidy") end
    pr1[2]:createButton({ mouseOverText = t(2330) }):setText(t(1809), { halign = "center" })
    pr1[2].handlers.onClick = function() emitCmd("Cmd_ProposeRes", "tariff") end
    pr1[3]:createButton({ mouseOverText = t(2331) }):setText(t(1810), { halign = "center" })
    pr1[3].handlers.onClick = function() emitCmd("Cmd_ProposeRes", "auction") end

    local pr2 = lTbl:addRow(true, {})
    pr2[1]:createButton({ mouseOverText = t(2332) }):setText(t(1811), { halign = "center" })
    pr2[1].handlers.onClick = function() emitCmd("Cmd_ProposeRes", "defense") end
    pr2[2]:createButton({ mouseOverText = t(2333) }):setText(t(1840), { halign = "center" })
    pr2[2].handlers.onClick = function() emitCmd("Cmd_ProposeRes", "sanctions") end
    pr2[3]:createButton({ mouseOverText = t(2334) }):setText(t(1841), { halign = "center" })
    pr2[3].handlers.onClick = function() emitCmd("Cmd_ProposeRes", "expulsion") end
  end

  if type(c.effects) == "table" and #c.effects > 0 then
    addNoticeRow(lTbl, 3, tf(1819, table.concat(c.effects, ", ")), colorOf("text_positive"))
  end

  addSectionHeader(lTbl, 3, t(1842), "row_title_background")
  local apps = c.pendingApps or {}
  if #apps == 0 then
    addNoticeRow(lTbl, 3, t(1843))
  else
    for _, ap in ipairs(apps) do
      local ar = lTbl:addRow(true, {})
      ar[1]:setColSpan(2):createText(tf(1837, tostring(ap.name or "?")))
      ar[3]:createButton({ active = (num(c.active, 0) ~= 1 and view.playerMember == 1) }):setText(t(1844), { halign = "center" })
      ar[3].handlers.onClick = function() emitCmd("Cmd_ReviewApp", tostring(ap.id or "")) end
    end
  end

  -- Event Log inside bottom of left column
  local evs = c.eventLog or {}
  local eh = lTbl:addRow(true, { bgColor = colorOf("row_title_background") })
  eh[1]:setColSpan(2):createText(tf(1883, #evs), Helper.headerRowCenteredProperties)
  eh[3]:createButton({ active = (#evs > 0) }):setText(t(1884), { halign = "center" })
  eh[3].handlers.onClick = function() emitCmd("Cmd_ClearEventLog", "") end
  if #evs == 0 then
    addNoticeRow(lTbl, 3, t(1885))
  else
    for _, ev in ipairs(evs) do
      local er = lTbl:addRow(false, {})
      er[1]:setColSpan(3):createText(tf(1886, num(ev.cycle, 0), tostring(ev.text or "")), { wordwrap = true, color = colorOf("text_inactive") })
    end
  end

  -- Right: Members table + External factions
  local mTbl = addPanelTable(5, {
    tabOrder = 4, x = rightX, y = y, width = rightW, maxVisibleHeight = height, reserveScrollBar = true,
  })
  -- variable width for reserveScrollBar: mTbl:setColWidthPercent(1, 28)
  mTbl:setColWidthPercent(2, 22)
  mTbl:setColWidthPercent(3, 16)
  mTbl:setColWidthPercent(4, 16)
  mTbl:setColWidthPercent(5, 18)
  addSectionHeader(mTbl, 5, t(1812))

  local capTxt = tf(2143, view.playerInfPct)
  local cBar = mTbl:addRow(false, { fixed = true })
  cBar[1]:setColSpan(5):createStatusBar({
    start = 40,
    current = math.min(100, math.max(0, view.playerInfPct)),
    max = 100,
    valueColor = colorOf("statusbar_value_default"),
    posChangeColor = colorOf("statusbar_value_orange"),
    negChangeColor = colorOf("boxtext_box_hidden"),
    markerColor = colorOf("statusbar_marker_default"),
    mouseOverText = capTxt,
  })

  local mh = mTbl:addRow(false, { fixed = true, bgColor = colorOf("row_background_unselectable") })
  mh[1]:createText(t(1813), { color = colorOf("text_warning") })
  mh[2]:createText(t(1816), { halign = "right", color = colorOf("text_warning") })
  mh[3]:createText(t(1814), { halign = "right", color = colorOf("text_warning") })
  mh[4]:createText(t(1815), { halign = "center", color = colorOf("text_warning") })
  mh[5]:createText(t(1888), { halign = "center", color = colorOf("text_warning") })

  for idx, m in ipairs(members) do
    local fCol = factionColor(m.id, idx)
    local r = mTbl:addRow(true, {})
    r[1]:createText(string.format("#%d %s [%s]", m.rank, m.name, m.rating), { color = fCol })
    local finTxt = (m.debtM > 0) and string.format("%.0fM / D:%.0fM", m.treasuryM, m.debtM) or string.format("%.0fM (%+.0fK)", m.treasuryM, m.netK)
    r[2]:createText(finTxt, {
      halign = "right",
      color = ratingColor(m.rating),
      mouseOverText = tf(1889, fmtNum(m.treasuryM * 1e6, 0), fmtNum(m.debtM * 1e6, 0), fmtNum(m.netK * 1e3, 0), m.rating, m.creditScore),
    })
    r[3]:createText(string.format("%d%% (%d)", m.infPct, m.infPts), { halign = "right" })
    r[4]:createText(m.statusText .. (m.voteText ~= "-" and (" " .. m.voteText) or ""), { halign = "center", mouseOverText = m.blocText })
    if m.canLobby == 1 then
      r[5]:createButton({}):setText(tf(1834, fmtCrShort(m.lobbyCostCr):gsub(" Cr", "")), { halign = "center" })
      r[5].handlers.onClick = function() emitCmd("Cmd_LobbyFaction", m.id) end
    elseif m.canTarget == 1 then
      r[5]:createButton({}):setText(t(1874), { halign = "center" })
      r[5].handlers.onClick = function() emitCmd("Cmd_SelectResTarget", m.id) end
    else
      r[5]:createText("-", { halign = "center", color = colorOf("text_inactive") })
    end
  end

  local exts = c.externalFactions or {}
  if #exts > 0 then
    addSectionHeader(mTbl, 5, t(1845), "row_title_background")
    for _, ef in ipairs(exts) do
      local r = mTbl:addRow(false, {})
      r[1]:setColSpan(2):createText(tostring(ef.name or "?") .. " [" .. tostring(ef.rating or "A") .. "]", { color = colorOf("text_inactive") })
      r[3]:createText(fmtNum(ef.treasM, 0) .. "M Cr", { halign = "right", color = ratingColor(tostring(ef.rating or "A")) })
      r[4]:setColSpan(2):createText(tostring(ef.statusText or "") .. " (" .. tostring(ef.blocText or "") .. ")", { halign = "right", color = colorOf("text_inactive") })
    end
  end
end

-- ---------------------------------------------------------------------------
-- Tab: Auctions & Supply Tenders (with real ware icons)
-- ---------------------------------------------------------------------------

local function renderAuctionsTab(x, y, width, height)
  local view = menu.view
  local aucs = view.auctions or {}
  local cons = view.contracts or {}
  local gap = Helper.borderSize * 2
  local leftW = math.floor((width - gap) * 0.48)
  local rightX = x + leftW + gap
  local rightW = width - leftW - gap

  -- Left: Auctions
  local aTbl = addPanelTable(4, {
    tabOrder = 3, x = x, y = y, width = leftW, maxVisibleHeight = height, reserveScrollBar = true,
  })
  -- variable width for reserveScrollBar: aTbl:setColWidthPercent(1, 36)
  aTbl:setColWidthPercent(2, 18)
  aTbl:setColWidthPercent(3, 22)
  aTbl:setColWidthPercent(4, 24)
  addSectionHeader(aTbl, 4, t(1701))
  if #aucs == 0 then
    addNoticeRow(aTbl, 4, t(2327), colorOf("text_inactive"))
  else
    for _, lot in ipairs(aucs) do
      local r = aTbl:addRow(true, {})
      r[1]:createText(tostring(lot.stationName or "?") .. " [" .. tostring(lot.sector or "?") .. "]\n" .. tf(1708, tostring(lot.leaderName or "?")), { wordwrap = true, mouseOverText = t(2327) })
      r[2]:createText(string.format("%d%% (-%d%%)", num(lot.pct, 0), num(lot.discountPct, 0)), { halign = "center", color = colorOf("text_positive"), mouseOverText = t(2327) })
      r[3]:createText(fmtCrShort(lot.currentBidCr) .. "\n" .. tostring(num(lot.minsLeft, 0)) .. t(1010), { halign = "right" })
      r[4]:createButton({ active = (num(lot.canBid, 0) == 1), mouseOverText = t(2327) }):setText(tf(1706, fmtCrShort(lot.minStepCr):gsub(" Cr", "")), { halign = "center" })
      r[4].handlers.onClick = function() emitCmd("Cmd_BidAuction", num(lot.id, 0)) end
    end
  end

  -- Right: Supply Tenders
  local cTbl = addPanelTable(5, {
    tabOrder = 4, x = rightX, y = y, width = rightW, maxVisibleHeight = height, reserveScrollBar = true,
  })
  cTbl:setColWidth(1, Helper.scaleX(26))
  -- variable width for reserveScrollBar: cTbl:setColWidthPercent(2, 34)
  cTbl:setColWidthPercent(3, 20)
  cTbl:setColWidthPercent(4, 22)
  cTbl:setColWidthPercent(5, 16)
  addSectionHeader(cTbl, 5, t(1720))
  if #cons == 0 then
    addNoticeRow(cTbl, 5, t(2328), colorOf("text_inactive"))
  else
    for _, con in ipairs(cons) do
      local icon = wareIcon(tostring(con.wareId or ""))
      local r = cTbl:addRow(true, {})
      if icon then
        r[1]:createIcon(icon, { width = Helper.scaleX(22), height = Helper.scaleY(22), scaling = false })
      else
        r[1]:createText("-", { halign = "center" })
      end
      r[2]:createText(tostring(con.wareName or "?") .. "  (" .. tostring(con.stationName or "?") .. " - " .. tostring(con.sector or "?") .. ")", { wordwrap = true })
      r[3]:createText(string.format("%d / %d", num(con.delivered, 0), num(con.targetAmt, 0)), { halign = "right" })
      r[4]:createText(tf(1726, fmtNum(con.bonusPerUnitCr, 0), num(con.infBonus, 0)), { halign = "right", color = colorOf("text_positive") })
      r[5]:createButton({ active = (tostring(con.stationKey or "") ~= "") }):setText(t(1311), { halign = "center" })
      r[5].handlers.onClick = function() emitCmd("Cmd_SelectStation", tostring(con.stationKey or "")) end

      local cPct = num(con.pct, 0)
      local br = cTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
      br[1]:setColSpan(4):createStatusBar({
        start = 0,
        current = math.min(100, math.max(0, cPct)),
        max = 100,
        valueColor = colorOf("statusbar_value_default"),
        posChangeColor = colorOf("statusbar_diff_pos_default"),
        negChangeColor = colorOf("statusbar_diff_neg_default"),
        markerColor = colorOf("statusbar_marker_hidden"),
        mouseOverText = tf(2144, cPct, num(con.delivered, 0), num(con.targetAmt, 0)),
      })
      br[5]:createText(tf(1727, num(con.cyclesLeft, 0)), { halign = "center", color = colorOf("text_inactive") })
    end
  end
end

-- ---------------------------------------------------------------------------
-- Tab: Analytics & Charts (4 Sub-Tabs, hardened layout & graphs)
-- ---------------------------------------------------------------------------

local function renderMacroSubTab(x, y, width, height)
  local view = menu.view
  local hist = view.macroHist or {}
  local cycles = {}
  for _, pt in ipairs(hist) do cycles[#cycles + 1] = pt.c end
  local xStart, xEnd, xStep = xAxisBounds(cycles)
  local mSize = (#hist > 16) and 4 or 6

  local curY = y
  local remH = height

  -- Top KPI strip
  local kpiTbl = addPanelTable(4, {
    tabOrder = 4, x = x, y = curY, width = width, reserveScrollBar = false,
  })
  local kr = kpiTbl:addRow(false, { fixed = true, bgColor = colorOf("row_background_unselectable") })
  kr[1]:createText(string.format("%s: %s %s", t(2110), fmtNum(view.fundM, 1), t(2146)), { halign = "center", color = colorOf("graph_data_5") })
  kr[2]:createText(string.format("%s: %s %s", t(2111), fmtNum(view.portM, 1), t(2146)), { halign = "center", color = colorOf("graph_data_4") })
  kr[3]:createText(string.format("%s: %s %s", t(2114), fmtNum(view.divK, 0), t(2147)), { halign = "center", color = colorOf("transactionlog_graph_data") })
  kr[4]:createText(string.format("%s: %s / %s %s", t(2159), fmtNum(view.bondsM, 1), fmtNum(view.loanM, 1), t(2146)), { halign = "center", color = colorOf("text_warning") })
  curY = curY + kpiTbl:getFullHeight() + Helper.borderSize
  remH = math.max(200, (y + height) - curY)

  if #hist <= 1 then
    local nTbl = addPanelTable(1, { tabOrder = 5, x = x, y = curY, width = width, reserveScrollBar = false })
    addNoticeRow(nTbl, 1, t(2158))
    curY = curY + nTbl:getFullHeight() + Helper.borderSize
    remH = math.max(180, (y + height) - curY)
  end

  local gap = Helper.borderSize * 2
  local leftW = math.floor((width - gap) * 0.56)
  local rightX = x + leftW + gap
  local rightW = width - leftW - gap

  -- Separate checkbox legend table ABOVE graph (avoids colspan/height glitch)
  local legTbl = addPanelTable(#MACRO_SERIES * 2, {
    tabOrder = 6, x = x, y = curY, width = leftW, reserveScrollBar = false,
  })
  for i = 1, #MACRO_SERIES do
    legTbl:setColWidth(2 * i - 1, Helper.scaleX(Helper.standardTextHeight) + Helper.borderSize)
  end
  local lr = legTbl:addRow(true, { fixed = true })
  for i, s in ipairs(MACRO_SERIES) do
    local shown = not menu.hiddenMacro[s.key]
    lr[2 * i - 1]:createCheckBox(shown, { width = Helper.standardTextHeight, height = Helper.standardTextHeight })
    lr[2 * i - 1].handlers.onClick = function()
      menu.hiddenMacro[s.key] = not menu.hiddenMacro[s.key]
      menu.createFrame()
    end
    lr[2 * i]:createText(t(s.textId), { halign = "left", color = colorOf(s.colorKey) })
  end
  local capY = curY + legTbl:getFullHeight() + Helper.borderSize
  local capH = math.max(120, (y + height) - capY)

  safeAddGraphTable(7, x, capY, leftW, capH, t(2109), function(capGraph)
    local maxCap = 1
    for _, s in ipairs(MACRO_SERIES) do
      if not menu.hiddenMacro[s.key] then
        local col = copyColor(colorOf(s.colorKey))
        local rec = capGraph:addDataRecord({
          markertype = "square", markersize = mSize, markercolor = col,
          linetype = "normal", linewidth = 2, linecolor = col,
          mouseOverText = t(s.textId),
        })
        for _, pt in ipairs(hist) do
          local v = num(pt[s.key], 0)
          if v > maxCap then maxCap = v end
          rec:addData(num(pt.c, 0), v, nil, string.format("C%d: %s %s", num(pt.c, 0), fmtNum(v, 2), t(2146)))
        end
      end
    end
    local yMin, yMax, yStep = niceAxisRange(0, maxCap, false, 6)
    applyGraphAxes(capGraph, xStart, xEnd, xStep, yMin, yMax, yStep, t(2145), t(2146))
  end)

  -- Right Top: Dividends graph
  local divH = math.floor((remH - Helper.borderSize) * 0.50)
  safeAddGraphTable(8, rightX, curY, rightW, divH, t(2114), function(divGraph)
    local dCol = copyColor(colorOf("transactionlog_graph_data"))
    local dRec = divGraph:addDataRecord({
      markertype = "square", markersize = mSize, markercolor = dCol,
      linetype = "normal", linewidth = 2, linecolor = dCol,
      mouseOverText = t(2114),
    })
    local dMin, dMax = 0, 1
    for _, pt in ipairs(hist) do
      local v = num(pt.divK, 0)
      if v < dMin then dMin = v end
      if v > dMax then dMax = v end
      dRec:addData(num(pt.c, 0), v, nil, string.format("C%d: %s %s", num(pt.c, 0), fmtNum(v, 0), t(2147)))
    end
    local dyMin, dyMax, dyStep = niceAxisRange(dMin, dMax, dMin < 0, 5)
    applyGraphAxes(divGraph, xStart, xEnd, xStep, dyMin, dyMax, dyStep, t(2145), t(2147))
  end)

  -- Right Bottom: Ledger table
  local ledY = curY + divH + Helper.borderSize
  local ledH = math.max(90, (y + height) - ledY)
  local ledTbl = addPanelTable(5, {
    tabOrder = 9, x = rightX, y = ledY, width = rightW, maxVisibleHeight = ledH, reserveScrollBar = true,
  })
  ledTbl:setColWidthPercent(1, 16)
  ledTbl:setColWidthPercent(2, 21)
  -- variable width for reserveScrollBar: ledTbl:setColWidthPercent(3, 22)
  ledTbl:setColWidthPercent(4, 22)
  ledTbl:setColWidthPercent(5, 19)
  addSectionHeader(ledTbl, 5, t(2115))
  local hRow = ledTbl:addRow(false, { fixed = true, bgColor = colorOf("row_background_unselectable") })
  for i, hid in ipairs({ 2116, 2117, 2118, 2119, 2120 }) do
    hRow[i]:createText(t(hid), { halign = "center", color = colorOf("text_warning") })
  end
  for i = #hist, 1, -1 do
    local pt = hist[i]
    local r = ledTbl:addRow(false, {})
    r[1]:createText("C" .. tostring(pt.c), { halign = "center" })
    r[2]:createText(fmtNum(pt.fundM, 1), { halign = "right" })
    r[3]:createText(fmtNum(pt.portM, 1), { halign = "right" })
    local dc = (pt.divK > 0) and colorOf("text_positive") or ((pt.divK < 0) and colorOf("text_negative") or colorOf("text_normal"))
    r[4]:createText(fmtNum(pt.divK, 0), { halign = "right", color = dc })
    r[5]:createText(tostring(pt.pInf) .. "%", { halign = "center" })
  end
end

local function renderInfluenceSubTab(x, y, width, height)
  local view = menu.view
  local members = view.members or {}
  local hist = view.macroHist or {}
  local gap = Helper.borderSize * 2
  local leftW = math.floor((width - gap) * 0.37)
  local rightX = x + leftW + gap
  local rightW = width - leftW - gap

  local mTbl = addPanelTable(3, {
    tabOrder = 4, x = x, y = y, width = leftW, maxVisibleHeight = height, reserveScrollBar = true,
  })
  mTbl:setColWidth(1, Helper.scaleX(Helper.standardTextHeight) + Helper.borderSize)
  mTbl:setColWidthPercent(3, 30)
  addSectionHeader(mTbl, 3, t(2123))

  if #members == 0 then
    addNoticeRow(mTbl, 3, t(2127))
  else
    for idx, m in ipairs(members) do
      local fCol = factionColor(m.id, idx)
      local checked = (menu.selectedMembers and menu.selectedMembers[m.id] == true)
      local row = mTbl:addRow(true, {})
      row[1]:createCheckBox(checked, { width = Helper.standardTextHeight, height = Helper.standardTextHeight })
      row[1].handlers.onClick = function()
        menu.selectedMembers[m.id] = not menu.selectedMembers[m.id]
        menu.createFrame()
      end
      local tag = ""
      if m.sanctions > 0 then tag = " [" .. tf(2153, m.sanctions) .. "]"
      elseif m.warPlayer == 1 or m.warMembers > 0 then tag = " [" .. t(2154) .. "]" end
      row[2]:createText(string.format("#%d %s [%s]%s", m.rank, m.name, m.rating, tag), { color = fCol })
      row[3]:createText(string.format("%d%% (%d)", m.infPct, m.infPts), { halign = "right" })

      local br = mTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
      br[1]:setColSpan(3):createStatusBar({
        start = 40,
        current = math.min(100, math.max(0, m.infPct)),
        max = 100,
        valueColor = fCol,
        posChangeColor = colorOf("statusbar_value_orange"),
        negChangeColor = colorOf("boxtext_box_hidden"),
        markerColor = colorOf("statusbar_marker_default"),
        mouseOverText = string.format("%s: %d%% | %s", m.name, m.infPct, tf(2161, fmtNum(m.treasuryM, 1), fmtNum(m.debtM, 1), fmtNum(m.netK, 0), m.rating, m.creditScore)),
      })
    end
  end

  local cycles = {}
  for _, pt in ipairs(hist) do cycles[#cycles + 1] = pt.c end
  local xStart, xEnd, xStep = xAxisBounds(cycles)
  local mSize = (#hist > 16) and 4 or 6

  safeAddGraphTable(5, rightX, y, rightW, height, t(2121), function(graph)
    local refCol = copyColor(colorOf("graph_data_1"))
    local refRec = graph:addDataRecord({
      markertype = "square", markersize = 2, markercolor = refCol,
      linetype = "normal", linewidth = 1, linecolor = refCol,
      mouseOverText = t(2122),
    })
    refRec:addData(xStart, 40, nil, t(2122))
    refRec:addData(xEnd, 40, nil, t(2122))

    local maxPct = 45
    for idx, m in ipairs(members) do
      if menu.selectedMembers and menu.selectedMembers[m.id] == true then
        local col = copyColor(factionColor(m.id, idx))
        local rec = graph:addDataRecord({
          markertype = "square", markersize = mSize, markercolor = col,
          linetype = "normal", linewidth = 2, linecolor = col,
          mouseOverText = m.name,
        })
        for _, pt in ipairs(hist) do
          local fp = pt.facs and pt.facs[m.id]
          local pct = fp and num(fp.pct, 0) or 0
          if pct > maxPct then maxPct = pct end
          rec:addData(num(pt.c, 0), pct, nil, string.format("%s C%d: %d%%", m.name, num(pt.c, 0), pct))
        end
      end
    end
    local yMax = math.min(100, math.max(45, (math.ceil(maxPct / 10) * 10) + 5))
    applyGraphAxes(graph, xStart, xEnd, xStep, 0, yMax, 10, t(2145), t(2148))
  end)
end

local function renderStationSubTab(x, y, width, height)
  local view = menu.view
  local stations = view.analyticsStations or {}

  if #stations == 0 then
    local emptyTbl = addPanelTable(1, { tabOrder = 4, x = x, y = y, width = width, reserveScrollBar = false })
    addSectionHeader(emptyTbl, 1, t(2126))
    addNoticeRow(emptyTbl, 1, t(2127))
    return
  end

  local selected = stations[1]
  for _, st in ipairs(stations) do
    if st.key == menu.selectedStationKey then
      selected = st
      break
    end
  end
  menu.selectedStationKey = selected.key

  local gap = Helper.borderSize * 2
  local leftW = math.floor((width - gap) * 0.34)
  local rightX = x + leftW + gap
  local rightW = width - leftW - gap

  local sTbl = addPanelTable(2, {
    tabOrder = 4, x = x, y = y, width = leftW, maxVisibleHeight = height, reserveScrollBar = true,
  })
  sTbl:setColWidthPercent(2, 30)
  addSectionHeader(sTbl, 2, t(2126))
  for _, st in ipairs(stations) do
    local isSel = (st.key == selected.key)
    local row = sTbl:addRow(true, { bgColor = isSel and colorOf("row_background_selected") or nil })
    local label = st.name
    if st.isStrategic == 1 then label = label .. " [HQ]" end
    if st.onAuction == 1 then label = label .. " [AUC]" end
    if st.warDisc > 0 then label = label .. string.format(" [-%d%%]", st.warDisc) end
    row[1]:createButton({ bgColor = { r = 0, g = 0, b = 0, a = 0, glow = 0 }, mouseOverText = label }):setText(label, { halign = "left" })
    row[1].handlers.onClick = function()
      menu.selectedStationKey = st.key
      menu.createFrame()
    end
    row[2]:createText(string.format("%d%% | %sK", st.playerPct, fmtNum(st.priceK, 0)), {
      halign = "right",
      color = (st.playerPct > 0) and colorOf("text_positive") or colorOf("text_inactive"),
    })
  end

  local infoTbl = addPanelTable(2, {
    tabOrder = 5, x = rightX, y = y, width = rightW, reserveScrollBar = false,
  })
  infoTbl:setColWidthPercent(1, 52)
  addSectionHeader(infoTbl, 2, string.format("%s (%s - %s)", selected.name, selected.ownerName, selected.sector))
  local statRow = infoTbl:addRow(false, { fixed = true, bgColor = colorOf("row_background_unselectable") })
  statRow[1]:setColSpan(2):createText(tf(2157, fmtNum(selected.valM, 2), fmtNum(selected.priceK, 1), fmtNum(selected.avgProfitK, 1), selected.freeFloat, (selected.pe > 0 and tostring(selected.pe) or "-"), selected.marketMult), { halign = "center" })
  local ownTxt = tf(2140, selected.playerPct, selected.npcPct, selected.ownerPct)
  local barRow = infoTbl:addRow(false, { fixed = true, bgColor = colorOf("row_background_unselectable") })
  barRow[1]:createText(ownTxt, { halign = "left" })
  barRow[2]:createStatusBar({
    start = selected.playerPct,
    current = math.min(100, selected.playerPct + selected.npcPct),
    max = 100,
    valueColor = colorOf("statusbar_value_default"),
    posChangeColor = colorOf("statusbar_value_orange"),
    negChangeColor = colorOf("statusbar_diff_neg_default"),
    markerColor = colorOf("statusbar_marker_default"),
    mouseOverText = ownTxt,
  })

  local chartY = y + infoTbl:getFullHeight() + Helper.borderSize
  local chartAvail = math.max(200, (y + height) - chartY)
  renderStationChartPair(rightX, chartY, rightW, chartAvail, selected, 6)
end

local function renderNetworkSubTab(x, y, width, height)
  local view = menu.view
  local members = view.members or {}
  local edges = view.edges or {}
  local wars = view.wars or {}

  local gap = Helper.borderSize * 2
  local flowW = math.floor((width - gap) * 0.60)
  local rightX = x + flowW + gap
  local rightW = width - flowW - gap

  local outPct, outCnt, inPct = {}, {}, {}
  for _, e in ipairs(edges) do
    outPct[e.from] = (outPct[e.from] or 0) + e.totalPct
    outCnt[e.from] = (outCnt[e.from] or 0) + e.count
    inPct[e.to] = (inPct[e.to] or 0) + e.totalPct
  end

  if #members == 0 then
    local emptyTbl = addPanelTable(1, { tabOrder = 4, x = x, y = y, width = flowW, reserveScrollBar = false })
    addSectionHeader(emptyTbl, 1, t(2130))
    addNoticeRow(emptyTbl, 1, t(2135))
  else
    local ok, err = pcall(function()
      local scale = math.max(0.5, tonumber(Helper.uiScale) or 1.0)
      local unscaledFlowW = math.floor(flowW / scale)
      local nodeW = math.max(120, math.min(240, math.floor(unscaledFlowW * 0.38)))
      local colMinW = math.max(nodeW + 24, math.floor(unscaledFlowW / 2) - 8)
      local flowchart = menu.infoFrame:addFlowchart(#members, 2, {
        borderHeight = 3,
        borderColor = colorOf("row_background_blue"),
        minRowHeight = 44,
        minColWidth = colMinW,
        x = x,
        y = y,
        width = flowW,
        maxVisibleHeight = height,
      })
      flowchart:setColumnCaption(1, t(2128))
      flowchart:setColumnCaption(2, t(2129))
      flowchart:setDefaultNodeProperties({
        x = 12,
        y = 5,
        width = nodeW,
        height = 34,
      })

      local leftNodes, rightNodes, colorById = {}, {}, {}
      for idx, m in ipairs(members) do
        local fCol = copyColor(factionColor(m.id, idx))
        colorById[m.id] = fCol
        local isTrouble = (m.sanctions > 0 or m.warPlayer == 1 or m.warMembers > 0 or m.creditScore < 42)
        local oP = outPct[m.id] or 0
        local oC = outCnt[m.id] or 0
        local iP = inPct[m.id] or 0
        local finTip = tf(2161, fmtNum(m.treasuryM, 1), fmtNum(m.debtM, 1), fmtNum(m.netK, 0), m.rating, m.creditScore)

        local lNode = flowchart:addNode(idx, 1, { id = m.id, side = "investor" }, {
          shape = "stadium",
          value = math.min(100, oP),
          max = 100,
          outlineColor = fCol,
          valueColor = fCol,
          mouseOverText = string.format("%s - %s | %s", m.name, tf(2150, oP, oC), finTip),
        }):setText(string.format("%s [%s]", m.name, m.rating)):setStatusText(tf(2150, oP, oC))

        local rNode = flowchart:addNode(idx, 2, { id = m.id, side = "issuer" }, {
          shape = "rectangle",
          value = math.min(100, iP),
          max = 100,
          outlineColor = isTrouble and colorOf("graph_data_1") or fCol,
          valueColor = fCol,
          mouseOverText = string.format("%s - %s | %s", m.name, tf(2151, m.rating, fmtNum(m.treasuryM, 1), m.infPct), finTip),
        }):setText(string.format("%s [%s]", m.name, m.rating)):setStatusText(tf(2151, m.rating, fmtNum(m.treasuryM, 1), m.infPct))

        if isTrouble then
          rNode:setStatusIcon("lso_warning", { color = colorOf("icon_warning") })
        end
        leftNodes[m.id] = lNode
        rightNodes[m.id] = rNode
      end

      -- Keep slot colors constant per node (fixes Helper flowchart slot-color mismatch bug)
      local srcCount, dstCount = {}, {}
      for idx, e in ipairs(edges) do
        local src = leftNodes[e.from]
        local dst = rightNodes[e.to]
        if src and dst and src ~= dst then
          srcCount[e.from] = (srcCount[e.from] or 0) + 1
          dstCount[e.to] = (dstCount[e.to] or 0) + 1
          local fromCol = colorById[e.from] or copyColor(factionColor(e.from, idx))
          local toCol = colorById[e.to] or copyColor(factionColor(e.to, idx))
          local edgeColor = (e.frozen == 1) and copyColor(colorOf("graph_data_1")) or fromCol
          src:addEdgeTo(dst, {
            color = edgeColor,
            sourceSlotColor = fromCol,
            destSlotColor = toCol,
            sourceSlotRank = ((srcCount[e.from] - 1) % 3) + 1,
            destSlotRank = ((dstCount[e.to] - 1) % 3) + 1,
          })
        end
      end
    end)
    if not ok then
      safeLog("Flowchart error: " .. tostring(err))
      local errTbl = addPanelTable(1, { tabOrder = 4, x = x, y = y, width = flowW, reserveScrollBar = false })
      addSectionHeader(errTbl, 1, t(2130))
      addNoticeRow(errTbl, 1, t(2172), colorOf("text_negative"))
    end
  end

  local matH = math.floor((height - Helper.borderSize) * 0.64)
  local matTbl = addPanelTable(4, {
    tabOrder = 5, x = rightX, y = y, width = rightW, maxVisibleHeight = matH, reserveScrollBar = true,
  })
  matTbl:setColWidthPercent(2, 18)
  matTbl:setColWidthPercent(3, 18)
  matTbl:setColWidthPercent(4, 22)
  addSectionHeader(matTbl, 4, t(2130))
  local mh = matTbl:addRow(false, { fixed = true, bgColor = colorOf("row_background_unselectable") })
  mh[1]:createText(t(2131), { color = colorOf("text_warning") })
  mh[2]:createText(t(2132), { halign = "right", color = colorOf("text_warning") })
  mh[3]:createText(t(2133), { halign = "right", color = colorOf("text_warning") })
  mh[4]:createText(t(2134), { halign = "center", color = colorOf("text_warning") })
  if #edges == 0 then
    addNoticeRow(matTbl, 4, t(2135))
  else
    for _, e in ipairs(edges) do
      local r = matTbl:addRow(false, {})
      r[1]:createText(string.format("%s -> %s", e.fromName, e.toName), { wordwrap = true })
      r[2]:createText(string.format("%d%% (%d)", e.totalPct, e.count), { halign = "right" })
      r[3]:createText(fmtNum(e.valueM, 1) .. "M", { halign = "right" })
      r[4]:createText((e.frozen == 1) and t(2137) or t(2136), { halign = "center", color = (e.frozen == 1) and colorOf("text_negative") or colorOf("text_positive") })
    end
  end

  local warY = y + matH + Helper.borderSize
  local warH = math.max(90, (y + height) - warY)
  local warTbl = addPanelTable(1, {
    tabOrder = 6, x = rightX, y = warY, width = rightW, maxVisibleHeight = warH, reserveScrollBar = true,
  })
  addSectionHeader(warTbl, 1, t(2138))
  local hasAlerts = false
  for _, w in ipairs(wars) do
    hasAlerts = true
    local r = warTbl:addRow(false, {})
    r[1]:createText(tf(2155, w.aName, w.bName), { color = colorOf("text_negative") })
  end
  for _, m in ipairs(members) do
    if m.sanctions > 0 then
      hasAlerts = true
      local r = warTbl:addRow(false, {})
      r[1]:createText(tf(2160, m.name, m.sanctions), { color = colorOf("text_warning") })
    end
  end
  if not hasAlerts then
    addNoticeRow(warTbl, 1, t(2139))
  end
end

local function renderAnalyticsTab(x, y, width, height)
  local subTbl = addPanelTable(#ANALYTICS_TABS, {
    tabOrder = 3, x = x, y = y, width = width, reserveScrollBar = false,
  })
  local sr = subTbl:addRow(true, { fixed = true })
  for i, tb in ipairs(ANALYTICS_TABS) do
    local isAct = (menu.subTab == tb.id)
    sr[i]:createButton({ bgColor = isAct and colorOf("row_background_selected") or colorOf("button_background_default") }):setText(t(tb.textId), { halign = "center" })
    sr[i].handlers.onClick = function()
      menu.subTab = tb.id
      emitCmd("Cmd_SwitchAnalyticsSub", tb.id)
      menu.createFrame()
    end
  end
  local gY = y + subTbl:getFullHeight() + Helper.borderSize
  local gH = math.max(180, (y + height) - gY)

  if menu.subTab == "influence" then
    renderInfluenceSubTab(x, gY, width, gH)
  elseif menu.subTab == "station" then
    renderStationSubTab(x, gY, width, gH)
  elseif menu.subTab == "network" then
    renderNetworkSubTab(x, gY, width, gH)
  else
    renderMacroSubTab(x, gY, width, gH)
  end
end

-- ---------------------------------------------------------------------------
-- Tab: Settings & Telemetry
-- ---------------------------------------------------------------------------

local function renderNewsTab(x, y, width, height)
  local view = menu.view
  local feed = view.newsFeed or {}
  local curF = menu.newsFilter or "all"

  local filtered = {}
  for _, nv in ipairs(feed) do
    if curF == "all" or nv.tone == curF then
      filtered[#filtered + 1] = nv
    end
  end

  local bar = addPanelTable(5, {
    tabOrder = 3, x = x, y = y, width = width, reserveScrollBar = false,
  })
  bar:setColWidthPercent(1, 18)
  bar:setColWidthPercent(2, 18)
  bar:setColWidthPercent(3, 18)
  bar:setColWidthPercent(4, 18)
  bar:setColWidthPercent(5, 28)

  local fr = bar:addRow(true, { fixed = true })
  local filters = {
    { id = "all",     textId = 2202 },
    { id = "bullish", textId = 2203 },
    { id = "bearish", textId = 2204 },
    { id = "neutral", textId = 2205 },
  }
  for idx, f in ipairs(filters) do
    local isActive = (curF == f.id)
    local bg = isActive and colorOf("row_background_selected") or colorOf("button_background_default")
    fr[idx]:createButton({ bgColor = bg }):setText(t(f.textId), { halign = "center" })
    fr[idx].handlers.onClick = function()
      menu.newsFilter = f.id
      menu.createFrame()
    end
  end
  fr[5]:createButton({ active = (#feed > 0) }):setText(t(2211), { halign = "center" })
  fr[5].handlers.onClick = function() emitCmd("Cmd_ClearNewsFeed", "") end

  local listY = y + bar:getFullHeight() + Helper.borderSize * 2
  local listH = math.max(120, height - (listY - y))

  local tbl = addPanelTable(4, {
    tabOrder = 4, x = x, y = listY, width = width, maxVisibleHeight = listH, reserveScrollBar = true,
  })
  tbl:setColWidthPercent(1, 12)
  -- col 2 intentionally variable width for reserveScrollBar = true
  tbl:setColWidthPercent(3, 11)
  tbl:setColWidthPercent(4, 10)
  addSectionHeader(tbl, 4, tf(2201, #filtered))

  if #filtered == 0 then
    addNoticeRow(tbl, 4, t(2206))
    return
  end

  for _, nv in ipairs(filtered) do
    local toneCol = (nv.tone == "bullish") and colorOf("text_positive")
      or ((nv.tone == "bearish") and colorOf("text_negative") or colorOf("text_inactive"))
    local badge = (nv.tone == "bullish") and "[+]" or ((nv.tone == "bearish") and "[-]" or "[=]")
    local deltaTxt = ""
    if nv.deltaPct ~= 0 then
      deltaTxt = string.format(" %+d%%", nv.deltaPct)
    end
    local r = tbl:addRow(true, {})
    r[1]:createText(string.format("C%d %s%s", nv.cycle, badge, deltaTxt), { halign = "center", color = toneCol })
    local bodyTxt = nv.text
    if nv.stationName ~= "" and not string.find(bodyTxt, nv.stationName, 1, true) then
      bodyTxt = "[" .. nv.stationName .. "] " .. bodyTxt
    end
    r[2]:createText(bodyTxt, { wordwrap = true })
    if nv.stationKey ~= "" then
      local keyCopy = nv.stationKey
      r[3]:createButton({}):setText(t(2207), { halign = "center" })
      r[3].handlers.onClick = function() emitCmd("Cmd_OpenStationFromNews", keyCopy) end
    else
      r[3]:createText("-", { halign = "center", color = colorOf("text_inactive") })
    end
    if nv.comp ~= nil then
      local compCopy = nv.comp
      r[4]:createButton({}):setText(t(2208), { halign = "center" })
      r[4].handlers.onClick = function() showStationOnMap(compCopy) end
    else
      r[4]:createText("-", { halign = "center", color = colorOf("text_inactive") })
    end
  end
end

local function renderSettingsTab(x, y, width, height)
  local view = menu.view
  local gap = Helper.borderSize * 2
  local leftW = math.floor((width - gap) * 0.56)
  local rightX = x + leftW + gap
  local rightW = width - leftW - gap

  local sTbl = addPanelTable(4, {
    tabOrder = 3, x = x, y = y, width = leftW, maxVisibleHeight = height, reserveScrollBar = true,
  })
  -- variable width for reserveScrollBar: sTbl:setColWidthPercent(1, 70)
  sTbl:setColWidthPercent(2, 7)
  sTbl:setColWidthPercent(3, 16)
  sTbl:setColWidthPercent(4, 7)
  addSectionHeader(sTbl, 4, t(1105))

  local function addOptRow(labelId, tipId, btnText, onClickFn, btnColor)
    local r = sTbl:addRow(true, {})
    r[1]:createText(t(labelId), { mouseOverText = tipId and t(tipId) or "" })
    r[2]:setColSpan(3):createButton({ bgColor = btnColor or colorOf("button_background_default") }):setText(btnText, { halign = "center" })
    r[2].handlers.onClick = onClickFn
  end

  addOptRow(1901, 1902, (view.enabled == 1) and t(1005) or t(1006), function() emitCmd("Cmd_OptToggle", "$Enabled") end, (view.enabled == 1) and colorOf("row_background_selected") or nil)
  addOptRow(1903, 1904, tf(1922, view.shareStep), function() emitCmd("Cmd_OptStep", "") end)
  addOptRow(1923, 1924, tf(1925, view.clearingFeePct), function() emitCmd("Cmd_OptClearing", "") end)

  local cycR = sTbl:addRow(true, {})
  cycR[1]:createText(t(1905), { mouseOverText = t(1906) })
  cycR[2]:createButton({ active = (view.cycleMinutes > 5), mouseOverText = t(1906) }):setText("-", { halign = "center" })
  cycR[2].handlers.onClick = function() emitCmd("Cmd_OptCycle", -5) end
  cycR[3]:createText(tostring(view.cycleMinutes) .. t(1010), { halign = "center", mouseOverText = t(1906) })
  cycR[4]:createButton({ active = (view.cycleMinutes < 60), mouseOverText = t(1906) }):setText("+", { halign = "center" })
  cycR[4].handlers.onClick = function() emitCmd("Cmd_OptCycle", 5) end

  addOptRow(1911, 1912, (view.notifyPlayer == 1) and t(1005) or t(1006), function() emitCmd("Cmd_OptToggle", "$NotifyPlayer") end, (view.notifyPlayer == 1) and colorOf("row_background_selected") or nil)
  addOptRow(1907, 1908, (view.warShock == 1) and t(1005) or t(1006), function() emitCmd("Cmd_OptToggle", "$WarShockEnabled") end, (view.warShock == 1) and colorOf("row_background_selected") or nil)
  addOptRow(1909, 1910, (view.antitrustEnabled == 1) and t(1005) or t(1006), function() emitCmd("Cmd_OptToggle", "$AntitrustEnabled") end, (view.antitrustEnabled == 1) and colorOf("row_background_selected") or nil)
  addOptRow(1913, 1914, (view.debugLog == 1) and t(1005) or t(1006), function() emitCmd("Cmd_OptToggle", "$DebugLog") end, (view.debugLog == 1) and colorOf("row_background_selected") or nil)
  addOptRow(2162, 2163, (view.useSimpleFallback == 1) and t(1005) or t(1006), function() emitCmd("Cmd_OptToggle", "$UseSimpleMenuFallback") end, (view.useSimpleFallback == 1) and colorOf("row_background_selected") or nil)
  addOptRow(1926, 1927, (view.showTopLevelBtn == 1) and t(1005) or t(1006), function() emitCmd("Cmd_OptToggle", "$ShowTopLevelBtn") end, (view.showTopLevelBtn == 1) and colorOf("row_background_selected") or nil)
  addOptRow(1915, 1916, t(1915), function() emitCmd("Cmd_ForceScan", "") end)
  addOptRow(1917, 1918, t(1917), function() emitCmd("Cmd_ForceCycle", "") end)

  local iTbl = addPanelTable(1, {
    tabOrder = 4, x = rightX, y = y, width = rightW, reserveScrollBar = false,
  })
  addSectionHeader(iTbl, 1, t(1921))
  local ir1 = iTbl:addRow(false, {})
  ir1[1]:createText(tf(1211, view.stationCount, view.ownedStakesCount, view.auctionCount, view.cycle), { wordwrap = true })
  local ir2 = iTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
  ir2[1]:createText(tf(1212, fmtCrNoUnit(view.fundCr), view.clearingFeePct, view.memberCount, view.playerStatusText), { wordwrap = true })
  local irT = iTbl:addRow(false, {})
  local cycleTxt = (view.enabled == 1) and tf(2177, fmtCountdown(view.nextCycleSec), view.cycleMinutes) or t(2178)
  irT[1]:createText(cycleTxt, { color = (view.enabled == 1) and colorOf("transactionlog_graph_data") or colorOf("text_warning") })
  local ir3 = iTbl:addRow(false, { bgColor = colorOf("row_background_unselectable") })
  ir3[1]:createText("Lua Bridge: " .. view.bridgeStatus .. "  |  ExtraUI: " .. ((view.hasExtraUI == 1) and "ON" or "OFF"), { color = colorOf("text_inactive") })
end

-- ---------------------------------------------------------------------------
-- Tab: Guide / Help
-- ---------------------------------------------------------------------------

local function renderGuideTab(x, y, width, height)
  local gTbl = addPanelTable(1, {
    tabOrder = 3,
    x = x,
    y = y,
    width = width,
    maxVisibleHeight = height,
    reserveScrollBar = true,
  })
  addSectionHeader(gTbl, 1, t(2335))

  local blocks = {
    { textId = 2341, color = colorOf("text_positive") },
    { textId = 2336, color = colorOf("text_normal") },
    { textId = 2337, color = colorOf("text_normal") },
    { textId = 2338, color = colorOf("text_normal") },
    { textId = 2339, color = colorOf("text_normal") },
    { textId = 2340, color = colorOf("text_normal") },
  }
  for idx, blk in ipairs(blocks) do
    local bg = (idx == 1) and colorOf("row_background_blue") or ((idx % 2 == 0) and colorOf("row_background_unselectable") or nil)
    local r = gTbl:addRow(false, { bgColor = bg })
    r[1]:createText(t(blk.textId), { wordwrap = true, color = blk.color })
  end
  addNoticeRow(gTbl, 1, t(2342), colorOf("text_warning"))
end

-- ---------------------------------------------------------------------------
-- Frame lifecycle
-- ---------------------------------------------------------------------------

function menu.cleanup()
  menu.open = false
  menu.infoFrame = nil
  menu.topLevelHeight = nil
end

function menu.onTabScroll(direction)
  if not state.showTopLevelBtn then return end
  if direction == "right" then
    Helper.scrollTopLevel(menu, TOP_LEVEL_ID, 1)
  elseif direction == "left" then
    Helper.scrollTopLevel(menu, TOP_LEVEL_ID, -1)
  end
end

local function isMenuActuallyOpen()
  if not menu.open then return false end
  if menu.infoFrame == nil then
    safeLog("clearing stale menu.open (infoFrame is nil)")
    menu.open = false
    return false
  end
  return true
end

function menu.createFrame()
  if not menu.open then return false end
  local okFrame, errFrame = pcall(function()
    Helper.clearDataForRefresh(menu, config.infoLayer)

    menu.infoFrame = Helper.createFrameHandle(menu, {
      layer = config.infoLayer,
      standardButtons = { back = true, close = true, help = false },
      width = Helper.viewWidth,
      height = Helper.viewHeight,
      x = 0,
      y = 0,
    })

    local okTop, topH = pcall(Helper.createTopLevelTab, menu, state.showTopLevelBtn and TOP_LEVEL_ID or "", menu.infoFrame, "", nil, true)
    menu.topLevelHeight = (okTop and type(topH) == "number" and topH > 0) and topH or (Helper.frameBorder + Helper.scaleY(60))

    local pad = Helper.frameBorder
    local isCompactTab = (menu.tab == "settings" or menu.tab == "news" or menu.tab == "guide" or (menu.tab == "council" and not (menu.view and menu.view.playerMember == 1 and num(menu.view.playerInfPct, 0) >= num(menu.view.senateMinInfPct, 5))))
    local maxW = Helper.viewWidth - 2 * pad
    local targetRatio = isCompactTab and 0.68 or 0.82
    local minW = isCompactTab and Helper.scaleX(900) or Helper.scaleX(1180)
    local winW = math.min(maxW, math.max(minW, math.floor(Helper.viewWidth * targetRatio)))
    local winX = math.floor((Helper.viewWidth - winW) / 2)
    local iconRailW = Helper.scaleX(42)
    local railW = iconRailW
    local contentX = winX + railW + Helper.borderSize * 2
    local contentW = winW - railW - Helper.borderSize * 2
    local topY = menu.topLevelHeight + Helper.borderSize
    local bottomPad = math.max(pad, math.floor(Helper.viewHeight * 0.04))

    local okRail, errRail = pcall(createIconRail, winX, topY, railW)
    if not okRail then
      safeErr("createIconRail error: " .. tostring(errRail))
    end
    local okHdr, bodyY = pcall(createHeader, contentX, topY, contentW)
    if not okHdr or type(bodyY) ~= "number" then
      safeErr("createHeader error: " .. tostring(bodyY))
      bodyY = topY + Helper.scaleY(56)
    end
    local bodyH = math.max(240, Helper.viewHeight - bottomPad - bodyY)

    local ok, err = pcall(function()
      if menu.tab == "guide" then
        renderGuideTab(contentX, bodyY, contentW, bodyH)
      elseif not menu.view then
        local waitTbl = addPanelTable(1, { tabOrder = 3, x = contentX, y = bodyY, width = contentW, reserveScrollBar = false })
        addNoticeRow(waitTbl, 1, t(2152))
      elseif menu.tab == "portfolio" then
        renderPortfolioTab(contentX, bodyY, contentW, bodyH)
      elseif menu.tab == "council" then
        renderCouncilTab(contentX, bodyY, contentW, bodyH)
      elseif menu.tab == "auctions" then
        renderAuctionsTab(contentX, bodyY, contentW, bodyH)
      elseif menu.tab == "analytics" then
        renderAnalyticsTab(contentX, bodyY, contentW, bodyH)
      elseif menu.tab == "news" then
        renderNewsTab(contentX, bodyY, contentW, bodyH)
      elseif menu.tab == "settings" then
        renderSettingsTab(contentX, bodyY, contentW, bodyH)
      else
        renderExchangeTab(contentX, bodyY, contentW, bodyH)
      end
    end)
    if not ok then
      safeErr("createFrame tab [" .. tostring(menu.tab) .. "] error: " .. tostring(err))
      local errTbl = addPanelTable(1, { tabOrder = 3, x = contentX, y = bodyY, width = contentW, reserveScrollBar = false })
      addNoticeRow(errTbl, 1, t(2172) .. " (" .. tostring(menu.tab) .. ")", colorOf("text_negative"))
    end

    menu.infoFrame:display()
  end)
  if not okFrame then
    safeErr("createFrame fatal error: " .. tostring(errFrame))
    menu.cleanup()
    return false
  end
  safeLog("createFrame displayed tab=" .. tostring(menu.tab) .. " subTab=" .. tostring(menu.subTab))
  return true
end

function menu.onShowMenu(stateArg)
  safeLog("onShowMenu called (stateArg=" .. tostring(stateArg) .. ", param=" .. tostring(menu.param and menu.param[3] or nil) .. ")")
  menu.open = true
  local okSnap, snapOrErr = pcall(loadSnapshot)
  if okSnap then
    menu.view = snapOrErr
  else
    safeErr("loadSnapshot error in onShowMenu: " .. tostring(snapOrErr))
    menu.view = nil
  end
  if not stateArg then
    local req = (type(menu.param) == "table" and type(menu.param[3]) == "string" and menu.param[3] ~= "") and menu.param[3] or nil
    if req == "toplevel" then
      menu.tab = "exchange"
      emitCmd("RequestAnalytics", "toplevel")
    elseif req then
      if req == "macro" or req == "influence" or req == "station" or req == "network" then
        menu.tab = "analytics"
        menu.subTab = req
      else
        menu.tab = req
        if menu.view and menu.view.analyticsSubTab and menu.view.analyticsSubTab ~= "" then
          menu.subTab = menu.view.analyticsSubTab
        end
      end
    elseif menu.view then
      menu.tab = menu.view.tab or "exchange"
      menu.subTab = menu.view.analyticsSubTab or "macro"
    end
    if not menu.view and req ~= "toplevel" then
      emitCmd("RequestAnalytics", "")
    end
    if menu.view then
      menu.selectedMembers = {}
      for i = 1, math.min(6, #menu.view.members) do
        menu.selectedMembers[menu.view.members[i].id] = true
      end
      if menu.view.selectedAnalyticsStationKey ~= "" then
        menu.selectedStationKey = menu.view.selectedAnalyticsStationKey
      end
    end
  end
  menu.createFrame()
end

function menu.onUpdate()
  if menu.open and menu.refreshQueued then
    menu.refreshQueued = false
    menu.view = loadSnapshot()
    if menu.view then
      if menu.tab ~= "guide" and menu.view.tab ~= "" then menu.tab = menu.view.tab end
      if menu.view.analyticsSubTab ~= "" then menu.subTab = menu.view.analyticsSubTab end
    end
    menu.createFrame()
  end
  if menu.infoFrame then
    menu.infoFrame:update()
  end
end

function menu.onCloseElement(dueToClose)
  Helper.closeMenu(menu, dueToClose)
  menu.cleanup()
  emitCmd("AnalyticsClosed", "")
end

function menu.onSaveState()
  return true
end

local function onOpenUI(_, startTab)
  local tab = (type(startTab) == "string" and startTab ~= "") and startTab or "exchange"
  safeLog("onOpenUI event received: tab=" .. tostring(tab) .. " open=" .. tostring(menu.open) .. " OpenMenu=" .. type(OpenMenu))
  if isMenuActuallyOpen() then
    if tab == "macro" or tab == "influence" or tab == "station" or tab == "network" then
      menu.tab = "analytics"
      menu.subTab = tab
    else
      menu.tab = tab
    end
    menu.refreshQueued = true
  elseif type(OpenMenu) == "function" then
    local okOpen, errOpen = pcall(OpenMenu, menu.name, { 0, 0, tab }, nil, true)
    if not okOpen then
      safeErr("OpenMenu failed: " .. tostring(errOpen))
    end
  else
    safeErr("OpenMenu function is not available!")
  end
end

local function onOpenAnalytics(_, startTab)
  local sub = (type(startTab) == "string" and startTab ~= "") and startTab or "macro"
  safeLog("onOpenAnalytics event received: subTab=" .. tostring(sub) .. " open=" .. tostring(menu.open))
  if isMenuActuallyOpen() then
    menu.tab = "analytics"
    menu.subTab = sub
    menu.refreshQueued = true
  elseif type(OpenMenu) == "function" then
    local okOpen, errOpen = pcall(OpenMenu, menu.name, { 0, 0, sub }, nil, true)
    if not okOpen then
      safeErr("OpenMenu (analytics) failed: " .. tostring(errOpen))
    end
  else
    safeErr("OpenMenu function is not available!")
  end
end

local function onUIReady()
  if menu.open then
    menu.refreshQueued = true
  end
end

local Analytics = {
  version = "0.7.6",
  menu = menu,
}

local function init()
  resolvePlayerId()
  if C ~= nil then
    local okVer, ver = pcall(function() return C.GetGameVersion() end)
    if okVer and ver and tonumber(ver.major) then
      state.isV9 = (tonumber(ver.major) >= 9)
    end
  end
  Menus = Menus or {}
  local already = false
  for _, m in ipairs(Menus) do
    if m == menu then already = true; break end
  end
  if not already then
    table.insert(Menus, menu)
  end
  if Helper and type(Helper.registerMenu) == "function" then
    Helper.registerMenu(menu)
  end
  if type(RegisterEvent) == "function" then
    RegisterEvent("IG_Consortium.OpenUI", onOpenUI)
    RegisterEvent("IG_Consortium.UIReady", onUIReady)
    RegisterEvent("IG_Consortium.OpenAnalytics", onOpenAnalytics)
    RegisterEvent("IG_Consortium.AnalyticsReady", onUIReady)
    RegisterEvent("IG_Consortium.SetTopLevel", function(_, val)
      applyTopLevelToggle(tostring(val or "1") ~= "0")
    end)
  end
  pcall(registerTopLevelEntry)
  safeLog("Unified Native UI registered (v" .. Analytics.version .. ", isV9=" .. tostring(state.isV9) .. ")")
end

if type(Register_Require_With_Init) == "function" then
  Register_Require_With_Init("extensions.ig_consortium.ui.ig_consortium_analytics", Analytics, init)
elseif type(Register_OnLoad_Init) == "function" then
  Register_OnLoad_Init(init, "ig_consortium_analytics")
else
  init()
end
