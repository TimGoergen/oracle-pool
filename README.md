# Oracle Pool

Top-Down Portrait Arcade Billiards & Physics Toy for **Godot 4.5.1 Standard (GDScript)**.

## Repository Structure
- `game/` — Godot 4.5.1 project (`game/project.godot`, `game/export_presets.cfg`, `game/src/`, `game/tests/`)
- `.github/workflows/build.yml` — CI/CD pipeline (headless tests, Windows + Android exports, Inno Setup installer, GitHub pre-release on `main`, Firebase App Distribution on `main` & `feature/**`)
- `build/` — `setup.iss` (Inno Setup 6) and `build.bat` (local mirror build script)
- `tools/run_gates.ps1` — Local verification gate runner (unit tests + headless boot check)
- `.agents/rules/git_workflow.md` — Branching and atomic git workflow rules

## Verification Gates
```powershell
powershell -File tools\run_gates.ps1
```
Exit code `0` indicates all headless unit tests and the project boot check passed.

## Implementation Roadmap
- [x] **Milestone 1:** Core 3D-Spin Physics & Headless CLI Tests
- [x] **Milestone 2:** Synchronous Lookahead Predictor & 2.5D Table Rendering
- [x] **Milestone 3:** Portrait Touch Control HUD & Upgrade System
- [x] **Milestone 4:** Rule Engine State Machines (8-Ball / 9-Ball) & AI System
- [x] **Milestone 5:** Procedural Audio, Haptics & Mobile Polish
- [x] **Milestone 6:** Progression, Credits, Chargeable Active Skills & Expanded Random Solo Mode *(implemented on `feature/milestone-6-progression` — see [docs/MILESTONE_PLANS.md](docs/MILESTONE_PLANS.md))*
- [x] **Milestone 7:** Grounded Table Physics, Spin Settling & Real Impact Dynamics *(implemented on `feature/milestone-7-physics-realism` — see [docs/MILESTONE_7_PHYSICS_REALISM.md](docs/MILESTONE_7_PHYSICS_REALISM.md))*
- [ ] **Milestone 8:** Visual Grounding & Familiar Ball Roll Cadence *(Plan approved, ready for implementation — see [docs/MILESTONE_8_VISUAL_GROUNDING.md](docs/MILESTONE_8_VISUAL_GROUNDING.md))*
- [ ] **Milestone 9:** Competitive Rules Polish & Daily Challenge *(Planning required before implementation — see [docs/MILESTONE_PLANS.md](docs/MILESTONE_PLANS.md))*
- [ ] **Milestone 10:** Player Stats, Achievements & Deterministic Shot Replay / Rewind *(Planning required before implementation — see [docs/MILESTONE_PLANS.md](docs/MILESTONE_PLANS.md))*
- [ ] **Milestone 11:** Visual Theme, Juice & Table Customization *(Planning required before implementation — see [docs/MILESTONE_PLANS.md](docs/MILESTONE_PLANS.md))*
