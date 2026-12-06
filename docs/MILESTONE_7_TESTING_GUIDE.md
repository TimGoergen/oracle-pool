# Oracle Pool — Milestone 7 Testing & Reference Guide

**Branch:** `feature/milestone-7-physics-realism`  
**Verified Mobile Build:** `0.0.0.0084` (commit `e8c5cc2`)  
**Technical Spec:** [MILESTONE_7_PHYSICS_REALISM.md](MILESTONE_7_PHYSICS_REALISM.md)

Use this guide to feel-test every physics upgrade introduced in **Milestone 7** (Grounded Cloth Drag, Spin Settling, Viscoelastic 3D Cushions, Ball-to-Ball Throw, and Power Recalibration) on your phone.

> **Quick Testing Tip:** Open **Settings → Toy Sandbox** and set **Foresight Line Length** to `4.5m` and **Bounce Depth Limit** to `Unlimited` while testing Sections 3, 4, and 6 so you can watch the full predicted cue + object-ball paths match live physics in real time.

---

## Part 1 — Hands-On Phone Testing Checklist

### 1. Grounded Cloth Drag & Crisp Settling
- [x] **Soft Lag Shot (~20–30% pull):** Roll the cue ball gently across open felt — confirm it decelerates smoothly like real club cloth and **plants decisively** at the end (no long 1–2 mm/s creeping crawl).
- [x] **Medium Positional Shot (~50% pull):** Shoot up-table — confirm the ball travels a natural 1 to 1.5 table lengths instead of coasting back and forth endlessly.
- [x] **Turn Pacing:** Confirm turns conclude briskly right as balls visually stop (no awkward wait after balls look stationary).

### 2. Spin Decay & Stationary Spin-Down
- [x] **Heavy Side English Stop Shot:** Set max Left or Right English (65% R baseline, or 92% R via Sandbox / *Vibrio Overdrive*) and hit an object ball dead center at medium power so the cue ball stops cleanly in place — watch the red spin dots wind down and stop cleanly within ~1.5–2 seconds instead of spinning in place like a top.
- [x] **Natural Roll Transition:** Hit a stun/sliding shot with zero English and watch the cue ball smoothly grip the cloth and roll naturally.

### 3. Viscoelastic Cushions & 3D Cushion-Nose Roll
- [x] **Soft vs. Hard Rail Rebound:**
  - Lag gently (`~25–30%` pull) into a rail — rebounds crisply and predictably (`e ≈ 0.78–0.80`).
  - Smash hard (`~95–100%` pull) straight into a rail — rail noticeably absorbs energy (`e ≈ 0.68`) instead of pinballing 4–5 lengths.
- [x] **3D Cushion-Nose Roll Feel:** Roll a ball directly into a cushion with natural roll or light topspin — confirm the rebound feels clean and grounded without unnatural post-bounce skating or stalling.
- [x] **Running vs. Check English off Rails:** Shoot obliquely into a side rail with **running English** (widens angle cleanly) vs. **check English** (shortens angle cleanly). With Sandbox bounces enabled, confirm the live cue ball tracks the white predicted line tightly after the bounce.

### 4. Ball-to-Ball Throw (CIT & SIT) & Aim Line Parity
- [x] **Spin-Induced Throw (SIT) Live Preview:** Line up a **dead-straight** shot onto an object ball (ghost circle centered), then open the English dialog and slide all the way Left or Right — watch the yellow object-ball line **subtly angle** in the throw direction, then fire and verify the object ball follows the thrown line cleanly.
- [x] **Cut-Induced Throw (CIT):** Aim a 30°–45° cut shot at medium speed with zero English — confirm the yellow aim line accounts for subtle cut throw and the live object ball tracks the line accurately into the pocket.
- [x] **Draw & Follow Feel:**
  - Top English (`+Y`): cue ball follows smoothly through impact without hyper-accelerating unnaturally.
  - Bottom English (`-Y`): cue ball grips and draws back cleanly on straight/slight-cut shots (try a medium-firm 55–75% pull).
  - Pure Stun (`0, 0`): dead-center hit at medium speed stops the cue ball crisply on impact.

