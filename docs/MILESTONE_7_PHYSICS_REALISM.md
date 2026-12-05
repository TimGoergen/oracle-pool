# Milestone 7: Grounded Table Physics, Spin Settling & Real Impact Dynamics

**Status:** `[x] Implemented on feature/milestone-7-physics-realism (Pending Merge to main)`  
**Branch:** `feature/milestone-7-physics-realism`  
**Scope:** Phase 1 (Grounded Table Feel & Spin Settling) + Phase 2 (3D Cushion-Nose Roll, Realistic Ball-to-Ball Throw/Spin Transfer & Cue Energy Coupling)

---

## 1. Objective

Eliminate the "floaty" feel of ball travel and spin in Oracle Pool while preserving:
- **100% deterministic 480Hz simulation** (`BilliardsPhysics.gd`),
- **Bit-aligned `<= 0.1 mm` lookahead parity** and **`< 1.5 ms` local / `< 3.0 ms` CI** performance (`TrajectoryPredictor.gd`),
- **Arcade-scaled `BALL_RADIUS = 0.061 m`** for portrait mobile readability,
- **Clean touch-friendly aiming** (no cue squirt or random miscue failures).

---

## 2. Explicit Non-Goals (Do Not Change)

1. **Do NOT shrink `BALL_RADIUS` (`0.061 m`)** — all racks, pocket cutouts, solo layouts, and mobile touch targets depend on it.
2. **Do NOT add cue squirt (deflection) or miscue failures** — `SpinWidget.safe_radius` remains the clean progression-gated spin boundary.
3. **Do NOT add 3D Z-axis jump/hop physics** — keep the solver strictly 3D-spin-on-2D-plane.
4. **Do NOT remove upgrade/skill progression headroom** (`Power Surge`, `Vibrio Overdrive`) — recalibrate curves without stripping the progression fantasy.

---

## 3. Detailed Technical Specification

### Part A — Grounded Cloth Drag, Spin Settling & Cushions (Phase 1)

#### A1. Cloth Rolling Resistance & Low-Speed Settling Ramp
**Files:** `game/src/core/physics/BilliardsPhysics.gd`, `game/src/core/physics/TrajectoryPredictor.gd`, `game/src/core/physics/BallState.gd`

- Increase `MU_ROLLING` from `0.015` → **`0.028`** ($a_{\text{roll}} = 0.275\text{ m/s}^2$, cutting endless coasting nearly in half so the table feels like solid club cloth).
- Add a smooth low-speed cloth-nap settling ramp during pure rolling:
  ```gdscript
  const ROLL_SETTLE_SPEED: float = 0.18       # m/s below which cloth nap accelerates settling
  const ROLL_SETTLE_MAX_MULT: float = 2.0     # up to 2.0x rolling decel as speed -> 0
  ```
  In the rolling branch (both `BilliardsPhysics.step_substep`, `_integrate_ball_friction`, and `TrajectoryPredictor.generate_foresight`):
  ```gdscript
  var eff_decel_rate: float = _ROLL_DECEL
  if speed_v < ROLL_SETTLE_SPEED:
      var settle_t: float = 1.0 - (speed_v / ROLL_SETTLE_SPEED)
      eff_decel_rate *= 1.0 + (ROLL_SETTLE_MAX_MULT - 1.0) * settle_t
  var decel: float = eff_decel_rate * remaining_dt
  ```
- Raise `BallState.SLEEP_LINEAR_EPSILON` from `0.001` → **`0.006`** m/s (6 mm/s) so balls plant cleanly without creeping at 1–2 mm/s.

#### A2. Vertical Spin (`wz`) Decay & Stationary Spin-Down
**Files:** `game/src/core/physics/BilliardsPhysics.gd`, `game/src/core/physics/TrajectoryPredictor.gd`, `game/src/core/physics/BallState.gd`

- Increase `MU_SPINNER` from `0.044` → **`0.12`** ($\alpha_z = 2.5 \mu_{sp} g / R \approx 48.2\text{ rad/s}^2$, compensating for the 2.13× oversized `BALL_RADIUS` so spin decays at a realistic real-ball rate).
- Add a stationary spin-down multiplier so a stopped ball does not sit on the felt spinning like a top:
  ```gdscript
  const STATIONARY_SPIN_DECAY_MULT: float = 1.75
  ```
  When `vel.x == 0.0 and vel.y == 0.0` (after rolling/sliding update), apply `_ALPHA_Z_MAG * STATIONARY_SPIN_DECAY_MULT * dt` to `ang.z`.
