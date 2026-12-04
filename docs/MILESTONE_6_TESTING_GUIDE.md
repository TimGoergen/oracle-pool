# Oracle Pool — Milestone 6 Testing & Reference Guide

**Branch:** `feature/milestone-6-progression`  
**Verified Mobile Build:** `0.0.0.0080` (commit `95679f9`)

Use this document as a hands-on testing checklist and exact numeric reference for everything implemented in **Milestone 6** (Progression, Credits, Chargeable Active Skills, Expanded Solo Mode, and Random Ball Colors & Styles).

---

## Part 1 — Mobile Testing Checklist

### 1. Start Screen & 3-Mode Menus
- [x] **3-Row Start Screen Dock:** Verify `[CONTINUE]`, `[SKILLS ✦ CR]`, and `[START | Settings]` fit cleanly above the bottom safe-area inset, and that `SKILLS` lights up with a gold border + `●` dot whenever you can afford a purchase.
- [x] **Clean 3-Mode Selector:** Tap **START** and confirm the modal shows only **`SOLO | 8-BALL | 9-BALL`** (no Arcade/Adventure option), and shows the `1P (vs AI)` / `2P (Local)` row only for 8-Ball and 9-Ball.
- [x] **In-Game Settings:** Open Settings mid-match and confirm the mode selector shows only **`SOLO | 8-BALL | 9-BALL`**.
- [x] **Reset Progression** *(test last)*: From **Start Screen → Settings → RESET PROGRESSION**, confirm the inline confirmation dialog wipes Credits, Skills, unlocked Slots, and disables `CONTINUE`.

### 2. Solo Mode: Random Layouts, Scaled Lives & Ball Variety
- [x] **Layout Variety:** Start Solo and play/restart multiple racks to verify you see a mix of the 5 classic racks and 7 symmetrical setups (never repeating back-to-back) and that the layout name displays in the top HUD (e.g., `COSMIC RING — 10 BALLS LEFT`, `7-BALL HEXAGON — BREAK (7 BALLS)`).
- [x] **Ball Color & Style Variety:** Check both classic standard racks and custom color/style themes (*Solid, Stripe, Rings, Swirl, Split, Dots*):
  - Every custom ball contrasts clearly against the emerald felt and is unmistakably distinct from the ivory cue ball.
  - Symmetrical setups mirror colors and styles left-to-right.
  - No non-standard color ever appears on fewer than 2 balls.
  - 3D rolling spin reads smoothly across *Swirl*, *Rings*, *Split*, and *Dots*.
- [x] **8-Ball & 9-Ball Isolation:** Confirm 8-Ball and 9-Ball always use classic standard racks and standard pool balls.
- [x] **Scaled Starting Lives (`LIVES: N`):** Confirm Solo starts at **`LIVES: 3`** for `<= 10`-ball layouts, **`LIVES: 4`** for `11–15`-ball racks (e.g., *8-Ball Rack*), and **`LIVES: 5`** for `16+` balls, and that every dry shot (including the Break) or scratch deducts 1 life (color shifts white → gold at `2` → red at `1`).
- [x] **Out-of-Lives Result Screen:** At `0` lives, confirm:
  - Strict **`0 CR`** payout (`Rack Failed — 0 CR`).
  - **`RETRY RACK`** replays the **exact same layout and ball theme**.
  - **`START SCREEN`** returns to the title screen cleanly.
  - **`SKILLS`** opens the Skill Shop.
- [x] **Cleared Rack Result Screen:** Clearing all balls shows **`NEW RACK`** (which rolls a fresh non-repeating layout and ball theme) alongside **`SKILLS`** and **`START SCREEN`**.

### 3. Right-Lane Ergonomics & Plunger Haptics
- [x] **Table-Aligned Right Lane:** Verify `SkillBar` (top ~35%), the `40 px` gap, and `PowerPlunger` (bottom ~65%) stay strictly aligned with the table's outer top and bottom edges.
- [x] **Skill Icon Margins:** Verify comfortable vertical margins above the top skill icon and below the bottom skill icon inside `SkillBar`.
- [x] **Clean Plunger:** Confirm there is no `"PULL"` text label on `PowerPlunger`.
- [x] **Detent-Only Haptics:** Drag `PowerPlunger` slowly across its full range — haptic ticks should fire **only** at **`0%`, `25%`, `50%`, `75%`, and `100%`** (silent between detents).
- [x] **2P Local Muscle Memory:** Launch a 2P Local 8-Ball or 9-Ball game and verify `SkillBar` hides while `PowerPlunger` stays locked in the exact same lower position.

