# AI Tycoon — Technical Architecture

## 1. Constraints
- Godot 3.5 stable and compatible GDScript.
- 2D desktop management game.
- Lightweight UI and office presentation.
- Target older integrated graphics and modest memory.
- No Godot 4-only APIs.

## 2. Proposed layout
```text
AI-Tycoon/
├── project.godot
├── README.md
├── AGENTS.md
├── CLAUDE.md
├── CONTRIBUTING.md
├── Docs/
│   ├── GDD.md
│   ├── ARCHITECTURE.md
│   └── ROADMAP.md
├── Scenes/
│   ├── Main/
│   ├── Office/
│   └── UI/
├── Scripts/
│   ├── Autoload/
│   ├── Managers/
│   ├── Simulation/
│   ├── Research/
│   ├── Companies/
│   ├── Products/
│   ├── Employees/
│   ├── Finance/
│   ├── Infrastructure/
│   └── UI/
├── Data/
│   ├── Technologies/
│   ├── Companies/
│   ├── Products/
│   ├── Events/
│   └── Markets/
├── Assets/
│   ├── UI/
│   ├── Office/
│   └── Fonts/
├── Tests/
└── Saves/
```
Create folders as implementation requires; do not add empty placeholder folders just to match the diagram.

## 3. System boundaries
- **Application/scene layer:** menus, screens, office presentation, input, visual feedback.
- **Simulation layer:** calendar, scheduled ticks, markets, competitor decisions, event processing. No UI-node dependencies.
- **Domain systems:** company, employee, research, product, infrastructure, market, and finance rules.
- **Data layer:** technology, product, event, company, and market definitions.
- **Persistence layer:** versioned save serialization and validation.

### Game screen layout
`Game.gd` lays out a top stats bar, the current office tier picture (`OfficeView.gd`, cut-outs in `Assets/Offices/main/`), and a vertical icon toolbar on the left (`IconButton.gd`). Pages open in a panel over the office and close with the X, Esc or their toolbar button. Icons are drawn in code. A toolbar button swaps the office for the data-center screen (`DataCenterView.gd`). Data-center pictures are listed per level in `Data/hardware.json`.

### Production pipeline
`Pipeline.gd` (rules, `Data/pipeline.json`) and `ProductionView.gd` (GraphEdit board). Data source -> cleaner -> trainer (which also needs a compute feed) -> optional evaluator -> model. The slowest step limits daily "AI power"; compute shortfall scales it. Power P gives a boost P/(P+5000) that adds up to 20 product quality at development completion and up to triples customer growth. Intelligence trainers (text, coding and others) unlock through research and boost their product categories. Rooms and desks come with each office tier. Data centers must be built small to big. Saved in the optional `pipeline` field; older saves load with an empty board.

## 4. Logical managers
GameManager (session state); TimeManager (date, pause, speed, ticks); CompanyManager; FinanceManager; EmployeeManager; ResearchManager; ProductManager; MarketManager; CompetitorManager; InfrastructureManager; EventManager; SaveManager.

These are logical responsibilities, not a requirement to create a global singleton for every system. Prefer clear ownership and explicit references over excessive global mutable state.

## 5. Time and performance
Do not run full simulation in `_process(delta)`. The frame loop should update presentation and the game clock. Dispatch bounded scheduled updates when simulation intervals are reached. Avoid nested scans over every company, employee, product, and customer each frame. Cache derived values only when invalidation is well-defined. Provide pause and speed controls. Use deterministic seeds where practical.

## 6. Data and persistence
Use an explicit save schema version. Persist domain state, not scene nodes or UI objects. Validate loaded data and handle missing/unknown fields safely. Keep save/load code independent from UI screens and use safe replacement/backup behavior.

The industry news schedule (`Scripts/Simulation/News.gd` + `Data/Events/industry_news.json`) is deterministic and derived entirely from the day counter, so it adds no save fields and no schema version: loading a save from any earlier phase replays the same events.

## 7. Error handling
Report invalid data with diagnostic context. Do not silently replace important missing values. Keep logs useful and do not log secrets or unnecessary personal data.

## 8. Testing
Add deterministic tests for finance calculations, research prerequisites/progress, time scheduling, and save/load. Add integration tests for connected systems and manual scene checks for UI.

## 9. Architectural rule
The UI issues commands and renders results; it is not the authority for game rules. Domain/simulation systems own state transitions, and persistence stores that state.

## 10. Save format versions
- 1: Phase 1.
- 2: adds rooms, upgrades, condition, staff, candidates and hiring/equipment/maintenance ledgers. Version 1 saves migrate on load, and the first overwrite keeps a `.v1` copy. Phase 1 builds cannot read version 2.
- 3: introduced independently by Phase 5 marketing and Phase 6 infrastructure, so two layouts exist:
  - Marketing layout: company-owned marketing campaigns, PR history and reputation scores. Versions 1 and 2 load with default marketing state.
  - Infrastructure layout: hardware inventory, servers, racks, data centers, cloud contracts/on-demand units, and the `infrastructure`, `cloud` and `utilities` ledger categories (see `Docs/INFRASTRUCTURE.md`). Versions 1 and 2 load with empty infrastructure and zeroed new ledger categories.