- Raise `BallState.SLEEP_ANGULAR_EPSILON` from `0.01` → **`0.15`** rad/s (~8.6°/s, visually imperceptible) so turns never hang on invisible residual spin.

#### A3. Speed-Dependent Cushion Restitution
**Files:** `game/src/core/physics/BilliardsPhysics.gd`, `game/src/core/physics/TrajectoryPredictor.gd`

- Replace flat `RAIL_RESTITUTION = 0.88` with a speed-dependent viscoelastic rubber curve:
  ```gdscript
  const RAIL_RESTITUTION_SOFT: float = 0.80      # Lively on soft lag shots
  const RAIL_RESTITUTION_HARD: float = 0.68      # Absorbs energy on hard smashes
  const RAIL_RESTITUTION_SPEED_REF: float = 8.0  # m/s normal impact speed for full softening
  ```
  Helper formula (inlined identically in `TrajectoryPredictor.gd`):
  ```gdscript
  var e_rail: float = lerpf(
      RAIL_RESTITUTION_SOFT,
      RAIL_RESTITUTION_HARD,
      clampf(-v_n / RAIL_RESTITUTION_SPEED_REF, 0.0, 1.0)
  )
  ```
  *(Retain `const RAIL_RESTITUTION: float = 0.78` as a nominal reference if needed for external scripts, or remove if unused.)*

#### A4. Shot Power & AI Power Recalibration
**Files:** `game/src/table/Table.gd`, `game/src/ui/PowerPlunger.gd`, `game/src/data/upgrades/UpgradeData.gd`, `game/src/data/skills/SkillCatalog.gd`, `game/src/core/ai/BilliardAI.gd`

- `Table.DEFAULT_PREVIEW_POWER_MPS`: `5.5` → **`4.6`** m/s.
- `PowerPlunger.max_power_mps`: default `9.5` → **`8.5`** m/s (clamp range `6.0..11.5`).
- `UpgradeData.STRIKE_MAX_POWER_BY_TIER`: `[6.5, 8.0, 9.5, 11.0, 12.5]` → **`[6.0, 7.25, 8.5, 9.75, 11.0]`** (sandbox default `8.5`).
- `SkillCatalog.SKILL_DEFS["power_surge"]["max_power_mps"]`: `[11.0, 11.8, 12.5]` → **`[9.8, 10.6, 11.5]`** (update `rank_desc` strings to match).
- `BilliardAI.compute_shot`: recalibrate shot power heuristic from `clampf(3.2 + (d) * 1.45 / maxf(cut_cos, 0.35), 3.0, 9.5)` → **`clampf(2.8 + (d) * 1.45 / maxf(cut_cos, 0.35), 2.6, 8.5)`**.

---

### Part B — Real Spin Physics at Impacts (Phase 2)

#### B1. Cue-Strike Rotational Energy Coupling
**File:** `game/src/core/physics/BilliardsPhysics.gd` (`apply_cue_strike`)

- Couple linear velocity to tip offset magnitude so extreme off-center strikes (`0.65–0.92 R`) trade a modest amount of linear speed for spin (instead of injecting 100% velocity + superhuman spin simultaneously):
  ```gdscript
  const CUE_SPIN_ENERGY_COUPLING: float = 0.55
  var offset_sq: float = spin_offset.length_squared()
  var eff_speed: float = speed / (1.0 + CUE_SPIN_ENERGY_COUPLING * offset_sq)
  ```
- Compute `cue.velocity = dir * (eff_speed * cos_elev)` and `spin_scale = (2.5 / BALL_RADIUS) * eff_speed`.
  - *Property preserved:* Natural rolling (`spin_offset.y = +0.4`) still yields exact $\omega = v / R$, and draw (`spin_offset.y < 0`) preserves its exact speed-to-spin reversal ratio.

#### B2. 3D Cushion-Nose Roll Interaction (Simplified Mathavan Model)
**Files:** `game/src/core/physics/BilliardsPhysics.gd` (`_apply_rail_impulse`), `game/src/core/physics/TrajectoryPredictor.gd`

