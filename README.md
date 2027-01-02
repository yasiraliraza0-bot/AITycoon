# AI Tycoon

A historical AI-industry business simulation game built with **Godot 3.5**.

You start a small AI company in **January 2014** with limited funding, a small office, and a few employees. Research technologies, build AI products, hire specialists, manage infrastructure, compete with fictional industry rivals, and shape an alternate history of the AI industry.

## Project status

**Phases 1, 2, 4, 5 and the infrastructure portion of Phase 6 are implemented on main.** This branch integrates the Phase 3 research tree and project system; it is awaiting automated validation and manual playtesting. Competitors and funding (investment, loans) remain planned.

## Design pillars

- **Historical foundation:** technology milestones follow real-world eras, beginning in 2014.
- **Alternate history:** the player's decisions and competitor strategies can change how the industry develops.
- **Deep management:** research, employees, products, finance, infrastructure, customers, and competition affect one another.
- **Living industry:** fictional parody-inspired companies make their own strategic decisions.
- **Readable simulation:** detailed dashboards and an interactive office, with clear explanations of costs and outcomes.

## Technology and performance

- Engine: Godot 3.5 stable
- Language: GDScript compatible with Godot 3.5
- Initial target: lightweight 2D desktop game
- Performance target: modest integrated graphics and 8 GB RAM
- Prefer event-driven / scheduled simulation updates over expensive per-frame calculations.

## Documentation

- [Game Design Document](Docs/GDD.md)
- [Technical Architecture](Docs/ARCHITECTURE.md)
- [Development Roadmap](Docs/ROADMAP.md)
- [Hardware and Infrastructure](Docs/INFRASTRUCTURE.md)
- [AI coding-agent instructions](AGENTS.md)
- [Claude instructions](CLAUDE.md)
- [Contribution workflow](CONTRIBUTING.md)

## Collaboration

GitHub is the source of truth. Keep changes focused, use feature branches for substantial work, and avoid having multiple agents edit the same files simultaneously. Read the design and architecture documents before implementing features.

## Getting started

1. Open **Godot 3.5 stable**, choose **Import**, and select `project.godot`.
2. Press **F5** to play. Space toggles pause.

Do not use Godot 4. Opening the project in the editor imports the office pictures; for tests on a fresh clone, run `godot --no-window --editor --quit` first. Saves are written to `user://savegame.json`.

### Tests
Run from the project folder:

```
godot --no-window -s Tests/run_tests.gd
godot --no-window -s Tests/run_phase2.gd
godot --no-window -s Tests/run_tiers.gd
godot --no-window -s Tests/run_research.gd
godot --no-window -s Tests/run_research_depth.gd
godot --no-window -s Tests/run_longplay.gd
godot --no-window -s Tests/run_theme.gd
godot --no-window -s Tests/run_training.gd
godot --no-window -s Tests/run_rivals.gd
godot --no-window -s Tests/run_board.gd
godot --no-window -s Tests/run_law.gd
godot --no-window -s Tests/run_business.gd
godot --no-window -s Tests/run_facility.gd
godot --no-window -s Tests/run_research_integration.gd
godot --no-window -s Tests/run_news.gd
godot --no-window -s Tests/run_marketing.gd
godot --no-window -s Tests/run_infrastructure.gd
godot --no-window -s Tests/run_integration.gd
godot --no-window -s Tests/run_products.gd
godot --no-window -s Tests/run_audit.gd
godot --no-window -s Tests/run_ui.gd
godot --no-window -s Tests/smoke.gd
```
`run_tiers.gd` needs imported pictures. `smoke.gd` and `run_ui.gd` expect no existing save and write one, so run them with a temporary user profile.

## Industry news

The `News` page follows a deterministic schedule of historical industry events from `Data/Events/industry_news.json`. Some events temporarily raise or lower consulting demand or research costs; the effect windows are derived from the day counter, so every save stays valid without a format change. `Tests/run_news.gd` covers the schedule.

## License

No open-source license has been selected yet. All rights are reserved by the repository owner unless a license is added.
