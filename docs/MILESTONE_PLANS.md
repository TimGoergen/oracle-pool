# Oracle Pool — Upcoming Milestone Plans (Milestones 6–12)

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

**Status:** `[x] Completed & Merged to main`

### Objective
Deliver a persistent Credits (`CR`) progression loop paired with an **Equip-3 Chargeable Active Skills** tactical system — keeping baseline table mechanics crisp and fair while rewarding good play with both Credits and in-match Oracle Charge (`0..150`) to unleash 1-shot skills (plus fixing swept-ball pocket-jaw accuracy in `TrajectoryPredictor.gd`).

### Implemented Scope
- **7 Chargeable Active Skills (`game/src/data/skills/SkillCatalog.gd`):** **Oracle Sight**, **Vibrio Overdrive**, **Power Surge**, **Gravity Well**, **Scratch Shield**, **Midas Shot** (1-shot skills), and **Second Wind** (instant utility skill adding `+1/+1/+2` Lives in Solo mode), each with Ranks 1–3 and custom procedural vector icons.
- **Expanded Solo Clear Mode (`game/src/data/SoloLayoutCatalog.gd`, `game/src/data/BallStyleCatalog.gd`, `game/src/core/rules/SoloClearRules.gd`):** Removed Arcade mode in favor of an expanded 3-mode roster (**Solo**, **8-Ball**, **9-Ball**). Every new Solo round auto-picks a fresh non-repeating layout from **12 handcrafted layouts** — **5 standard pool racks** (*8-Ball Rack*, *9-Ball Diamond*, *10-Ball Rack*, *7-Ball Hexagon*, *6-Ball Sprint*) and **7 symmetrical open-table setups** (*Cosmic Ring*, *Crosshair*, *X-Formation*, *Twin Diamonds*, *Hourglass*, *Rail Corridor*, *Pocket Guards*) — paired with varied ball color & style themes (either classic standard pool balls or `1–5` curated high-contrast colors with `>= 2` balls per color across **Glossy Solid**, **Classic Stripe**, **Equatorial Rings**, **Marbled Swirl**, **Two-Tone Split**, and **Constellation Dots**, placed symmetrically on symmetrical setups). Players start each Solo layout with scaled lives (`3` for `<=10` balls, `4` for `11–15` balls, `5` for `16+` balls); every shot (including the Break) that fails to pocket a ball or scratches costs `1` life (expandable via *Second Wind*). Failing ends the rack with `0 CR` and offers `RETRY RACK` (replays the exact layout & ball theme) or `START SCREEN`; clearing scales Rack Clear & Efficiency bonuses proportionally to ball count and offers `NEW RACK` (fresh random layout & style).
- **Credits & Oracle Charge Engine (`game/src/core/ProgressionManager.gd`):** Deterministic shot evaluation cleanly decoupling long-term Credits (`+1` ball, `+5` true bank excluding pocket jaws & rail-runners, `+4` non-break multi-pot, `+1`/streak shot, scaled Solo Clear/Efficiency bonuses up to `+12/+8/+4` on 15-ball racks, `+20` AI win → `~25–60 CR` per strong game, `3–5` good games per first skill) from in-match Oracle Charge (`+10` ball, `+15` true bank, `+15` multi-pot, `+5×(streak-1)` cap `+25`, `0` Charge on 1-shot skill-assisted shots; `150` max cap; resets to `0` per rack).
- **Persistent Progression (`game/src/core/GameStateStore.gd`):** Decoupled `user://progression.json` (`credits`, `unlocked_slots` 1–3, `skill_ranks`, `equipped_skills`), plus mid-rack `progression_session`, Solo `solo_layout_id` & `lives_remaining` in `save_game.json`, and Start-Screen **Reset Progression** confirmation wiping both files.
- **Split Right-Lane HUD (`game/src/ui/SkillBar.gd`, `HUD.gd`, `PowerPlunger.gd`):** Aligned strictly to the table's outer top/bottom edges with a `40px` gap (`35%` `SkillBar` top / `65%` `PowerPlunger` bottom); `PowerPlunger` triggers crisp haptic ticks strictly at `0% / 25% / 50% / 75% / 100%`; `SkillBar` displays bottom-up Charge fill, brighter pending-spend highlight band, 3 circular slots with procedural symbols, and `N/A` dimming for *Second Wind* in 8/9-Ball; Solo header displays the active layout name and color-coded `LIVES: N`.
- **Skill Shop & Loadout (`game/src/ui/SkillShopPanel.gd`, `StartScreen.gd`, `SettingsPanel.gd`):** Accessible from StartScreen's 3-row `BottomThird`, post-match `ResultBanner` (with itemized Credit receipt + `START SCREEN` button), and in-game `SettingsPanel` (mid-rack loadout lock), with escalating Rank 1 unlock costs (`150 + 50×n`), inline 2-tap purchase confirmation, and Toy Sandbox `"Fill Oracle Charge (150)"` test button.
- **Object-Ball Pocket-Jaw Prediction Fix (`game/src/core/physics/TrajectoryPredictor.gd`):** Swept-ball (`BALL_RADIUS`) ray-vs-capsule clipping against all 12 pocket-facing walls and jaw knuckles so the object-ball line never falsely extends into a pocket when the ball's width will bounce off a pocket corner.