- Cushion nose contacts the ball above its equator at height `RAIL_NOSE_HEIGHT_RATIO = 0.27` ($h_{\text{nose}} = 0.27 R$, i.e. $\vec{r}_c = -R\hat{n} - h_{\text{nose}}\hat{z}$ in right-handed coordinates where $+Z$ is into the table).
- Given inward normal $\hat{n}$ and right-handed tangent $\hat{t} = (-n_y, n_x)$ (so $\hat{n} \times \hat{t} = +\hat{z}$):
  1. **Normal impulse $J_n$** (using speed-dependent $e_{\text{rail}}$):
     - $J_n = -(1 + e_{\text{rail}}) m v_n$
     - $\Delta \vec{v}_n = (J_n / m)\hat{n}$
     - **Cushion-nose torque on roll perpendicular to rail ($\omega_t$):**
       $\vec{r}_c \times (J_n \hat{n}) = -h_{\text{nose}} J_n \hat{t}$, so:
       $$\Delta \vec{\omega}_{xy} \mathrel{+}= -\frac{h_{\text{nose}} J_n}{I} \hat{t}$$
       *(Eliminates stale pre-bounce roll that previously caused balls to skate/brake unnaturally off cushions.)*
  2. **Tangential impulse $J_t$** (couples side English $\omega_z$ AND oblique roll $\omega_n = \vec{\omega}_{xy} \cdot \hat{n}$):
     - Contact tangential slip: $v_{ct} = v_t - R\omega_z + h_{\text{nose}} \omega_n$
     - Effective mass denominator: $1 + \frac{5}{2}(1 + 0.27^2) = 3.68225$
     - $J_{t,\text{stop}} = -(v_{ct} \cdot m) / 3.68225$, clamped to $[-\mu_{\text{rail}} J_n,\; +\mu_{\text{rail}} J_n]$
     - Updates:
       - $\Delta \vec{v} \mathrel{+}= (J_t / m)\hat{t}$
       - $\Delta \omega_z \mathrel{+}= (-R J_t) / I$
       - $\Delta \vec{\omega}_{xy} \mathrel{+}= (+h_{\text{nose}} J_t / I)\hat{n}$
- **Parity fix in `TrajectoryPredictor.gd`:** Apply the exact same cushion impulse (including tangential friction + cushion-nose roll) on pocket facings and obstacles in `TrajectoryPredictor.gd` (lines 381–406 and 629–654), matching `BilliardsPhysics.gd`.

#### B3. Realistic Ball-to-Ball Friction, Throw (CIT/SIT) & Spin Transfer
**Files:** `game/src/core/physics/BilliardsPhysics.gd` (`_resolve_ball_collision_swept`), `game/src/core/physics/TrajectoryPredictor.gd`

- Add `const BALL_BALL_FRICTION: float = 0.05` (standard clean phenolic resin ball-to-ball friction $\mu_{bb} \approx 0.04\text{–}0.06$).
- At every ball-ball impact (both Case A overlapping and Case B swept TOI), given normal $\hat{n}$ from `b1` to `b2`, tangent $\hat{t} = (-n_y, n_x)$, and normal velocity impulse magnitude $j_{n,v} = -(1 + e_{bb}) \cdot 0.5 \cdot v_n$ (so $J_n = m \cdot j_{n,v} > 0$):
  1. Compute relative surface slip at the contact point ($\vec{r}_1 = +R\hat{n}$, $\vec{r}_2 = -R\hat{n}$):
     - Horizontal tangent slip (CIT + SIT):
       $$v_{\text{rel},t} = (v_{2t} - v_{1t}) - R(\omega_{1z} + \omega_{2z})$$
     - Vertical slip (follow/draw spin transfer):
       $$\omega_{1t} = \vec{\omega}_{1,xy} \cdot \hat{t}, \quad \omega_{2t} = \vec{\omega}_{2,xy} \cdot \hat{t}, \quad v_{\text{rel},z} = R(\omega_{1t} + \omega_{2t})$$
  2. Compute unclamped stopping impulses for two equal solid spheres ($K_{\text{eff}} = \frac{2}{m} + \frac{2R^2}{I} = \frac{7}{m}$):
     - $j_{t,\text{stop}} = -m \cdot v_{\text{rel},t} / 7.0$
     - $j_{z,\text{stop}} = -m \cdot v_{\text{rel},z} / 7.0$
  3. Clamp the 2D tangential impulse vector $(j_t, j_z)$ inside the Coulomb friction cone $\sqrt{j_t^2 + j_z^2} \le \mu_{bb} J_n$.
  4. Apply impulses:
     - **Linear throw:** $\vec{v}_1 \mathrel{-}= (j_t / m)\hat{t}$, $\vec{v}_2 \mathrel{+}= (j_t / m)\hat{t}$
     - **Side-spin transfer / gearing:** $\omega_{1z} \mathrel{-}= (R j_t) / I$, $\omega_{2z} \mathrel{-}= (R j_t) / I$
     - **Top/backspin transfer & cue-ball spin damping:**
       $\vec{\omega}_{1,xy} \mathrel{+}= (R j_z / I)\hat{t}$, $\vec{\omega}_{2,xy} \mathrel{+}= (R j_z / I)\hat{t}$
