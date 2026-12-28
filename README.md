# Consortium (`ig_consortium`) — X4: Foundations 9.00

Galactic corporate alliance overlay built on top of existing factions (zero-spawn: no new spawned faction or ship bloat).

- **Version:** `v0.7.0` (`version="70"`)
- **Compatibility:** X4: Foundations `9.00` (`save="false"`)
- **Required dependency:** SirNukes Mod Support APIs (`ws_2042901274`)
- **Optional dependencies:** Extra UI API, Lua Log API
- **Languages:** English (`0001.xml`), Russian (`0001-l007.xml`)
- **License:** [MIT](LICENSE)

---

## Key Features (EN)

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
