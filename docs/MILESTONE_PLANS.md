# Oracle Pool — Upcoming Milestone Plans (Milestones 6–9)

> **MANDATORY GATE — PLANNING REQUIRED BEFORE IMPLEMENTATION**
>
> Each milestone below is a **high-level roadmap outline only**. **No implementation code may begin** for any milestone until a dedicated **Pre-Implementation Planning Phase** is completed and explicitly approved by the user.
>
> Before starting implementation on a milestone:
> 1. Run a dedicated planning session (e.g., `/plan` or `/grill-me`) covering UI/UX flows, data schemas, balance/tuning numbers, edge cases, and test coverage.
> 2. Resolve every item listed under **"Planning Decisions Required Before Implementation"** for that milestone.
> 3. Produce a concrete, file-by-file implementation plan and get explicit user sign-off.
> 4. Implement on a `feature/milestone-N-...` branch and verify all gates (`tools/run_gates.ps1`) + visual checks before merging to `main`.

---

## Milestone 6: Progression, Currency & Upgrade Shop

**Status:** `[ ] Not Started — PLANNING REQUIRED BEFORE IMPLEMENTATION`

### Objective
Turn the existing 5-tier upgrade matrix in `game/src/data/upgrades/UpgradeData.gd` (**Oracle Sight**, **Vibrio Mastery**, **Strike Power**, **Vernier Precision**) into a persistent, rewarding progression loop so players earn currency through play and purchase upgrades instead of relying on the Toy Sandbox.

### Proposed High-Level Scope
- **Currency & Reward Engine:** Award coins/credits for pocketing balls, combos/run-outs, bank shots, clearing Solo racks, winning 8-Ball/9-Ball matches, and clearing Arcade stages.
- **Persistent Player Progression:** Extend `game/src/core/GameStateStore.gd` to persist currency balance, unlocked upgrade tiers (1–5 per stat), and separate Toy Sandbox overrides from earned progression.
- **Upgrade Shop UI:** Add an **Upgrades** entry point on `StartScreen.tscn` (and optionally post-match/between rounds) displaying current balance, tier indicators (1–5), stat effect previews, and purchase confirmation.
- **Post-Match Reward Summary:** Enhance `HUD.tscn` / `ResultBanner` to break down earned rewards at the end of a rack or stage.

### Planning Decisions Required Before Implementation
- [ ] **Economy & Pricing Curve:** Exact reward values per mode/shot type and coin cost for Tiers 2–5 of each upgrade.
- [ ] **Default Starting Tiers:** Whether new players start all 4 upgrades at Tier 1 (currently `vibrio_mastery_tier`, `strike_power_tier`, and `vernier_precision_tier` default to Tier 3 while `oracle_sight_tier` defaults to Tier 1).
- [ ] **Sandbox vs. Progression Separation:** Confirm whether Toy Sandbox remains an always-available free test mode (disabling coin rewards while overrides are active) or unlocks later.
- [ ] **Start Screen Layout:** Where the Shop / Upgrades button and coin balance sit in the bottom third of `StartScreen.tscn` without crowding Continue / Start / Settings.
- [ ] **Reset / Prestige Options:** Whether Settings needs a "Reset Progression" confirmation dialog.

### Planned Verification Gates
- Unit tests verifying deterministic reward calculation, insufficient-funds rejection, tier clamping (1–5), JSON persistence round-trip, and Sandbox isolation (no corrupted earned tiers).
- Visual screenshot verification of the Upgrade Shop and Start Screen at 16:9 and 20:9 portrait aspect ratios.
- Full `tools/run_gates.ps1` pass.

---

## Milestone 7: Competitive Rules Polish & Daily Challenge

**Status:** `[ ] Not Started — PLANNING REQUIRED BEFORE IMPLEMENTATION`

### Objective
Expose the competitive rules features already modeled in the rule engines (`EightBallRules.gd`, `NineBallRules.gd`, `BilliardAI.gd`) with clean mobile-first UI, and introduce a repeatable seeded **Daily Challenge** mode.

### Proposed High-Level Scope
- **AI Difficulty Selection:** Surface `BilliardAI.Difficulty` (`ROOKIE`, `INTERMEDIATE`, `ORACLE_MASTER`) in the `StartScreen` Game Mode dialog and in-game `SettingsPanel` when playing 1P vs AI.
- **8-Ball Called Pocket UI:** When a player has cleared their group and is shooting for the 8-ball, highlight pockets on `Table.gd` and allow tapping a pocket to set `EightBallRules.called_pocket_id` (already supported in `EightBallRules.gd`).
- **9-Ball Push-Out UI:** Wire up the `TurnState.PUSH_OUT_OFFER` flow already implemented in `NineBallRules.gd` (offer "Declare Push-Out" after a legal break, and let the opponent or AI choose "Accept" vs. "Pass Back").
- **Daily Seeded Challenge:** Generate a deterministic daily puzzle/rack from the calendar date (`YYYY-MM-DD` seed) with a par shot target, daily completion flag, and personal best score saved via `GameStateStore.gd`.

### Planning Decisions Required Before Implementation
- [ ] **Called Pocket Strictness:** Should calling a pocket on the 8-ball be mandatory before shooting, or auto-default to the aimed pocket with tap-to-override?
- [ ] **9-Ball AI Push-Out Strategy:** Define simple heuristics for when `BilliardAI` declares, accepts, or passes back a Push-Out.
- [ ] **Daily Challenge Format:** Choose between a fixed-layout 15-ball speed clear, a generated trick-shot puzzle (with obstacles), or a rotating par-shot rack, and decide how solvable racks are guaranteed.
- [ ] **Mode Dialog Layout:** How to fit AI Difficulty + Daily Challenge cleanly into `StartScreen`'s mode selection modal without clutter on mobile screens.

