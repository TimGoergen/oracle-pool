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

## Milestone 6: Progression, Credits & Chargeable Active Skills

**Status:** `[x] Implemented on feature/milestone-6-progression (Pending Merge to main)`

### Objective
Deliver a persistent Credits (`CR`) progression loop paired with an **Equip-3 Chargeable Active Skills** tactical system — keeping baseline table mechanics crisp and fair while rewarding good play with both Credits and in-match Oracle Charge (`0..150`) to unleash 1-shot skills (plus fixing swept-ball pocket-jaw accuracy in `TrajectoryPredictor.gd`).

### Implemented Scope
- **7 Chargeable Active Skills (`game/src/data/skills/SkillCatalog.gd`):** **Oracle Sight**, **Vibrio Overdrive**, **Power Surge**, **Gravity Well**, **Scratch Shield**, **Midas Shot** (1-shot skills), and **Second Wind** (instant utility skill adding `+1/+1/+2` Lives in Solo Clear or `+1/+1/+2` Shots in Arcade puzzle stages), each with Ranks 1–3 and custom procedural vector icons.
- **Solo Clear 3-Life Limit (`game/src/core/rules/SoloClearRules.gd`):** Players start Solo racks with `3` lives; every shot (including the Break) that fails to pocket a ball or scratches costs `1` life (protected by *Scratch Shield* on scratches, expandable via *Second Wind*). Running out of lives ends the rack with `0 CR` (strict clear-to-earn).
- **Credits & Oracle Charge Engine (`game/src/core/ProgressionManager.gd`):** Deterministic shot evaluation cleanly decoupling long-term Credits (`+1` ball, `+5` true bank excluding pocket jaws & rail-runners, `+4` non-break multi-pot, `+1`/streak shot, `+12/+8/+4` Solo, `+20` AI win, `+30/+45/+60` Arcade First-Clear → `~30–60 CR` per strong game, `3–5` good games per first skill) from in-match Oracle Charge (`+10` ball, `+15` true bank, `+15` multi-pot, `+5×(streak-1)` cap `+25`, `0` Charge on 1-shot skill-assisted shots; `150` max cap; resets to `0` per rack/stage).
- **Persistent Progression (`game/src/core/GameStateStore.gd`):** Decoupled `user://progression.json` (`credits`, `unlocked_slots` 1–3, `skill_ranks`, `equipped_skills`, `cleared_stage_ids`), plus mid-rack `progression_session` & Solo `lives_remaining` in `save_game.json` and Start-Screen **Reset Progression** confirmation wiping both files.
- **Split Right-Lane HUD (`game/src/ui/SkillBar.gd`, `HUD.gd`, `PowerPlunger.gd`):** `SkillBar` occupies the top half of the right lane (bottom-up Charge fill, brighter pending-spend highlight band, 3 circular slots with left-to-right circular fills & procedural symbols, `N/A` dimming for *Second Wind* in 8/9-Ball); `PowerPlunger` remains fixed in the bottom half; Solo header displays color-coded `LIVES: N`.
- **Skill Shop & Loadout (`game/src/ui/SkillShopPanel.gd`, `StartScreen.gd`, `SettingsPanel.gd`):** Accessible from StartScreen's 3-row `BottomThird`, post-match `ResultBanner` (with itemized Credit receipt), and in-game `SettingsPanel` (mid-rack loadout lock), with escalating Rank 1 unlock costs (`150 + 50×n`), inline 2-tap purchase confirmation, and Toy Sandbox `"Fill Oracle Charge (150)"` test button.
- **Object-Ball Pocket-Jaw Prediction Fix (`game/src/core/physics/TrajectoryPredictor.gd`):** Swept-ball (`BALL_RADIUS`) ray-vs-capsule clipping against all 12 pocket-facing walls and jaw knuckles so the object-ball line never falsely extends into a pocket when the ball's width will bounce off a pocket corner.

### Planning Decisions Resolved
- [x] **Economy & Pricing Curve:** Escalating R1 unlocks (`150/200/250/300/350/400/450 CR`), R2 `500 CR`, R3 `1,250 CR`, Slot 2 `400 CR`, Slot 3 `1,200 CR` (`15,950 CR` full mastery); Standard Arcade shot set + mode bonuses; 1:1 Charge (`45–70` R1 → `25–45` R3 out of `150` max).
- [x] **Default Starting State:** Fixed comfortable table baselines (`UpgradeTree.tres` defaults), `0 CR`, `1` unlocked empty slot, `0` skills unlocked.
- [x] **Sandbox vs. Progression Separation:** Always-available free test mode with persistent per-rack `sandbox_tainted` Credit lockout (survives `Reset Standard` and Continue) plus a `"Fill Oracle Charge (150)"` test button.
- [x] **Start Screen & HUD Layout:** 3 stacked rows in `StartScreen` `BottomThird` (`[CONTINUE]`, `[SKILLS — ✦ CR]`, `[START | Settings]`); top-right HUD `✦ CR` / amber `SANDBOX`; 50/50 right-lane split (`SkillBar` top, `PowerPlunger` bottom).
- [x] **Reset Option:** Start-screen `SettingsPanel` includes `"RESET PROGRESSION"` with confirmation dialog wiping `progression.json` and `save_game.json`.

### Verification Gates
- [x] 7/7 headless unit test suites passing (including `test_progression_and_skills.gd` and swept-ball corner/side pocket-jaw parity tests in `test_trajectory_predictor.gd`).
- [x] Visual screenshot verification at 16:9 (`1080×1920`) and 20:9 (`1080×2400`) portrait aspect ratios.
- [x] Full `tools/run_gates.ps1` pass.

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
