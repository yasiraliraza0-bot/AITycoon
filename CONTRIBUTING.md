# Contributing to AI Tycoon

## Before contributing
Read the README, GDD, architecture document, roadmap, and AGENTS.md. The project targets Godot 3.5 stable.

## Workflow
1. Start from the latest `main`.
2. Create a focused branch, e.g. `feature/research-projects` or `fix/save-load-validation`.
3. Make one coherent change at a time.
4. Test with Godot 3.5.
5. Review the diff for accidental changes, generated files, credentials, and unrelated edits.
6. Open a pull request with a clear summary and test results.

## Commit prefixes
- `feat:` new feature
- `fix:` bug fix
- `docs:` documentation
- `refactor:` internal restructuring
- `test:` tests
- `perf:` performance improvement
- `chore:` maintenance

## Pull request checklist
- [ ] Matches the GDD and current roadmap phase.
- [ ] Godot 3.5 compatibility checked.
- [ ] Relevant tests or manual test steps included.
- [ ] No secrets, credentials, or personal data.
- [ ] Documentation updated if needed.
- [ ] No unrelated generated files or assets.

Keep pull requests small and do not merge untested work into `main`.