### 5. Recalibrated Power Tiers, Cue Coupling & AI
- [x] **Break Feel (8-Ball / 9-Ball / 10-Ball):** Pull the plunger to `100%` (`8.5 m/s` default) on a clustered rack — confirm the break spreads balls with satisfying weight and settles in a realistic time (not a chaotic 10-second pinball storm).
- [x] **Off-Center Energy Coupling (No Squirt / No Miscue):** Shoot at full pull with extreme side/bottom English — confirm the cue ball travels **strictly straight along your white aim line** (zero squirt, zero miscues) with slightly more controlled linear speed in exchange for heavy spin.
- [x] **Recalibrated Skill & Sandbox UI:**
  - Open **Settings → Toy Sandbox** and confirm **Strike Max Power** defaults to `8.5 m/s` with slider range `6.0 – 11.5 m/s`.
  - Open **Skill Shop** and confirm **Power Surge** displays `9.8 / 10.6 / 11.5 m/s` across Ranks 1–3.
- [x] **AI Shot Calibration (1P 8-Ball / 9-Ball vs. AI):** Play a full rack against the AI and verify AI shots carry enough pace to pocket balls cleanly on the heavier cloth without routinely dying short or blasting wildly.

### 6. Pocket-Jaw Parity & Mobile Performance
- [x] **Pocket-Jaw Bounce Parity:** With Sandbox `Unlimited` bounces enabled, aim an object ball or cue ball with heavy side English directly at a corner or side pocket jaw corner — confirm the live bounce matches the predicted post-jaw line closely.
- [x] **60 fps Aim Smoothness:** On a full 15-ball rack (especially with Sandbox `4.5m` + `Unlimited` bounces active), drag aim and English continuously — confirm smooth, stutter-free aiming feedback.

---

## Part 2 — Before vs. After Physics Reference

| Parameter | Before (M6) | After (Milestone 7) | Effect You Should Feel |
| :--- | :---: | :---: | :--- |
| Cloth rolling resistance (`MU_ROLLING`) | `0.015` | **`0.028`** | Club-cloth deceleration; eliminates endless coasting |
| Low-speed settling ramp (`< 0.18 m/s`) | None | **Up to `2.0×` decel** | Balls plant cleanly instead of creeping |
| Linear sleep threshold | `0.001 m/s` | **`0.006 m/s`** | Crisp turn endings |
| Vertical spin decay (`MU_SPINNER`) | `0.044` | **`0.12`** | Spin dies at realistic real-ball rate |
| Stationary spin-down boost | `1.0×` | **`1.75×` when stopped** | No "spinning top" delay after ball stops |
| Angular sleep threshold | `0.01 rad/s` | **`0.15 rad/s`** | Eliminates waiting on invisible residual spin |
| Cushion restitution | Flat `0.88` | **`0.80` soft → `0.68` hard** | Lively lags, controlled smashes |
| Cushion nose height (`h_nose`) | `0` (equator) | **`0.27 R` above equator** | Reverses/damps stale pre-bounce roll on rail hits |
| Ball-to-ball friction (`MU_BB`) | `0.0` (frictionless) | **`0.05` (2D Coulomb cone)** | Authentic CIT/SIT throw, gearing, & vertical spin transfer |
| Cue-strike energy coupling | `0.0` | **`0.55` × offset²** | Balanced speed-vs-spin tradeoff; zero squirt/miscues |
| Default max strike power / preview | `9.5` / `5.5 m/s` | **`8.5` / `4.6 m/s`** | Natural break & positional pacing |
| Power Surge (R1 / R2 / R3) | `11.0 / 11.8 / 12.5` | **`9.8 / 10.6 / 11.5 m/s`** | Keeps overdrive break headroom without pinballing |
| AI shot power range | `3.0 – 9.5 m/s` | **`2.6 – 8.5 m/s`** | Matched to updated cloth & rail dynamics |

---

## Part 3 — Automated Verification Status
- [x] `7/7` headless unit test suites passing (`tools/run_gates.ps1`).
- [x] `<= 0.1 mm` live-vs-predictor parity verified on heavy CIT/SIT cut shots, oblique English rail bounces, pocket-facing jaw bounces, and obstacle bounces.
- [x] `TrajectoryPredictor` avg benchmark: **`1.548 ms`** (limit `< 1.75 ms` local / `< 3.0 ms` CI).
- [x] 100-run bit-exact determinism (`<= 1e-12`) verified.