### Planning Decisions Resolved
- [x] **Economy & Pricing Curve:** Escalating R1 unlocks (`150/200/250/300/350/400/450 CR`), R2 `500 CR`, R3 `1,250 CR`, Slot 2 `400 CR`, Slot 3 `1,200 CR` (`15,950 CR` full mastery); calibrated shot CR + scaled Solo / AI win bonuses; snappy in-match Oracle Charge (`45–70` R1 → `25–45` R3 out of `150` max).
- [x] **Default Starting State:** Fixed comfortable table baselines (`UpgradeTree.tres` defaults), `0 CR`, `1` unlocked empty slot, `0` skills unlocked.
- [x] **Sandbox vs. Progression Separation:** Always-available free test mode with persistent per-rack `sandbox_tainted` Credit lockout (survives `Reset Standard` and Continue) plus a `"Fill Oracle Charge (150)"` test button.
- [x] **Start Screen & HUD Layout:** 3 stacked rows in `StartScreen` `BottomThird` (`[CONTINUE]`, `[SKILLS — ✦ CR]`, `[START | Settings]`); 3-mode dialog (`SOLO | 8-BALL | 9-BALL`); top-right HUD `✦ CR` / amber `SANDBOX`; table-aligned 35/65 right-lane split (`SkillBar` top, `PowerPlunger` bottom).
- [x] **Reset Option:** Start-screen `SettingsPanel` includes `"RESET PROGRESSION"` with confirmation dialog wiping `progression.json` and `save_game.json`.

### Verification Gates
- [x] 7/7 headless unit test suites passing (including `test_progression_and_skills.gd` and swept-ball corner/side pocket-jaw parity tests in `test_trajectory_predictor.gd`).
- [x] Visual screenshot verification at 16:9 (`1080×1920`) and 20:9 (`1080×2400`) portrait aspect ratios.
- [x] Full `tools/run_gates.ps1` pass.

---

## Milestone 7: Grounded Table Physics, Spin Settling & Real Impact Dynamics

**Status:** `[x] Completed & Merged to main`  
**Full-Scale Blueprint:** [`docs/MILESTONE_7_PHYSICS_REALISM.md`](MILESTONE_7_PHYSICS_REALISM.md)

### Objective
Eliminate the "floaty" table travel and lingering spin feel by upgrading Oracle Pool’s 480Hz solver and `TrajectoryPredictor` in lockstep — combining grounded cloth/cushion tuning (Phase 1) with 3D cushion-nose roll interaction, realistic ball-to-ball friction/throw (CIT & SIT), and cue-strike energy coupling (Phase 2).

