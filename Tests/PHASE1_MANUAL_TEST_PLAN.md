# Phase 1 Manual Test Plan

This checklist defines how to verify the first playable AI Tycoon foundation.
It is intentionally engine-version-specific: all project checks target **Godot 3.5 stable**.

## Test environment

Record the following before testing:

- Godot version and build:
- Operating system:
- CPU / RAM / GPU:
- Commit tested:
- Date:
- Tester:

Run the project from a clean checkout when possible. Do not rely on editor state or imported files left over from another machine.

## 1. Project integrity

- [ ] The project opens in Godot 3.5 without a project-conversion prompt.
- [ ] The project starts without parse errors, missing resources, or invalid node references.
- [ ] The main scene is configured correctly in Project Settings.
- [ ] All referenced scenes, scripts, fonts, textures, and data files exist.
- [ ] No Godot 4-only syntax, classes, properties, or methods are used.
- [ ] The project can be closed and reopened without losing configuration.

**Pass condition:** a clean project launch reaches the main menu without errors.

## 2. Main menu and company creation

- [ ] New Game opens company creation.
- [ ] Continue is disabled or safely handled when no save exists.
- [ ] Settings opens a working settings screen or clearly indicates which settings are not implemented yet.
- [ ] Quit exits the application cleanly.
- [ ] Company name accepts ordinary text and trims accidental leading/trailing whitespace.
- [ ] Empty or whitespace-only company names are rejected with a readable message.
- [ ] Founder name validation behaves consistently.
- [ ] Starting difficulty selection is retained when confirming.
- [ ] Confirming creates exactly one new company and opens the game screen.
- [ ] Repeated clicks cannot create duplicate companies or duplicate game scenes.

**Pass condition:** a player can create a company with valid details and enter the simulation.

## 3. Starting state

Verify the first new game starts with:

- [ ] Date: January 2014 (use the exact start day defined by the GDD).
- [ ] Cash: $100,000.
- [ ] The submitted company name and founder name.
- [ ] The intended starter office and initial employee count.
- [ ] No research project running unless the design explicitly starts one.
- [ ] No products released unless the design explicitly starts one.

**Pass condition:** the displayed state and underlying saved state agree.

## 4. Simulation clock

- [ ] The game begins paused or running according to the documented default.
- [ ] Pause stops date progression.
- [ ] 1x advances time at the documented baseline rate.
- [ ] 2x advances time faster than 1x.
- [ ] 5x advances time faster than 2x.
- [ ] Switching speeds does not create multiple active timers.
- [ ] Pausing immediately prevents further day advancement.
- [ ] Returning from another screen does not reset or duplicate the clock.
- [ ] Large frame delays do not cause multiple unintended day updates.
- [ ] Simulation updates are scheduled; expensive economy calculations do not run every rendered frame.

For timing checks, measure several in-game days rather than relying on one tick. Allow for normal timer and frame-scheduling variation.

**Pass condition:** date progression is predictable, speed controls work, and pause truly pauses the simulation.

## 5. Finance integrity

- [ ] The initial cash balance is exactly $100,000.
- [ ] Income increases cash and is recorded in the correct category.
- [ ] Expenses decrease cash and are recorded in the correct category.
- [ ] Daily expenses are charged once per day, not once per frame.
- [ ] Research spending is charged only when a valid project starts or incurs a documented cost.
- [ ] A rejected transaction leaves the balance unchanged.
- [ ] The player cannot accidentally spend more cash than available under the Phase 1 rules.
- [ ] The displayed balance matches the simulation data after each transaction.
- [ ] Pausing prevents time-based recurring charges.
- [ ] Finance totals remain correct after saving and loading.

**Pass condition:** no duplicate charges, unexplained balance changes, or negative cash caused by a rejected purchase.

## 6. Save and load

- [ ] Saving creates data under `user://`, not inside the source repository.
- [ ] The save contains company identity, date, cash, employees, and all other essential Phase 1 state.
- [ ] Continue loads the most recent valid save.
- [ ] Loading restores the exact date and balance.
- [ ] Loading restores the company and founder names.
- [ ] Saving twice updates the intended save rather than creating accidental duplicates.
- [ ] Missing save files are handled without a crash.
- [ ] Malformed or incomplete save data is handled safely with a useful error message.
- [ ] A failed load does not partially overwrite a valid running game state.
- [ ] Save data does not contain API keys, passwords, or other secrets.

**Pass condition:** a save/load round trip restores the same essential state.

## 7. UI and usability

- [ ] All primary navigation buttons open the correct screen or a clearly labelled not-yet-implemented screen.
- [ ] The current date and company name remain visible where appropriate.
- [ ] Cash, revenue, expenses, employee count, reputation, and research status are readable.
- [ ] Text and figures are not clipped at the target 1366x768 resolution.
- [ ] UI remains usable when the company name is long.
- [ ] Disabled controls look disabled and cannot trigger actions.
- [ ] There are no buttons that appear functional but silently do nothing.
- [ ] Resizing the window does not make essential controls inaccessible.

**Pass condition:** the player can understand the company state and navigate the implemented foundation without guesswork.

## 8. Performance and stability

- [ ] The game remains responsive on the project's target low-end hardware.
- [ ] Idle screens do not perform unnecessary continuous work.
- [ ] No unbounded node, timer, or signal creation occurs during normal play.
- [ ] Repeated navigation does not cause steadily increasing memory use or duplicate UI.
- [ ] Running the simulation for at least 30 in-game days does not produce errors or runaway costs.
- [ ] Closing the game during normal play does not corrupt the last completed save.

Record measured frame rate and any freezes rather than marking performance as passed based only on appearance.

## 9. Regression checklist

Run these checks after any change to shared managers, data models, or navigation:

- [ ] New Game still works.
- [ ] Date and speed controls still work.
- [ ] Finance totals still reconcile.
- [ ] Save and Continue still work.
- [ ] No scene or script reference is broken.
- [ ] No new parser or runtime errors appear.

## Bug report template

For each failure, record:

- **Title:**
- **Commit:**
- **Godot version:**
- **Steps to reproduce:**
- **Expected result:**
- **Actual result:**
- **Error output:**
- **Severity:** blocker / major / minor
- **Screenshot or log:** (if available)

## Release gate for Phase 1

Phase 1 is ready for review only when all critical checks pass:

1. Clean project launch.
2. Company creation.
3. Correct January 2014 starting state and $100,000 balance.
4. Reliable pause and speed controls.
5. Correct daily finance updates.
6. Save/load round trip.
7. No known blocker-level errors.

If a check cannot be performed because Godot 3.5 is unavailable in the test environment, mark it **Not tested**. Do not report it as passed.
