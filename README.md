# Consortium (`ig_consortium`) — X4: Foundations 9.00

Galactic corporate alliance overlay built on top of existing factions (zero-spawn: no new spawned faction or ship bloat).

- **Version:** `v0.7.8` (`version="78"`)
- **Compatibility:** X4: Foundations `9.00` (`save="false"`)
- **Optional dependencies:** SirNukes Mod Support APIs (`ws_2042901274`, for right-click context menu & Extension Options), Extra UI API, Lua Log API
- **Languages:** English (`0001.xml`), Russian (`0001-l007.xml`)
- **License:** [MIT](LICENSE)

---

## Key Features (EN)

- **Takeover Relation Scaling Fix (v0.7.8):** fixed `Acquire_Station` hostile takeover threshold (`0.15` -> `0.032`, i.e. `+15` UI instead of `+22`) and switched relation penalties from fixed raw `-0.06/-0.03/-0.01` to logarithmically scaled UI drops (`-4/-3/-1` UI points, clamped above `-0.009` so a buyout alone cannot flip a non-war faction hostile).
- **Shipyard Accounting & Cycle P&L UI (v0.7.7):** fixed `OnShipBuildFinished` to cover NPC waiting job ships (`buildobject`) and upgrades/restocks (`isshipmodification` with `price` or `OnShipBuildStarted` ware-cost snapshot), expanded defense tenders to scan all shipyards/wharfs/equipment docks for deficits, and added header next-cycle timer + Portfolio Last Cycle P&L breakdown.
- **Realism Overhaul — Stages 1–3 (v0.7.4–v0.7.6):** accrual accounting (`ΔInventory` + `OPEX` + `OnShipBuildFinished`), limited liability (no `$RiskFee`), hourly P/E, real secondary market, founder capital seeding, direct shareholder `$DivArrears` + `$OpDeficit`, rating-based loans (`AAA..B`, 4 cycles), tender escrow, fiduciary directives (`sales` equal 3% to all peaceful members + 5% mgmt fee), fair squeeze-out + diplomatic fallout, IPO tender offers (`+15%`), anti-conflict lobbying rules (`Lib_Check_Lobby_Conflict`), random auto-resolution pool, progressive player & NPC dues (`0.15%`, `50k–500k Cr`), symmetric `25%` BaseVal insurance capped at `FreeFund / 4` (int64-safe pro-rata), symmetric `80%` delisting buyout with loan/bond settlement, rolling `TakeoverCount` decay and symmetric antitrust surcharge, XL/L fleet weight scan, weighted Federation consensus, and deposit refund on admission veto.
- **Economic Balance Overhaul (v0.7.3):** closed IPO/Buyback and NPC buyback flip arbitrage (`AvgProfit > 0` required for IPO/auction, 2-cycle cooldowns), added unencumbered `FreeFund` liquidity reserve (`GuaranteeFund - BondLiabilities`), capped player bonds at `40M Cr` (`0.4%/cycle`, up to `+8` Credit Score reserve), lowered loan rate to rating-based `AAA..B` and fixed double-seizure default bug, imputed `12%` service margin for shipyards/wharfs/eqdocks, made control premiums step-invariant (`+10% >50%`, `+20% >80%`), rebalanced `subsidy` (`5%`) and `tariff` (`6%`), aligned antitrust cap to `40%`, introduced progressive member dues (`0.15%`, `50k–500k Cr`), capped defense combat bounties (`2M Cr`), decayed turnover (`-15%/cycle`), and returned NPC debt repayments to the Fund.
- **Top-Bar Button & Linked Market News (v0.7.1):** native `Helper.topLevelMenus` entry next to the Map button (with `maxTableCols` overflow guard and toggle in settings), making `SirNukes` optional. Structured **News** tab + recent station news block explaining why prices moved (`bullish` / `bearish` / `neutral`) with **Open** and **Map** jump buttons.
- **Station Focus & Map Navigation (v0.7.0):** right-click a station to open its focused view with charts, or right-click empty map space to open the full Exchange list. Readable sector column with cluster tooltips and a **Show on Map** button across views.
- **Autonomous NPC Bot AI (v0.7.0):**
  - Prioritized anti-takeover buybacks (`Lib_Npc_Buyback`).
  - Profitability / P/E / strategic auction bidding (`Lib_Eval_Auction_Bidder`) and smart secondary/primary market trading (`Lib_Npc_Market_Trades`).
  - NPC Senate lobbying (`Lib_Npc_Senate_Actions`) and Chairman Veto for major members (`>=25%` influence).
  - NPC Guarantee Fund bonds and loans (`Lib_Npc_Finance_Actions`) with default auction enforcement.
  - NPC 50%+ station directives (`sales` / `supply` / `defense_repair`).
  - Real zero-spawn NPC trader dispatch (`Lib_Npc_Dispatch_Tender_Ships`) for open supply tenders.
  - Market-driven station module expansion (`Lib_Npc_Expand_Production` via `create_construction_sequence` + `add_build_to_expand_station`).
