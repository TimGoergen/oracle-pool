# Milestone 8: Visual Grounding (Contact Shadows & Procedural Felt)

**Status:** `[x] Implemented on feature/milestone-8-visual-grounding (Pending Merge to main)`  
**Recommended Branch:** `feature/milestone-8-visual-grounding`  
**Scope:** Phase 3 — Smooth Grounded Contact Shadows & Subtle Procedural Worsted Felt Grain (preserving true 1:1 physical roll)

---

## 1. Objective

Make the balls visually *feel* firmly seated on the cloth with smooth radial grounded contact shadows and subtle worsted felt grain — while preserving true 1:1 physical ball rolling and zero impact on deterministic physics or `TrajectoryPredictor` performance.

---

## 2. Explicit Non-Goals (Do Not Change)

1. **Do NOT alter physics math or `BallState.velocity` / `BallState.angular_velocity`** — every change in this milestone is strictly visual/presentation-layer.
2. **Do NOT add heavy runtime fragment shaders or per-frame texture allocations** — keep 60fps mobile rendering effortless.
3. **Do NOT reduce ball-to-felt contrast or trajectory readability** — felt grain must remain subtle and low-contrast so white/gold Oracle Sight lines and dark balls (e.g., 8-ball) stay crisp on OLED mobile screens.

---

## 3. Detailed Technical Specification

### 3.1 Ball Roll Fidelity (True 1:1 Physical Roll Preserved)
**Files:** `game/src/core/physics/BilliardsPhysics.gd` (`_integrate_orientation`)

- **Playtest Outcome:** Scaling visual orientation by `1.75×` introduced subtle perceptible surface slip on mobile screens compared to Milestone 7. Reverted to strict **1:1 physical orientation integration** (`w_len * dt`) so every rolling ball stays visually locked to the felt texture underneath.

### 3.2 Smooth Grounded Contact Shadow
**File:** `game/src/table/Ball.gd` (`_draw`, `_get_shadow_cast_texture`, `_get_shadow_contact_texture`)

- **Current issue:** Hard-edged offset circles in `_draw()` either looked floaty or showed subtle concentric rings, and a `0.93 × R` contact circle sat mostly hidden behind the opaque sphere (`0.96–1.00 × R` in `ball_spin.gdshader`).
- **Upgrade:** Replace with two cached `64×64` smooth radial-falloff `ImageTexture` quads scaled proportionally to `ball_radius_px` (zero concentric rings, fewer GPU triangles than polygon circle fans, and automatically fading with `modulate` during `play_pocket_animation()`):
  1. **Soft overhead cast shadow:** offset `Vector2(0.16, 0.24) * ball_radius_px`, half-size `1.26 * ball_radius_px`, smooth bell falloff (`inner_r = 0.42`, `outer_r = 0.96`, `max_alpha = 0.36`, `gamma = 1.5`) aligned with the up-left overhead lamp in `ball_spin.gdshader`.
  2. **Tight grounded contact AO crease:** offset `Vector2(0.035, 0.055) * ball_radius_px`, half-size `1.13 * ball_radius_px`, crisp-to-soft falloff (`inner_r = 0.66`, `outer_r = 0.96`, `max_alpha = 0.56`, `gamma = 1.15`) visibly hugging the bottom-right contact seam while keeping the lamp-lit upper-left edge gleaming and sharp.

### 3.3 Subtle Procedural Worsted Felt Grain & Overhead Table Lamp Vignette
**File:** `game/src/table/Table.gd` (`_draw` + cached texture helper)

- **Current issue:** The playing bed (`cushion_rect`) is drawn as a completely flat uniform teal rectangle (`Color(0.07, 0.54, 0.42)`), giving the eye no stationary surface reference frame to judge ball speed or rolling contact.
- **Upgrade:**
  1. **Cached procedural felt texture** (`static var _felt_grain_texture: ImageTexture = null`):
     - Generate once on first draw: a deterministic `256×256` tileable `ImageTexture` using a lightweight seeded hash/value-noise + subtle vertical/horizontal worsted-wool weave micro-pattern (luminance delta `±2.5%–3.5%` around neutral mid-alpha overlay, e.g., dark/light micro-flecks at very low alpha `0.03–0.05`).
     - Draw tiled across `cushion_rect` right after `draw_rect(cushion_rect, felt_color, true)` via `draw_texture_rect(_felt_grain_texture, cushion_rect, true)`.
  2. **Subtle overhead table-lamp radial lighting** (optional 1-pass cached gradient texture or soft translucent ellipse):
     - A gentle, wide warm-bright center lift (`+4%` near table center) tapering to slightly richer emerald (`-6%`) near the rails, reinforcing the overhead lamp direction used in `ball_spin.gdshader` (`light_dir = normalize(vec3(-0.25, -0.35, -0.9))`).
  3. **Zero headless issues:** Deterministic seeded generation works identically in headless mode and mobile Vulkan/GLES renderers.

---

## 4. File-by-File Change Map

| File | Changes |
| :--- | :--- |
| `game/src/table/Ball.gd` | Replace hardcoded offset shadow circles in `_draw()` with cached smooth `64×64` radial cast shadow + visible grounded contact AO textures scaled proportionally to `ball_radius_px`. |
| `game/src/table/Table.gd` | Add cached deterministic tileable procedural felt grain texture + subtle overhead lamp lighting inside `cushion_rect` in `_draw()`. |
| `game/tests/unit/test_audio_and_polish.gd` | Verify: (1) true 1:1 physical roll integration & `<= 1e-12` physics invariance (`integrate_orientation = true` vs `false`), (2) deterministic subtle felt grain & lamp vignette textures, (3) cached smooth radial ball shadow textures, and (4) clean headless `Table` boot. |

---

## 5. Verification Gates

- [x] **All unit test suites pass** (`tools/run_gates.ps1`).
- [x] **Physics invariance check:** Confirmed `test_physics_determinism.gd`, `test_trajectory_predictor.gd`, and `test_audio_and_polish.gd` verify true 1:1 physical roll and identical linear/angular physics (`<= 1e-12`).
- [x] **Visual screenshot verification** at 16:9 (`1080×1920`) and 20:9 (`1080×2400`) + 1:1 closeups confirming:
  - Balls have a clearly visible, silky smooth grounded contact AO shadow + soft overhead cast shadow (zero concentric ring steps).
  - Felt grain is subtle and tactile without muddying the trajectory ribbon or 8-ball silhouette.
  - Cushions, pocket wells, head string, and spots layer cleanly over the felt texture.
