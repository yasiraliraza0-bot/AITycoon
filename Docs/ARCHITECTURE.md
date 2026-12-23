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

## 7. Error handling
Report invalid data with diagnostic context. Do not silently replace important missing values. Keep logs useful and do not log secrets or unnecessary personal data.

## 8. Testing
Add deterministic tests for finance calculations, research prerequisites/progress, time scheduling, and save/load. Add integration tests for connected systems and manual scene checks for UI.

## 9. Architectural rule
The UI issues commands and renders results; it is not the authority for game rules. Domain/simulation systems own state transitions, and persistence stores that state.

## 10. Save format versions
- 1: Phase 1.
- 2: adds rooms, upgrades, condition, staff, candidates and hiring/equipment/maintenance ledgers. Version 1 saves migrate on load, and the first overwrite keeps a `.v1` copy. Phase 1 builds cannot read version 2.
- 3: research (completed, projects, breakthroughs, log, cloud). The old single project becomes `nn_foundations`. The first overwrite of an older save keeps a `.v1` or `.v2` copy.

## 11. Research
`TechData` loads and validates `Data/research.json`, `Research` holds the rules, and `TechEffects.totals()` is the only source of research bonuses. Products should read `unlock` and `language_quality` from it.
