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
- **Compute:** `Infrastructure.total_capacity()` (baseline, hosted servers, cloud contracts, pay-as-you-go) is the only capacity. `Simulation.compute_demand()` adds research, products being worked on, products being served and the extra-demand hook. Office racks and workstations affect research speed and productivity, not compute.
- **Billing:** subscriptions bill once per calendar month; enterprise contracts in January, April, July and October. The month ledger resets before any charge on the first day.
- **Ledger:** `development` is project budgets; `product_ops` is daily running cost. Version 4 saves without `product_ops` load it as zero.
- **Marketing:** campaign customers are added to released products; public and enterprise reputation scale product growth (neutral at 50).
- Research is part of version 4: completed technologies, projects and teams, breakthroughs and the log. Saves without it (versions 1, 2, marketing or infrastructure version 3, and earlier version 4) turn the old single project into `nn_foundations`. The first overwrite of such a save keeps a `.pre-research` copy. A research-branch version 3 save is also read, and its rented cloud units become pay-as-you-go units. Its `compute` ledger line is kept. Builds without research cannot read saves written now.

## Research
`TechData` loads and validates `Data/research.json`, `Research` holds the rules and `TechEffects.totals()` is the only source of research bonuses.
- Demand is the sum of what active, staffed and affordable projects require, plus products and the extra-demand hook. Speed uses `Infrastructure.research_compute_factor()`; a shortfall slows research towards half speed. The idle baseline alone gives no surplus bonus.
- On-demand cloud is shared with the Infrastructure page and billed only for units used. Technology can raise its limit and lower its price.
- A person on a product that is in development or updating does no research.
- Products require `nn_foundations`. `language_quality` raises language product quality at release. `unlock` entries are recorded but gate nothing yet.