- 4: unified format holding both the Phase 5 marketing state and the Phase 6 infrastructure state, plus all finance ledger categories. Loading a version 3 save detects which block is present (marketing, infrastructure or both) and fills the missing block with defaults; pre-v4 saves also default missing infrastructure ledger categories to zero. Version 4 saves must contain both blocks and are validated strictly. Migrated saves are rewritten as version 4 on the next save.

## Cross-system rules
- **Compute:** `Infrastructure.total_capacity()` (baseline, hosted servers, cloud contracts, pay-as-you-go) is the only capacity. `Simulation.compute_demand()` adds research, products being worked on, products being served and the extra-demand hook. Office racks and workstations affect research and productivity, not compute.
- **Billing:** subscriptions bill once per calendar month; enterprise contracts in January, April, July and October. The month ledger resets before any charge on the first day.
- **Ledger:** `development` is project budgets; `product_ops` is daily running cost. Version 4 saves without `product_ops` load it as zero.
- **Marketing:** campaign customers are added to released products; public and enterprise reputation scale product growth (neutral at 50).
- **Research:** `TechData` validates the 45-technology prerequisite graph; `Research` owns projects, teams, progress and breakthroughs; `TechEffects.totals()` centralizes completed-technology bonuses. `Company.cloud` is a compatibility mirror; Infrastructure is the authoritative compute pool.
- **Metered compute billing:** reserve the projected PAYG charge and expected workload spend before work. If the reservation is unaffordable, PAYG capacity is disabled for that tick. Reconcile the reservation against research and product compute actually executed, refunding unused capacity.

## Research depth
- 67 technologies in 10 branches (`Data/research.json`). Specialist roles work faster in their branches and slower outside them.
- Project funding is 50%, 100% or 150%. It changes spend, speed and breakthrough chance.
- Every 45 worked days a seeded roll may trigger an event from `Data/research_events.json`.
- Research effects `components`, `sizes`, `quantization`, `context` and `training` unlock model editor options. Existing models keep what they already use. `serving_efficiency` and quantization lower serving compute and running cost.
- Saves add project `funding`, `days`, `delay` and company `discounts` as optional fields; an older `boost` flag loads as 150% funding.

## Interface style
- `Scripts/UI/UI.gd` builds one `Theme` per appearance. Named variants (surfaces, tactile buttons, tabs, studio board) live under its `Tycoon` type.
- Persistent controls use `UI.skin(node, role)` and `UI.ink(label, key)`, so a theme change re-applies them. Page content is rebuilt on a theme change.
- The dock has five groups (`Game.GROUPS`); every page is a tab inside one group.
- `TechTree` keeps pan and zoom in `Game.tree_view`. New installs start on the Light theme; a saved choice is kept.

## Training runs
`Scripts/Products/Training.gd` owns `product.run`: data mix, cleaning, safety, checkpoints, incidents, red team and telemetry. Defaults are neutral, so a small model on public data behaves as before and costs nothing extra. Medium and larger runs pay up front and can hit seeded loss spikes (player decides) or hardware failures (rolled back by checkpoint level). Saves without `run` load the defaults.

## Rival companies
`Data/rivals.json` defines the companies; `Scripts/Rivals/Rivals.gd` owns `company.rivals` (scores per market, health, price wars, recruiting offers, news). Rivals advance once a month; offers expire daily. All chance is seeded from company and day. `market_factor()` scales product customer growth and is neutral while rivals are weak. Older saves have no rival state and get it on the next day.

## Investors and board
`Scripts/Board/Board.gd` owns `company.board` (charter, shares, rounds, board goal and confidence, investor mood, cloud partnership). Rounds and yearly mood are in `Data/investors.json`. Funding is booked as `investment` income, buybacks as `buyback`. Below half the shares, low confidence starts a 90-day warning and then ends the game. Buybacks cost at least what investors paid, so a round cannot be undone at a profit.

## Law and safety
`Data/law.json` defines cases, their choices and the protections; `Scripts/Law/Law.gd` applies them to `company.law`. Cases only open above $5,000 monthly product revenue, at most two at once; after 30 days the last listed choice happens. Fines never create debt. From 2024 a massive training run needs a permit or successful lobbying.

## Business models
`Scripts/Business/Business.gd` owns `product.sales` (free tier, ads, Ultra, API price, white label, open weights, viral traffic) and `company.business` (ventures from `Data/business.json`, idle server rental). With nothing switched on, products earn and load servers as before. Extra product income is added to `revenue_last`; venture income is `company.business.last_income`, and both count as monthly revenue for the board and for legal exposure.

## Data center engineering
`Scripts/Facility/Facility.gd` owns `company.facility` (cooling, layout, water, backup power, interconnect, custom chips, quantum, power plants, edge nodes, site regions, contracts and events). `Infrastructure` reads it for capacity, purchase prices, electricity, cooling, upkeep and wear. All effects are neutral until bought. Summer throttling, power cuts and water fines only reach large setups; chip shortages can happen from 2017.
