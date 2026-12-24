# AI Tycoon — Development Roadmap

Build a runnable, testable game at every phase. Mark items complete only after implementation and verification.

## Phase 0 — Pre-production
- [x] Establish repository and collaboration guidance.
- [x] Record core concept and major systems.
- [x] Define Godot 3.5 and performance constraints.
- [ ] Approve first playable scope.
- [x] Create initial Godot 3.5 project skeleton.

## Phase 1 — Playable foundation
Implemented; awaiting a manual playtest on the target hardware. Includes one starter research project and optional consulting income.

- Main menu and new-game flow.
- Company name and basic profile.
- Start January 2014 with $100,000.
- Calendar, pause, and speed controls.
- Basic player company state.
- Daily income/expense processing.
- Finance dashboard.
- Save/load and basic validation.

**Exit criteria:** create a company, advance time, see predictable finance updates, and save/load without losing state.

## Phase 2 — Office and employees
Implemented; awaiting manual playtest. Balance values live in `Data/office.json`. Rooms cannot yet be demolished or furniture moved.

- Basic 2D office scene.
- Employee data and role definitions.
- Hiring, salaries, employee list, and detail view.
- Assign staff to teams/projects.
- Office capacity and simple upgrades.

**Exit criteria:** hiring changes both company state and finances; office view reflects the same employee data.

### Office tiers
Eight tiers implemented (`Data/office_tiers.json`). Upper tiers need product revenue (Phase 4) before they are realistically affordable.

## Phase 3 — Research
Implemented on the `integration/phase-3-research` branch; awaiting automated validation and manual playtesting. Technologies are in `Data/research.json`, with compute supplied by Infrastructure and product unlocks consumed by Phase 4.

- Technology definitions and prerequisite graph.
- Research branches and unlocks.
- Project setup and progress.
- Staff assignment and computing requirements.
- Costs, completion outcomes, and breakthroughs.

**Exit criteria:** research is reproducible, prerequisites are enforced, and completed research unlocks a usable capability.

## Phase 4 — Products
Implemented; awaiting manual playtest and balancing.

- Product categories and definitions.
- Development projects and resource allocation.
- Product evaluation and release.
- Pricing, operating costs, version updates.
- Basic customer feedback.

**Exit criteria:** player can create, release, and maintain a product with visible financial/market effects.

## Phase 5 — Living industry
- Market sectors and demand.
- Customer groups and contracts.
- Competitor state and scheduled decisions.
- Product competition and market share.
- World news and industry events.

**Exit criteria:** player and competitors influence shared markets, and major changes are understandable.

### Marketing, reputation and PR
A first company-level marketing loop is implemented in `Scripts/Marketing/Marketing.gd`: paid campaigns, daily reach/customer acquisition, campaign completion, reputation categories, and one-shot PR decisions. Campaigns use the existing company finance ledger and are persisted in the unified save format (version 4; Phase 5 originally introduced them as save version 3, and marketing-only version 3 saves still load and migrate). This is a foundation, not the complete living-industry simulation; products, customer segments, market share, competitor campaigns and richer PR event generation remain open.

### Industry news
The news feed is implemented (`Scripts/Simulation/News.gd`, `Data/Events/industry_news.json`): a deterministic schedule of historical headlines that can temporarily shift consulting demand and research costs. Competitor-driven events and market-share effects remain open Phase 5 work.

## Phase 6 — Infrastructure and finance expansion
### Infrastructure (implemented, awaiting manual playtest)
- [x] Hardware inventory and upgrades (`Data/hardware.json`, `Scripts/Infrastructure/Infrastructure.gd`).
- [x] Server management: racks, placement, power/cooling limits, wear, repair and decommissioning.
- [x] Historical hardware catalogue with release dates from January 2014 onward.
- [x] Cloud rental and capacity: reserved contracts and metered on-demand units.
- [x] Data centers with construction, expansion and operating limits.
- [x] Infrastructure operating costs and new finance ledger categories.
- [x] Infrastructure UI pages and unified save format version 4 (v1/v2/v3 migration).
- [ ] Investment offers and equity.
- [ ] Loans and repayment.
- [ ] Partnerships and acquisitions in later sub-phases.

See `Docs/INFRASTRUCTURE.md`. The remaining Phase 6 funding items are still pending, so the phase is not complete.

**Exit criteria:** infrastructure and funding choices create meaningful trade-offs reflected in finances.

## Phase 7 — Historical simulation and alternate futures
- Historical technology milestones.
- Regional markets and regulations.
- Dynamic research opportunities.
- Industry events and supply changes.
- Alternate-history balancing and replayability.

**Exit criteria:** industry evolves plausibly without forcing one fixed outcome.

## Phase 8 — Polish and release preparation
- UI consistency and accessibility.
- Tutorials and contextual explanations.
- Balance and difficulty testing.
- Save compatibility and recovery.
- Low-end hardware performance profiling.
- Export and clean-install testing.
- Release documentation.