### 4. Credit Economy, Bank-Shot Filter & Oracle Charge
- [x] **Credit Pacing:** Play a couple full Solo racks and 1P 8-Ball/9-Ball matches vs. AI — verify a strong game earns roughly **25–60 CR** (so the first `150 CR` skill takes ~3–5 good games rather than 1).
- [x] **Bank-Shot Exclusions:**
  - A ball rattling off a pocket corner/jaw into that pocket must **not** count as a Bank Shot.
  - A rail-runner skimming along a cushion into a pocket bordering that same rail must **not** count as a Bank Shot.
  - A true cross-table bank off a non-adjacent rail into a pocket **must** award `+5 CR` and `+15 Charge`.
- [x] **Oracle Charge (`0..150`):** Confirm Charge fills briskly over ~3–5 good shots, resets to `0` at the start of every rack, and earns **`0` Charge** on shots where a 1-shot active skill was used.
- [x] **Sandbox Credit Lockout:** Toggle **Settings → Toy Sandbox** on:
  - Top-right HUD switches from `✦ CR` to amber **`SANDBOX`**.
  - Finishing the rack pays **`0 CR`** (`Sandbox Active — No Credits`), even if you tap *Reset Standard* or Continue the saved match later.

### 5. Skill Shop & All 7 Active Skills
> **Quick Testing Tip:** Use **Settings → Toy Sandbox → `+1,000 Credits`** to fund unlocks/upgrades immediately and **`Fill Charge (150)`** to test Rank effects and skill stacking without grinding.

- [ ] **Shop Access & 2-Tap Confirm:** Open **SKILLS** from Start Screen, Result Banner, and in-game Settings. Confirm:
  - Rank 1 unlock costs step up by `+50 CR` per unlocked skill (`150 → 200 → 250 → 300 → 350 → 400 → 450 CR`).
  - First tap on any buy/upgrade/slot button arms an inline amber confirmation; second tap completes the purchase.
  - Opening Skills mid-rack lets you purchase/upgrade, but locks equipping/unequipping until the rack ends.
- [ ] **Skill Stacking Visual:** Activate 2 equipped skills before shooting and verify `SkillBar` displays the remaining Charge plus a brighter pending-spend band for the reserved Charge.
- [ ] **Spot-Check All 7 Skills:**
  - **Oracle Sight:** Extended trajectory line, rail bounces, object-ball path, and post-contact cue path.
  - **Vibrio Overdrive:** Enlarged safe spin circle in both `SpinWidget` and `SpinDialog`.
  - **Power Surge:** Higher max plunger power (`11.0 / 11.8 / 12.5 m/s`) + glowing plunger border.
  - **Gravity Well:** Glowing expanded pocket capture rings on the table + more forgiving pocket drops.
  - **Scratch Shield:** Green cue-ball halo; negates scratch foul/life loss (R1 passes turn in 8/9-Ball, R2 keeps turn on pot & saves 8-ball scratch, R3 preserves run-out streak).
  - **Midas Shot:** Gold cue-ball halo; multiplies Credits earned on that shot (`2.0x / 2.5x / 3.0x`).
  - **Second Wind:** Instant `+1 / +1 / +2` lives in Solo; dimmed `N/A` and unspendable in 8-Ball and 9-Ball.

### 6. Aiming Accuracy & Save/Continue Persistence
- [ ] **Swept-Ball Pocket-Jaw Prediction:** Aim an object ball right toward the corner or side pocket jaw edge — verify the yellow object-ball preview line clips accurately at the jaw instead of falsely extending straight into the pocket when the ball's width will bounce off.
- [ ] **Mid-Rack Continue:** Mid-Solo rack (after losing a life, earning Charge, or arming a skill), force-close and reopen the app → tap **CONTINUE** and verify layout, ball style theme, ball positions, lives remaining, and Charge all restore cleanly.

---

## Part 2 — Solo Layouts, Ball Colors & Style Logic Reference