### Approved Scope Summary
- **Grounded Cloth & Spin Settling:** Raise `MU_ROLLING` (`0.015 → 0.028`) with a smooth low-speed cloth-nap settling ramp (`< 0.18 m/s`), raise `MU_SPINNER` (`0.044 → 0.12`) with stationary spin-down boost (`1.75×`), tighten sleep thresholds (`0.006 m/s`, `0.15 rad/s`), and recalibrate shot power tiers (`8.5 m/s` Tier 3 default, `4.6 m/s` preview).
- **Speed-Dependent Cushions & 3D Nose Roll:** Viscoelastic rail restitution (`0.80` soft → `0.68` hard) plus simplified Mathavan cushion-nose height (`0.27 R` above equator) so rail hits properly reverse/damp stale roll instead of skating sideways; close the pocket-facing/obstacle rail friction parity gap in `TrajectoryPredictor.gd`.
- **Realistic Ball-to-Ball Throw & Spin Transfer:** Clamped Coulomb tangential friction (`MU_BB = 0.05`) at ball-ball contact for authentic CIT/SIT throw, object-ball spin transfer, and cue-ball spin damping — mirrored bit-for-bit in `TrajectoryPredictor.gd`.
- **Cue-Strike Energy Coupling:** Mild rotational-inertia velocity coupling on off-center tip hits without adding squirt or miscues.

### Planning Decisions Resolved
- [x] **Ball Scale:** Keep `BALL_RADIUS = 0.061 m` for mobile readability; compensate in friction/spin constants.
- [x] **Throw Realism:** Enable realistic subtle CIT/SIT throw (`MU_BB = 0.05`), reflected accurately in the Oracle Sight line.
- [x] **Cue Accessibility:** Keep aiming free of squirt and random miscues.

### Planned Verification Gates
- Unit tests for stationary spin-down time, 3D rail roll reversal, ball-to-ball throw/spin transfer, `<= 0.1 mm` predictor parity, `< 1.5 ms` local / `< 3.0 ms` CI perf budget, and 100-run determinism.
- Full `tools/run_gates.ps1` pass.

---

## Milestone 8: Visual Grounding (Contact Shadows & Procedural Felt)

**Status:** `[x] Completed & Merged to main`  
**Full-Scale Blueprint:** [`docs/MILESTONE_8_VISUAL_GROUNDING.md`](MILESTONE_8_VISUAL_GROUNDING.md)

### Objective
Anchor the 2.5D balls visually onto the felt with smooth grounded contact shadows and subtle worsted felt grain — preserving true 1:1 physical rolling with zero impact on deterministic physics or `TrajectoryPredictor` performance.

### Approved Scope Summary
- **True 1:1 Physical Roll Preserved:** Kept strict physical orientation integration (`w_len * dt`) after mobile playtesting confirmed `1.75×` visual scaling introduced perceptible slip compared to Milestone 7.
- **Smooth Grounded Contact Shadows:** Upgraded `Ball.gd._draw()` to two cached `64×64` smooth radial-falloff shadow textures (soft overhead cast shadow + visible tight contact AO crease) scaled proportionally to `ball_radius_px`.
- **Subtle Procedural Felt Grain & Lamp Vignette:** Cached a deterministic tileable worsted-wool felt texture and gentle overhead lamp vignette inside `Table.gd._draw()` to give the eye a crisp stationary surface reference frame.

### Planning Decisions Resolved
- [x] **Visual Roll Speed:** Preserved true 1:1 physical roll (`1.0×`) after on-device comparison with Milestone 7.
- [x] **Physics Isolation:** Zero changes to `BallState.velocity` / `angular_velocity` or lookahead math.

### Planned Verification Gates
- Physics invariance & determinism check (`test_physics_determinism.gd`, `test_trajectory_predictor.gd`).
- Visual screenshot verification at 16:9 (`1080×1920`) and 20:9 (`1080×2400`) + 60fps motion check.
- Full `tools/run_gates.ps1` pass.

---

## Milestone 9: Competitive Rules Polish & Daily Challenge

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

## Milestone 10: Career Stats, Achievements & Navigation Polish

**Status:** `[x] Implemented on feature/milestone-10-stats-and-achievements`  
**Full-Scale Blueprint:** [`docs/MILESTONE_10_STATS_AND_ACHIEVEMENTS.md`](MILESTONE_10_STATS_AND_ACHIEVEMENTS.md)

### Objective
Deliver persistent Career Stats, a 14-Achievement Trophy System (`1,050 CR` bonus credit pool) with queued non-blocking toast notifications, and an auto-saving **Save & Start Screen** navigation option in Settings (Shot Replay & Rewind intentionally omitted to keep the HUD uncluttered).