### Planned Verification Gates
- Unit tests for 8-Ball called-pocket enforcement (win on called pocket vs. loss on wrong pocket), 9-Ball Push-Out accept/pass transitions, AI difficulty routing, and deterministic Daily Challenge seed generation.
- Visual verification of pocket call highlights, Push-Out dialog, and updated mode dialog.
- Full `tools/run_gates.ps1` pass.

---

## Milestone 8: Player Stats, Achievements & Deterministic Shot Replay / Rewind

**Status:** `[ ] Not Started — PLANNING REQUIRED BEFORE IMPLEMENTATION`

### Objective
Leverage Oracle Pool's 100% deterministic 480Hz physics (`BilliardsPhysics.gd`) to deliver career stats, unlockable achievements, and instant deterministic shot replay / optional rewind mechanics.

### Proposed High-Level Scope
- **Persistent Career Stats:** Track matches played/won by mode, best (fewest-shot) Solo Clear, longest consecutive pocketing streak, total balls pocketed, bank shots, caroms, and total fouls in `GameStateStore.gd`.
- **Achievements / Milestones:** Data-driven achievement definitions (e.g., *Break & Run*, *Bank Shot Specialist*, *Clean Sweep*, *Defeat Oracle Master AI*) with non-intrusive toast notifications on unlock and optional coin rewards tying back to Milestone 6.
- **Deterministic Shot Replay:** Record lightweight pre-shot snapshots (`balls` state + `strike_vector` + `spin_offset` + `cue_elevation_rad`) and allow replaying the last shot (normal or slow-motion) directly through the deterministic simulation.
- **Optional Oracle Rewind:** Decide during planning whether to offer limited "Oracle Rewind" undo tokens (e.g., in Solo / Arcade modes) using the exact same pre-shot snapshot.
- **Navigation Polish:** Add a **"Return to Start Screen"** option in `SettingsPanel.gd` (auto-saving the active game so Continue works immediately).

### Planning Decisions Required Before Implementation
- [ ] **Shot Classification Rules:** Exact definitions for tracking Bank Shots (rail contact before pocket), Combos (object-ball-to-object-ball pocket), Caroms, and Break & Run.
- [ ] **Replay Controls & UX:** Where the "Replay Last Shot" button lives (e.g., subtle HUD button after a highlight shot vs. always available) and playback speeds (`1.0x` / `0.5x`).
- [ ] **Rewind / Undo Scope:** Whether Undo/Rewind is enabled in Solo/Arcade only, capped per match, or omitted from competitive 8-Ball/9-Ball.
- [ ] **Stats & Achievements UI Location:** Dedicated modal/tab reachable from `StartScreen` and/or `SettingsPanel`.

### Planned Verification Gates
- Unit tests proving deterministic replay reproduces identical end-of-shot ball coordinates (`<= 0.1 mm`) and pocketed IDs, plus stats/achievement persistence and unlock conditions.
- Visual verification of Stats/Achievements screens and achievement toast layout under safe-area insets.
- Full `tools/run_gates.ps1` pass.

---

## Milestone 9: Visual Theme, Juice & Table Customization

**Status:** `[ ] Not Started — PLANNING REQUIRED BEFORE IMPLEMENTATION`

### Objective
Unify the in-game visual presentation with the neon cosmic identity of `Neon Oracle Pool in Deep Space.png`, add selectable table/cue cosmetics, and elevate moment-to-moment tactile "juice" without compromising aiming clarity or 60fps mobile performance.

### Proposed High-Level Scope
- **Selectable Table Themes & Cues:** Data-driven theme resources (e.g., **Classic Walnut & Emerald**, **Neon Deep Space**, **Midnight Carbon**) controlling backdrop, rail wood/trim, felt color, casting metal, trajectory tint, and cue stick styles — unlockable or selectable via Settings / Shop.
- **Pocketed Ball Tray in HUD:** Compact visual display of pocketed balls (or remaining Solids/Stripes in 8-Ball, next target order in 9-Ball) integrated cleanly within safe-area header/footer bounds.
- **Impact & Shot Juice:** Lightweight, pooled particle effects (subtle chalk puff on cue strike, crisp impact sparks on high-speed collisions, pocket glow pulse) and floating callout labels (`BANK SHOT!`, `COMBO x3!`, `CLEAN CLEAR!`).
- **Audio Layering Polish:** Optional subtle ambient space/lounge toggle and distinct cue/rail/pocket audio variations in `SoundFX.gd`.

### Planning Decisions Required Before Implementation
- [ ] **Theme Palette & Contrast Standards:** Ensure every theme maintains high ball-to-felt contrast and crisp white/gold trajectory readability on mobile OLED displays.
- [ ] **Cosmetic Unlock Model:** Which themes/cues are free by default vs. purchasable with Milestone 6 coins or unlocked via Milestone 8 achievements.
- [ ] **HUD Real Estate for Ball Tray:** Exact placement of the pocketed-ball tray so it never crowds the camera cutout spacer, turn status text, or table playfield size.
- [ ] **Performance Budget:** Verify particle/shader additions keep frame times smooth on mid-range Android devices and do not impact headless tests or predictor benchmarks.

### Planned Verification Gates
- Visual screenshot verification of every table theme, cue style, and HUD ball tray at 16:9 and 20:9 portrait resolutions.
- Unit tests for theme/cosmetic persistence, HUD safe-area compliance with the ball tray, and callout trigger logic.
- Full `tools/run_gates.ps1` pass.
