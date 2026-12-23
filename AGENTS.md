# AI Tycoon — Agent Instructions

Read `README.md`, `Docs/GDD.md`, `Docs/ARCHITECTURE.md`, and `Docs/ROADMAP.md` before making substantial changes.

## Engine and platform
- Target **Godot 3.5 stable** and Godot 3.5-compatible GDScript only.
- This is a 2D desktop management game.
- Do not use Godot 4-only syntax or APIs (`@export`, `@onready`, `await`, `CharacterBody2D`, `Node3D`, etc.).
- Keep performance suitable for Intel HD 4400-class integrated graphics and 8 GB RAM.

## Design constraints
- Start date: January 2014.
- Starting company: small AI startup with $100,000.
- Historical technology availability provides a grounded timeline, but player and competitor actions can create alternate outcomes.
- This is a connected management simulation, not a clicker.
- Planned features in the GDD are not necessarily implemented. Follow the current roadmap phase and task scope.

## Architecture
- Keep simulation/domain logic separate from UI presentation.
- Use scheduled daily, weekly, monthly, quarterly, and yearly updates.
- Do not run full market/competitor/employee simulation every frame.
- Use data-driven definitions where practical.
- Keep finance and progression changes traceable and testable.
- Avoid unnecessary global singletons and duplicated business rules.

## Code quality and safety
- Make the smallest coherent change that solves the task.
- Use clear names, focused scripts, validation, and useful error messages.
- Do not silently swallow errors.
- Do not add dependencies without explaining why.
- Never commit API keys, passwords, tokens, credentials, or personal data.

## Testing and reporting
- Test with Godot 3.5 whenever practical.
- For bug fixes, include reproduction steps or a regression test.
- Never claim something works unless it was tested.
- Report changed files, tests performed, known limitations, and follow-up work.
- Update documentation when design or architecture changes.

## Collaboration
- Treat `main` as the stable integration branch.
- Use focused feature branches for substantial work.
- Do not force-push or overwrite another contributor's changes.
- Review diffs before committing; exclude unrelated and generated files.
