# Milestone 8: Visual Grounding & Familiar Ball Roll Cadence

**Status:** `[x] Implemented on feature/milestone-8-visual-grounding (Pending Merge to main)`  
**Recommended Branch:** `feature/milestone-8-visual-grounding`  
**Scope:** Phase 3 — Familiar-Cadence Visual Roll Speed, Grounded Contact Shadows & Subtle Procedural Felt Grain

---

## 1. Objective

Make the balls visually *feel* firmly seated on the cloth and roll with the familiar visual cadence of regulation pool balls — even at Oracle Pool's mobile-friendly 2.13× oversized `BALL_RADIUS` — with zero impact on deterministic physics or `TrajectoryPredictor` performance.

---

## 2. Explicit Non-Goals (Do Not Change)

1. **Do NOT alter physics math or `BallState.velocity` / `BallState.angular_velocity`** — every change in this milestone is strictly visual/presentation-layer.
2. **Do NOT add heavy runtime fragment shaders or per-frame texture allocations** — keep 60fps mobile rendering effortless.
3. **Do NOT reduce ball-to-felt contrast or trajectory readability** — felt grain must remain subtle and low-contrast so white/gold Oracle Sight lines and dark balls (e.g., 8-ball) stay crisp on OLED mobile screens.

---

## 3. Detailed Technical Specification

### 3.1 Familiar-Cadence Visual Roll Rate
**Files:** `game/src/core/physics/BilliardsPhysics.gd` (`_integrate_orientation`)

- **Why:** Because `BALL_RADIUS = 0.061 m` is **2.13×** regulation (`0.028575 m`), pure 1:1 visual rolling rotates at only `0.47×` the revolutions-per-meter of a real pool ball, making rolling balls look slow/floaty.
- **How:** Add a visual-only orientation integration scale constant:
  ```gdscript
  const VISUAL_ROLL_SCALE: float = 1.75 # Compensates for 2.13x arcade ball radius to maximize visual roll familiarity
  ```
  In `BilliardsPhysics._integrate_orientation(ball: BallState, dt: float)`:
  ```gdscript
  static func _integrate_orientation(ball: BallState, dt: float) -> void:
      var w: Vector3 = ball.angular_velocity
      var w_len: float = w.length()
      if w_len > 1e-6:
          var dq := Quaternion(w / w_len, w_len * VISUAL_ROLL_SCALE * dt)
          ball.orientation = (dq * ball.orientation).normalized()
  ```
- **Why this is clean and safe:**
  - `TrajectoryPredictor` skips orientation integration (`integrate_orientation = false`), so lookahead accuracy and performance are **100% untouched**.
  - Scaling the full 3D `angular_velocity` vector uniformly preserves the exact spin axis and relative ratio between forward roll, backspin draw reversal, and side English — so sliding-to-rolling transitions and 6-dot cue-ball spin cues remain physically honest while turning at a familiar real-pool cadence.
  - *Tuning guidance during visual check:* Target range is `1.65–1.85` (1.75 default); avoid `>= 2.13` if fast English exhibits 60Hz temporal aliasing/strobing on striped or 6-dot balls.

### 3.2 Grounded Contact Shadow
**File:** `game/src/table/Ball.gd` (`_draw`)

- **Current issue:** `Ball.gd._draw()` draws two soft offset circles at `(3.5, 5.5)` (`r * 1.05`, alpha `0.13`) and `(2.5, 4.0)` (`r * 0.94`, alpha `0.22`), which visually lifts the ball a few pixels off the table like a floating orb.
- **Upgrade:** Replace with a 3-layer grounded shadow anchored tightly under the ball's contact patch (scaled proportionally to `ball_radius_px` so it looks consistent across 16:9 and 20:9 displays):
  1. **Soft cast penumbra** (overhead lamp offset): offset `Vector2(0.11, 0.17) * ball_radius_px`, radius `ball_radius_px * 1.04`, `Color(0.0, 0.0, 0.0, 0.14)`.
  2. **Mid cast umbra**: offset `Vector2(0.07, 0.11) * ball_radius_px`, radius `ball_radius_px * 0.96`, `Color(0.0, 0.0, 0.0, 0.22)`.
  3. **Tight contact ambient-occlusion ring** (directly under the felt contact patch): offset `Vector2(0.02, 0.03) * ball_radius_px`, radius `ball_radius_px * 0.93`, `Color(0.0, 0.0, 0.0, 0.36)`.
- **Pocket animation polish:** Keep `Ball._draw()` shadow fading naturally with `modulate` during `play_pocket_animation()` (already automatic via CanvasItem modulation).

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
| `game/src/core/physics/BilliardsPhysics.gd` | Add `VISUAL_ROLL_SCALE = 1.75` and apply it inside `_integrate_orientation()` only. |
| `game/src/table/Ball.gd` | Replace hardcoded pixel-offset shadows in `_draw()` with radius-proportional 3-layer grounded contact + cast shadow. |
| `game/src/table/Table.gd` | Add cached deterministic tileable procedural felt grain texture + subtle overhead lamp lighting inside `cushion_rect` in `_draw()`. |
| `game/tests/unit/test_audio_and_polish.gd` (or new `test_visual_grounding.gd`) | Verify: (1) `VISUAL_ROLL_SCALE` scales quaternion rotation without affecting `velocity` or `angular_velocity` determinism, (2) procedural felt texture builds deterministically in headless mode with valid dimensions, (3) `Ball._draw()` / `Table._draw()` boot cleanly with zero errors. |

---

## 5. Verification Gates

- [x] **All unit test suites pass** (`tools/run_gates.ps1`).
- [x] **Physics invariance check:** Confirm `test_physics_determinism.gd` and `test_trajectory_predictor.gd` produce identical linear/angular positions (`<= 1e-12`) regardless of `VISUAL_ROLL_SCALE`.
- [x] **Visual screenshot verification** at 16:9 (`1080×1920`) and 20:9 (`1080×2400`) confirming:
  - Balls look firmly seated on the felt (no hovering gap).
  - Felt grain is subtle and tactile without muddying the trajectory ribbon or 8-ball silhouette.
  - Cushions, pocket wells, head string, and spots layer cleanly over the felt texture.
- [x] **Motion check (60fps):** Verified `VISUAL_ROLL_SCALE = 1.75` yields `~4.57` visual rev/m (`~55°/frame` at `2 m/s`, `~109°/frame` at `4 m/s`, remaining below 60Hz Nyquist up to `~6.5 m/s`) with exact spin-axis fidelity.