### Implemented Scope
- **Persistent Career Stats & 14 Achievements (`AchievementCatalog.gd`, `StatsManager.gd`, `GameStateStore.gd`):** Tracks Match Record (*Solo Cleared/Played*, *Clean Sweeps*, *Best 15-Ball Solo Shots*, *8-Ball/9-Ball AI Wins*, *Break & Runs*) and Shot Mastery (*Shots*, *Balls Pocketed*, *Best Streak*, *True Bank Shots*, *Combo Shots*, *Carom Shots*, *Multi-Pots*, *Skills Used*, *Fouls*) in `user://stats.json`, strictly excluding Sandbox and 2P Local matches. Unlocking achievements auto-credits `+25` to `+150 CR` (`1,050 CR` total) into `user://progression.json`.
- **Shot Classification & VFX (`Table.gd`):** Deterministic Combo, Carom, Clean Sweep (`match_lives_lost == 0`), and Break & Run tracking persisted across Save/Continue, with `COMBO SHOT!` and `CAROM SHOT!` callouts.
- **Trophies UI & Navigation (`StatsPanel.gd`, `AchievementToast.gd`, `StartScreen.gd`, `SettingsPanel.gd`, `HUD.gd`):** Shared touch-scrollable `ACHIEVEMENTS` / `CAREER STATS` modal accessible from Start Screen (`SHOP | TROPHIES` in Row 2) and Settings (`SHOP | TROPHIES`), queued `MOUSE_FILTER_IGNORE` top-of-playfield toast banner, and auto-saving `SAVE & START SCREEN` button above `FORFEIT GAME`.

### Planning Decisions Resolved
- [x] **Scope:** Career Stats, 14 Achievements (`1,050 CR` pool), and auto-saving Return to Start Screen; Shot Replay & Rewind omitted.
- [x] **Shot Classification Rules:** Deterministic Bank, Combo (obj-to-obj), Carom (cue secondary contact), Clean Sweep (`lives_lost == 0`), and Break & Run.
- [x] **Integrity & Economy:** Sandbox-tainted racks and 2P Local matches never mutate stats or unlock achievements; Start Screen Reset wipes `stats.json` alongside `progression.json` and `save_game.json`.
- [x] **UI Placement:** Dedicated `StatsPanel` modal on `StartScreen` and `SettingsPanel` + queued `AchievementToast` below HUD header.

### Verification Gates
- [x] `9/9` headless unit test suites + boot passing (including `test_stats_and_achievements.gd`).
- [x] Visual screenshot verification at 16:9 (`1080×1920`) and 20:9 (`1080×2400`) portrait aspect ratios.
- [x] Full `tools/run_gates.ps1` pass.

---

## Milestone 11: Visual Theme, Juice & Table Customization

**Status:** `[x] Completed & Merged to main`  
**Full-Scale Blueprint:** [`docs/MILESTONE_11_VISUAL_THEME_AND_JUICE.md`](MILESTONE_11_VISUAL_THEME_AND_JUICE.md)

### Objective
Unify the in-game visual presentation with the neon cosmic identity of `Neon Oracle Pool in Deep Space.png`, add selectable table/cue cosmetics, and elevate moment-to-moment tactile "juice" without compromising aiming clarity or 60fps mobile performance.

### Implemented Scope
- **Selectable Table Themes & Cues (`ThemeCatalog.gd`, `Table.gd`, `CueStick.gd`, `TrajectoryRibbon.gd`, `SkillShopPanel.gd`):** 5 high-contrast OLED table themes (*Classic Tournament* & *Neon Deep Space* free starters; *Pro Tournament Blue* `250 CR`, *Midnight Club Gold* `450 CR`, *Astral Prism* `650 CR`) and 5 cue styles (*Classic Maple* & *Neon Oracle* free starters; *Carbon Pro* `200 CR`, *Royal Gold* `350 CR`, *Astral Prism* `550 CR`), accessible via a new **`STYLE`** tab in `SkillShopPanel` with live procedural previews, inline 2-tap `CR` purchase confirmation, and live mid-rack equipping.
- **HUD Ball Tray:** Intentionally skipped per user decision to keep the header minimal and preserve full table playfield height.
- **Balanced Tactile Juice (`TableVFX.gd`):** Lightweight pooled `_draw()` overlay adding cue-chalk puffs, restrained hard-impact sparks (`>= 3.8 m/s` only), pocket glow pulses, and clamped outlined floating shot callouts (`BANK SHOT!`, `MULTI-POT ×N!`, `STREAK ×N!`).
- **Audio Layering Polish (`SoundFX.gd`, `SettingsPanel.gd`, `GameStateStore.gd`):** Distinct rubber cushion thud variants, crisper pocket-jaw knock, obstacle hit, 2-variant pocket rattle drop, punchier hard break strike (`>= 6.5 m/s`), and an optional seamless **Ambient Space Lounge** loop toggle in Settings (off by default, persisted in `settings.json`).