### 1. Solo Layout Catalog (12 Total)
| Category | Layout Name | Object Balls (`N`) | Starting Lives | Starting Turn State |
| :--- | :--- | :---: | :---: | :--- |
| **Classic Rack** | 8-Ball Rack | 15 | 4 | Break |
| **Classic Rack** | 10-Ball Rack | 10 | 3 | Break |
| **Classic Rack** | 9-Ball Diamond | 9 | 3 | Break |
| **Classic Rack** | 7-Ball Hexagon | 7 | 3 | Break |
| **Classic Rack** | 6-Ball Sprint | 6 | 3 | Break |
| **Symmetrical Setup** | Cosmic Ring | 10 | 3 | Play |
| **Symmetrical Setup** | Hourglass | 10 | 3 | Play |
| **Symmetrical Setup** | Rail Corridor | 10 | 3 | Play |
| **Symmetrical Setup** | Pocket Guards | 10 | 3 | Play |
| **Symmetrical Setup** | Crosshair | 9 | 3 | Play |
| **Symmetrical Setup** | X-Formation | 9 | 3 | Play |
| **Symmetrical Setup** | Twin Diamonds | 8 | 3 | Play |

- **Starting lives rule:** `<= 10` balls → **`3` lives** · `11–15` balls → **`4` lives** · `16+` balls → **`5` lives**.

- **First Solo game:** Uniform random across all 12 → **8.33%** each (**41.7%** classic rack / **58.3%** symmetrical setup).
- **New Rack:** Excludes the layout just played → **9.09%** (1/11) across the remaining 11 (never repeats back-to-back).
- **Retry Rack:** **100%** replays the exact failed layout and ball theme.

### 2. Standard Pool Balls vs. Custom Theme
- **After a Custom rack:** **40%** Classic Standard Pool Balls / **60%** Custom Color & Style Theme.
- **After a Standard rack:** **0%** Standard / **100%** Custom Theme (never repeats Standard back-to-back).
- **Long-run steady-state average:** **~28.6%** Standard / **~71.4%** Custom.

### 3. Custom Color Count `K` (`>= 2` Balls Per Color Rule)
Maximum colors allowed on a rack: `max_k = min(5, floor(N / 2))`. Every color chosen in a custom theme is mathematically guaranteed to appear on **at least 2 object balls**.

Base weights `[14, 34, 26, 18, 8]` for `K = 1..5`, normalized to each layout's ball count:

| Layout Ball Count (`N`) | Max `K` | 1 Color | 2 Colors | 3 Colors | 4 Colors | 5 Colors |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **10 or 15 balls** | 5 | **14.0%** | **34.0%** | **26.0%** | **18.0%** | **8.0%** |
| **8 or 9 balls** | 4 | **15.2%** | **37.0%** | **28.3%** | **19.6%** | — |
| **6 or 7 balls** | 3 | **18.9%** | **45.9%** | **35.1%** | — | — |

### 4. Color Swatches & Distinct-Hue Guarantee
- **10 high-contrast swatches across 7 hue families:**
  - `red`: Crimson, Maroon, Coral
  - `blue`: Cobalt, Sky
  - `yellow`: Gold · `purple`: Violet · `orange`: Tangerine · `pink`: Magenta · `dark`: Obsidian
- Swatches are shuffled and selected in a **distinct-hue pass first**, guaranteeing every color in a 2–5 color rack comes from a distinct hue family for maximum table readability.

### 5. Ball Styles (6 Procedural 3D Sphere Textures)
Equal **16.7% (1/6)** base weight each: **Glossy Solid**, **Classic Stripe**, **Equatorial Rings**, **Marbled Swirl**, **Two-Tone Split**, **Constellation Dots**.
- When **`K = 1`:** **100%** uniform single style across the whole rack.
- When **`K >= 2`:** **55%** Uniform Style (all colors share one style) / **45%** Mixed Style-Per-Color (each color gets its own distinct style; balls of the same color always share the same style).

### 6. Color Placement Patterns
- **7 Symmetrical Setups:** Left/right mirrored pairs `(L, R)` are locked together as 2-ball pairs, and centerline balls are paired symmetrically top-to-bottom (`floor(N / 2)` pairs total). Assignment flips **50% Banded** (contiguous color zones) vs. **50% Alternating** (cycling `0..K-1`). Any single odd middle ball joins color `0` (preserving exact mirror symmetry and `>= 3` count).
- **5 Classic Racks:** Balls are divided evenly across the `K` colors (`floor(N / K)`, plus `+1` for the first `N % K` colors) and placed **50% Row-Ordered** vs. **50% Shuffled Mosaic**.