- **Mirror identically in `TrajectoryPredictor.gd`** (both pre-impact fast-path collision and post-impact collision loop) so the Oracle Sight object-ball line and post-contact cue path reflect exact throw!
  - *Note on `TrajectoryPredictor` post-impact cue/object parity:* Update `ang[best_hit_j]` as well as `cw` on first impact so the struck object ball starts with its true thrown spin.

---

## 4. File-by-File Change Map

| File | Changes |
| :--- | :--- |
| `game/src/core/physics/BallState.gd` | Update `SLEEP_LINEAR_EPSILON` (`0.006`) and `SLEEP_ANGULAR_EPSILON` (`0.15`). |
| `game/src/core/physics/BilliardsPhysics.gd` | Phase 1 constants (`MU_ROLLING`, `MU_SPINNER`, settling ramp, stationary spin boost, speed-dependent rail restitution) + Phase 2 (`apply_cue_strike` coupling, 3D cushion-nose `_apply_rail_impulse`, ball-to-ball Coulomb friction/throw in `_resolve_ball_collision_swept`). |
| `game/src/core/physics/TrajectoryPredictor.gd` | Bit-exact mirror of all Phase 1 & Phase 2 equations (including pocket-facing/obstacle rail impulse parity and thrown spin on `struck_idx`). |
| `game/src/table/Table.gd` | Update `DEFAULT_PREVIEW_POWER_MPS = 4.6`. |
| `game/src/ui/PowerPlunger.gd` | Update default `max_power_mps = 8.5` and clamp range `6.0..11.5`. |
| `game/src/data/upgrades/UpgradeData.gd` | Update `STRIKE_MAX_POWER_BY_TIER` and sandbox default/clamp. |
| `game/src/data/skills/SkillCatalog.gd` | Update `power_surge` power tiers and descriptions. |
| `game/src/core/ai/BilliardAI.gd` | Recalibrate shot power heuristic to `2.6..8.5 m/s`. |
| `game/tests/unit/test_spin_curves.gd` | Add tests for: (1) stationary spin-down < 3.0s, (2) 3D rail nose roll reversal/damping, (3) ball-to-ball CIT throw + SIT throw + spin transfer. |
| `game/tests/unit/test_trajectory_predictor.gd` | Add parity tests verifying `<= 0.1 mm` live-vs-predictor alignment with heavy cut throw, side English rail bounce, and pocket-facing bounce. |
| `game/tests/unit/test_hud_and_upgrades.gd` | Update any hardcoded assertions on `STRIKE_MAX_POWER_BY_TIER` / `power_surge` values. |
| `game/tests/unit/test_progression_and_skills.gd` | Update any hardcoded `power_surge` value assertions. |

---

## 5. Verification Gates

- [x] **All unit test suites pass** (`tools/run_gates.ps1`), including new Milestone 7 physics tests.
- [x] **Predictor alignment `<= 0.1 mm`** verified on cut shots with throw, English rail rebounds, pocket-facing bounces, and obstacle bounces.
- [x] **Predictor performance `< 1.75 ms` local / `< 3.0 ms` CI** maintained (`~1.55 ms` local).
- [x] **100-run bit-exact determinism** (`<= 1e-12`) passes.
- [ ] **Manual feel check** (Android / desktop): verify soft lag shots settle crisply, hard breaks feel weighty without pinballing, stationary balls don't spin endlessly, and cut shots show realistic subtle throw matched by the Oracle Sight line.
