# Milestone 11: Visual Theme, Juice & Table Customization

**Status:** `[x] Implemented on feature/milestone-11-theme-and-juice (Pending Merge to main)`  
**Recommended Branch:** `feature/milestone-11-theme-and-juice`  
**Scope:** Selectable Table Themes & Cue Styles (Hybrid CR Shop), Balanced Tactile Juice (`TableVFX`), Richer Table SFX Variations & Optional Ambient Space Lounge Toggle

---

## 1. Confirmed Design Decisions

- **Themes & Cues (Hybrid Unlock):** 2 free starter themes (*Classic Tournament* + *Neon Deep Space*) paired with 2 free starter cues (*Classic Maple* + *Neon Oracle*), plus 3 extra table themes (`250 / 450 / 650 CR`) and 3 extra cue styles (`200 / 350 / 550 CR`) purchasable in a new **`STYLE`** tab inside `SkillShopPanel`. Cosmetics equip **live mid-rack**.
- **HUD Ball Tray:** **Skipped** to keep the top header minimal and preserve full table playfield height.
- **Balanced Tactile Juice:** Subtle chalk puff on strikes, pocket glow pulse, crisp outlined floating callouts (`BANK SHOT!`, `MULTI-POT ×N!`, `STREAK ×N!`), and restrained impact sparks on **hard breaks/collisions only** (`>= 3.8 m/s`).
- **Audio Layering Polish:** Richer table SFX (alternating rubber cushion thuds, crisper pocket-jaw knock, bumper hit, 2-variant pocket rattle drop, punchier hard break strike) + optional subtle **Ambient Space Lounge** loop toggle in Settings (**OFF by default**).

---

## 2. Implemented Architecture

### 2.1 Theme & Cue Catalog (`game/src/data/ThemeCatalog.gd`)
- **5 OLED-Validated High-Contrast Table Themes:** `classic_emerald` (Free), `neon_deep_space` (Free Starter, with static starfield backdrop), `tournament_blue` (`250 CR`), `midnight_gold` (`450 CR`), `cyber_violet` (`650 CR`, with static starfield backdrop).
- **5 Cue Stick Styles:** `classic_maple` (Free), `neon_oracle` (Free Starter), `carbon_pro` (`200 CR`), `royal_gold` (`350 CR`), `astral_prism` (`550 CR`).
- Neutral warm-white/charcoal felt grain & lamp vignette in `Table.gd` layer cleanly over every felt palette without per-theme texture rebuilds.

### 2.2 Cosmetic Progression & Tabbed Shop (`ProgressionManager.gd`, `SkillShopPanel.gd`, `StartScreen.gd`)
- Backwards-compatible `user://progression.json` fields (`unlocked_themes`, `unlocked_cues`, `equipped_theme`, `equipped_cue`) automatically upgrading legacy saves with both free starters.
- Segmented `[ SKILLS & LOADOUT ]` / `[ STYLE (TABLES & CUES) ]` tabs in `SkillShopPanel` with live procedural theme swatches, horizontal cue previews, inline 2-tap `CR` purchase confirmation, and live mid-rack equip.

### 2.3 Pooled Tactile Juice (`game/src/table/TableVFX.gd`)
- Zero-shader, fixed-capacity pooled `Node2D` overlay (`z_index = 5`) drawing chalk puffs, hard-impact sparks (`>= 3.8 m/s`), pocket glow pulses, and clamped outlined floating shot callouts.

### 2.4 Audio Layering Polish (`SoundFX.gd`, `SettingsPanel.gd`, `GameStateStore.gd`)
- Added `cue_strike_hard`, `rail_thud_0/1`, `jaw_knock`, `obstacle_hit`, `pocket_drop_0/1`, and seamless 6-second loopable `ambient_pad` (`AudioStreamWAV.LOOP_FORWARD`), plus `Ambient Space Lounge` toggle in `SettingsPanel` persisted in `user://settings.json` (`ambient_enabled`, default `false`).

---

## 3. Verification Gates

- [x] **All unit test suites pass (`8/8` suites + boot)** via `tools/run_gates.ps1` (`TrajectoryPredictor` avg `1.590 ms < 1.75 ms`).
- [x] **Visual screenshot verification** (OpenGL3 at 16:9 `1080×1920` and 20:9 `1080×2400`) covering all 5 table themes, cue styles, `STYLE` Shop tab, `SettingsPanel` Ambient toggle, and active `TableVFX`.
- [ ] **CI & Firebase App Distribution build green** on `feature/milestone-11-theme-and-juice`.
