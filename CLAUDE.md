# Oracle Pool — Project Instructions

Oracle Pool is a Godot 4.5.1 / GDScript top-down portrait arcade billiards & physics toy.
The Godot project lives in the `game/` subfolder (`game/project.godot`, `game/export_presets.cfg`).
The repo root also holds `.github/workflows/build.yml`, `build/` (Inno Setup + local build script),
`tools/` (verification gates), and `.agents/rules/git_workflow.md`.

## Hard rules
- **GDScript only.** Prioritize human readability — clear names, strict typing, brief comments on non-obvious math.
- **Deterministic 480Hz physics.** Live simulation (`BilliardsPhysics`) and lookahead (`TrajectoryPredictor`) must stay mathematically aligned within `<= 0.1 mm`.
- **Atomic Git Execution.** Always execute `git` commands as single, unchained commands (e.g. `git status`, `git add -A`, `git commit -m "..."`, `git push origin feature/...`). Never chain multiple commands with `;`, `&&`, or shell wrapper scripts.
- **Always Commit and Push.** After finishing and verifying a task (`tools\run_gates.ps1`), stage all changes, commit with a clear message, and push to the active `feature/**` branch. Never leave uncommitted or unpushed work.

## Code map (`game/`)
- `src/core/physics/` — headless 480Hz 3D-on-2D physics (`BallState.gd`, `BilliardsPhysics.gd`, `TrajectoryPredictor.gd`).
- `src/core/rules/` — 8-Ball, 9-Ball, and Arcade rule state machines (Milestone 4).
- `src/core/ai/` — deterministic lookahead AI solver (Milestone 4).
- `src/table/` — 2.5D table playfield (`Table.tscn`, `Ball.tscn`, `TrajectoryRibbon.gd`).
- `src/ui/` — portrait touch HUD (`SpinWidget`, `VernierWheel`, `PowerPlunger`, `SandboxPanel`) (Milestone 3).
- `src/shaders/` — `ball_spin.gdshader` and `trajectory_ribbon.gdshader`.
- `tests/` — headless unit test runner (`tests/test_runner.gd`) and unit suites (`tests/unit/`).

## Build / verify (headless)
Godot 4.5.1 Standard is **NOT on PATH** — invoke by absolute path:
`D:\Downloads\Godot_v4.5.1-stable_win64\Godot_v4.5.1-stable_win64_console.exe`
- Run all gates + boot check: `powershell -File tools\run_gates.ps1`
- Run unit tests directly: `<godot> --headless --path game --script res://tests/test_runner.gd`
- Boot check: `<godot> --headless --path game --quit-after 90`

**GOTCHAS:**
- A NEW `class_name` isn't in the global class cache until a project import. Run
  `<godot> --headless --editor --quit --path game` first, or `--script` errors "Could not resolve external class".
- That editor import **rewrites `game/project.godot`** (reorders sections, strips comments) — `git restore game/project.godot`
  afterward if you don't want formatting churn.
- **`*.import` is gitignored.** If you ever change an asset's import settings from defaults, `git add -f` that `.import`.

## Repo / git
- `feature/**` branches run headless tests, build a signed Android APK, and ship to Firebase App Distribution on every push.
- Pushes/merges to `main` run the full release build (Windows Inno Setup installer + Android APK + GitHub pre-release + Firebase).
- Never commit directly to `main` after initial repo bootstrap — use `feature/**` branches and merge when ready.