---

## Part 3 — Credits, Oracle Charge & Skill Catalog Reference

### Shot & Match Payouts (`ProgressionManager.gd`)
| Event | Credits (`CR`) | Oracle Charge (`0..150`) | Notes |
| :--- | :---: | :---: | :--- |
| Object ball pocketed | `+1 CR` | `+10` | Own group only in assigned 8-Ball |
| True Bank Shot *(non-break)* | `+5 CR` | `+15` | Excludes pocket jaws & adjacent rail-runners |
| Multi-Pot *(2+ balls, non-break)* | `+4 CR` | `+15` | Per non-break multi-pot shot |
| Run-Out Streak *(2+ consecutive pots)* | `+1 CR / shot` | `+5 × (streak - 1)` *(cap `+25`)* | Resets on miss, foul, or unshielded scratch |
| **Solo Rack Clear Bonus** | `max(4, round(N × 0.8))` | — | `15` balls → `+12 CR` · `10` → `+8` · `9` → `+7` · `6` → `+5` |
| **Solo Fast Efficiency** *(shots `<= N + 3`)* | `max(3, round(N × 0.5334))` | — | `15` balls (`<=18`) → `+8 CR` · `10` (`<=13`) → `+5` · `6` (`<=9`) → `+3` |
| **Solo Good Efficiency** *(shots `<= N + 6`)* | `max(2, round(N × 0.2667))` | — | `15` balls (`<=21`) → `+4 CR` · `10` (`<=16`) → `+3` · `6` (`<=12`) → `+2` |
| **Solo Rack Failed (0 lives)** | **`0 CR` (strict)** | — | No partial shot earnings on failed Solo racks |
| **8-Ball / 9-Ball Win vs. AI** | `+20 CR` | — | Losses keep consolation shot CR |
| **2P Local / Sandbox Active** | **`0 CR`** | Normal in Sandbox / Off in 2P | Sandbox taint persists past Reset Standard & Continue |

### Shop Pricing (`15,950 CR` Full Mastery)
- **Rank 1 Skill Unlocks (escalating `+50 CR` each):** `150 → 200 → 250 → 300 → 350 → 400 → 450 CR` (`2,100 CR` total for all 7)
- **Rank 2 Upgrade:** `500 CR` per skill (`3,500 CR` total)
- **Rank 3 Upgrade:** `1,250 CR` per skill (`8,750 CR` total)
- **Loadout Slot Unlocks:** Slot 1 free · Slot 2 **`400 CR`** · Slot 3 **`1,200 CR`** (`1,600 CR` total)

### All 7 Chargeable Active Skills (`SkillCatalog.gd`)
| Skill | Charge (R1 / R2 / R3) | Rank 1 | Rank 2 | Rank 3 |
| :--- | :---: | :--- | :--- | :--- |
| **Oracle Sight** | `55 / 45 / 35` | 3.5 m · 2 bounces · 1.0 m obj + cue | 4.0 m · 3 bounces · 1.8 m obj bounces | 4.5 m · Unlimited · 3.0 m full path |
| **Vibrio Overdrive** | `45 / 35 / 25` | 80% R safe English tip range | 86% R safe English tip range | 92% R safe English tip range |
| **Power Surge** | `45 / 35 / 25` | 11.0 m/s max strike power | 11.8 m/s max strike power | 12.5 m/s max strike power |
| **Gravity Well** | `70 / 55 / 45` | +15% pocket capture radius | +22% pocket capture radius | +30% pocket capture radius |
| **Scratch Shield** | `65 / 55 / 45` | Negates scratch foul & BIH | Negates scratch + keeps turn on pot | Full ward + protects run-out streak |
| **Midas Shot** | `55 / 45 / 35` | 2.0x Credits on shot | 2.5x Credits on shot | 3.0x Credits on shot |
| **Second Wind** *(Instant, Solo only)* | `65 / 55 / 45` | +1 Life in Solo mode | +1 Life in Solo mode | +2 Lives in Solo mode |
