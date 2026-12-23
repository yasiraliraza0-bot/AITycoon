# Claude Guidance — AI Tycoon

Read `AGENTS.md` first; it contains shared rules for every coding agent. Then read the GDD, architecture, and roadmap.

## Non-negotiable constraints
- **Godot 3.5 stable**, not Godot 4.
- Godot 3.5-compatible GDScript.
- 2D management / business simulation.
- Optimize for modest hardware, including Intel HD 4400 integrated graphics and 8 GB RAM.
- Starting scenario: January 2014, small AI startup, $100,000 starting capital.
- Historically grounded technology eras with alternate-history outcomes.

## Working method
1. Inspect the current repository and task before editing.
2. For multi-file work, outline a short plan.
3. Work only within the requested scope.
4. Keep simulation systems independent from UI scenes.
5. Use scheduled simulation ticks rather than expensive per-frame world simulation.
6. Verify Godot 3.5 API compatibility when uncertain.
7. Run relevant tests and clearly state what was and was not verified.
8. Update design documents when decisions change.

## GDScript warning
Do not use Godot 4 annotations, renamed node classes, or APIs. Avoid `@export`, `@onready`, `await`, `CharacterBody2D`, and `Node3D`.

## Design direction
This is a detailed tycoon game, not a clicker. Research, staff, computing resources, product development, customers, finances, and competitor decisions must interact. Implement incrementally; do not attempt the entire simulation in one change.