- **Sovereign Finances & Credit Ratings (AAA..D):** real state Treasury, Debt, and Cycle P&L for every member state.
- **Honest Free Float & P/E Pricing:** dynamic privatization, Book Value + P/E valuation, and `MarketMult` momentum with mean reversion.
- **Named-State Player IPOs:** shares are bought by real solvent member states recorded in `$NpcHolders`.
- **Senate, Supply Tenders & Guarantee Fund:** voluntary membership, conscious targeting, public tenders (`+25-28%` bonus), fleet defense bounties, collateralized loans, and Consortium bonds.
- **Native Lua Helper Analytics:** 24-cycle charts, credit ratings, telemetry, and cross-holdings flowchart.

## Installation (EN)

Clone directly into your X4 `extensions` folder:

```bash
git clone https://github.com/solodov123123-blip/x4-consortium.git "<X4 Foundations>/extensions/ig_consortium"
```

---

## Основные возможности (RU)

- **Исправление штрафа репутации при поглощении (v0.7.8):** в `Acquire_Station` порог враждебного поглощения исправлен с `0.15` (`+22` UI) на `0.032` (`+15` UI), а фиксированные raw-штрафы `-0.06/-0.03/-0.01` заменены на логарифмически масштабируемые шаги в очках UI (`-4/-3/-1` очка с потолком не ниже `-0.009`, чтобы выкуп сам по себе не объявлял войну).
- **Учёт верфей и P&L цикла в UI (v0.7.7):** исправлен `OnShipBuildFinished` для учёта NPC waiting job ships (`buildobject`) и апгрейдов/пополнений (`isshipmodification` по `price` или снимку ресурсов `OnShipBuildStarted`), тендеры обороны проверяют все верфи/порты/доки на дефицит, в шапку добавлен таймер до следующего цикла, а в Портфель — разбивка P&L последнего цикла.
- **Переработка реализма — этапы 1–3 (v0.7.4–v0.7.6):** учёт по методу начисления (`ΔInventory` + `OPEX` + `OnShipBuildFinished`), ограниченная ответственность (убран `$RiskFee`), часовой P/E, реальный вторичный рынок, учредительный капитал, адресные долги по дивидендам `$DivArrears` + `$OpDeficit`, риск-ориентированные займы (`AAA..B`, 4 цикла), эскроу тендеров, фидуциарные директивы (`sales`: 3% всем мирным членам + 5% комиссия управляющего), честный squeeze-out с дип. последствиями, тендерная оферта выкупа IPO (`+15%`), запрет лоббирования против собственных интересов (`Lib_Check_Lobby_Conflict`), случайный пул авто-резолюций, симметричные прогрессивные взносы игрока и NPC (`0.15%`, `50k–500k Cr`), симметричная страховка `25%` BaseVal (лимит `FreeFund / 4`, безопасный `pro-rata` расчёт), делистинг по единой ставке `80%` с урегулированием займов/облигаций, затухание `TakeoverCount` и симметричная антимонопольная наценка, вес боевого флота XL/L, взвешенный консенсус Федерации и возврат депозита при вето на заявку.
- **Ребаланс экономики (v0.7.3):** закрыты арбитражи IPO/Buyback и флипа выкупа NPC (для IPO/аукциона требуется `AvgProfit > 0`, пауза 2 цикла), добавлен резерв свободной ликвидности `FreeFund` (`GuaranteeFund - обязательства по облигациям`), лимит облигаций игрока `40M Cr` (`0.4%/цикл`, до `+8` к кредитному рейтингу), ставки займов по рейтингу `AAA..B` и исправлен двойной дефолт, вменяемая сервисная маржа верфей/доков `12%`, премия контроля инвариантна к шагу (`+10% >50%`, `+20% >80%`), перебалансированы `subsidy` (`5%`) и `tariff` (`6%`), порог антимонополии `40%`, прогрессивные взносы (`0.15%`, `50k–500k Cr`), лимит боевых премий обороны (`2M Cr`), затухание оборота (`-15%/цикл`), возврат погашений долга NPC в Фонд.
- **Кнопка в верхней панели и новости рынка (v0.7.1):** нативная иконка в `Helper.topLevelMenus` рядом с Картой (с защитой от переполнения `maxTableCols` и переключателем в настройках), `SirNukes` теперь опционален. Вкладка **«Новости»** и блок последних новостей в карточке станции с объяснением причин движения цен (`bullish` / `bearish` / `neutral`) и кнопками **«Открыть»** / **«Карта»**.
- **Фокус на станции и карта (v0.7.0):** ПКМ по станции открывает фокус с графиками, ПКМ по пустому месту на карте — полный список Биржи. Читаемая колонка сектора с подсказкой кластера и кнопка **«На карте»** в разделах.
- **Автономный ИИ NPC-ботов (v0.7.0):**
  - Приоритетная защита от поглощения и обратные выкупы (`Lib_Npc_Buyback`).
  - Оценка прибыльности, P/E и стратегии на аукционах (`Lib_Eval_Auction_Bidder`) и умный рынок (`Lib_Npc_Market_Trades`).
  - Лоббирование NPC в Сенате (`Lib_Npc_Senate_Actions`) и право вето для крупных членов (`>=25%` влияния).
  - Займы и облигации NPC в Гарантийном фонде (`Lib_Npc_Finance_Actions`) с дефолтным аукционом.
  - Директивы NPC при доле `>=50%` (`sales` / `supply` / `defense_repair`).
  - Отправка реальных NPC-торговцев на открытые тендеры (`Lib_Npc_Dispatch_Tender_Ships`, zero-spawn).
  - Расширение производственных модулей по спросу (`Lib_Npc_Expand_Production` через `create_construction_sequence` + `add_build_to_expand_station`).
- **Суверенные финансы и рейтинги (AAA..D):** реальная Казна, Долг и P&L цикла у каждого государства-участника.
- **Честный Free Float и оценка P/E:** динамическая приватизация, фундаментальная оценка и импульс рынка `MarketMult`.
- **Поимённые IPO игрока:** акции выкупают реальные платёжеспособные государства в `$NpcHolders`.
- **Сенат, тендеры и Гарантийный фонд:** добровольное членство, выбор целей, публичные тендеры (`+25-28%`), боевые премии флота, займы под залог и облигации.
- **Нативная Lua-аналитика (`Helper`):** 24-цикловые графики, рейтинги, телеметрия и схема перекрёстных владений.

## Установка (RU)

Клонируйте напрямую в папку `extensions` игры:

```bash
git clone https://github.com/solodov123123-blip/x4-consortium.git "<X4 Foundations>/extensions/ig_consortium"
```