### Planning Decisions Resolved
- [x] **Theme Palette & Contrast Standards:** All 5 felt palettes validated for ball-to-felt luminance contrast (including black 8-ball) and crisp white/gold trajectory readability.
- [x] **Cosmetic Unlock Model:** Hybrid — 2 starter themes & 2 starter cues free; remaining cosmetics purchasable with Milestone 6 Credits (`CR`) in the Shop's `STYLE` tab.
- [x] **HUD Ball Tray:** Skipped to preserve minimal header and maximum table height.
- [x] **Audio & Juice Tuning:** Balanced tactile juice (sparks restricted to `>= 3.8 m/s` hard hits) + richer table SFX and default-off ambient space/lounge toggle.

### Planned Verification Gates
- Visual screenshot verification of every table theme, cue style, and HUD ball tray at 16:9 and 20:9 portrait resolutions.
- Unit tests for theme/cosmetic persistence, HUD safe-area compliance with the ball tray, and callout trigger logic.
- Full `tools/run_gates.ps1` pass.

---

## Milestone 12: Modular Style Shop, Animated Tables, Elemental FX & Per-Item Color Unlocks

**Status:** `[x] Implemented on feature/milestone-12-animated-cosmetics`  
**Full-Scale Blueprint:** [`docs/MILESTONE_12_ANIMATED_COSMETICS.md`](MILESTONE_12_ANIMATED_COSMETICS.md)

### Objective
Expand the `STYLE` Shop into a modular 4-tab customization suite (`TABLES | CUES | FX | BALLS`) with semi-animated tables (moving lights, cloth patterns, and ball-travel lines), decoupled elemental ball-contact VFX that transfer from cue ball to object balls on collision, CR-gated Solo ball skins preserving all 6 original procedural styles + 2 new styles, and per-item subsequent color unlocks across every category.

### Implemented Scope
- **4 Semi-Animated Table Themes & 45 OLED-Validated Palettes (`ThemeCatalog.gd`, `Table.gd`, `TableVFX.gd`):** Added *Neon Pulse Grid* (`800 CR`), *Synth Velocity* (`950 CR`, ball trails), *Aurora Cosmos* (`1,100 CR`, drifting stars + aurora cloth + trails), and *Imperial Chrono* (`1,250 CR`, rotating compass filigree + rail glints), with 5 color variants per table (1 starter free + 4 unlockable `100–150 CR`).
- **2 New Cue Sticks & 6 Color Trims per Cue (`ThemeCatalog.gd`, `CueStick.gd`):** Added *Stormbreaker Alloy* (`600 CR`) and *Obsidian Viper* (`750 CR`), plus 6 selectable color trims per cue.
- **Decoupled Elemental Ball Contact FX (`ThemeCatalog.gd`, `TableVFX.gd`, `Table.gd`):** *Electric Arcs*, *Kinetic Sparks*, *Billowing Smoke*, *Blazing Flames*, and *Arcane Vapor* igniting the cue ball on strike and transferring onto every contacted object ball during the shot — each with 6 unlockable colors (*Teal*, *Blue*, *Green*, *Red*, *Amber*, *Violet*).
- **CR-Gated Solo Ball Skins (`BallStyleCatalog.gd`, `Ball.gd`, `ProgressionManager.gd`):** Moved all 6 original procedural styles plus 2 new styles (*Neon Plasma Bands*, *Solar Starburst*) into `STYLE -> BALLS` for Solo mode only (8-Ball & 9-Ball stay classic), paired with free *Classic Regulation*, free *Random Unlocked Mix*, and 5 color palettes per skin.
- **Modular Style Shop UI (`SkillShopPanel.gd`):** Added `[ TABLES | CUES | FX | BALLS ]` sub-tabs, live-animated previews, touch scrolling, and per-item circular color swatch unlock rows with preview-on-first-tap inline 2-tap confirm.
