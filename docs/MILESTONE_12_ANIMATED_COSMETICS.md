# Milestone 12: Modular Style Shop, Animated Tables, Elemental FX & Per-Item Color Unlocks

**Branch:** `feature/milestone-12-animated-cosmetics`  
**Status:** Implemented & Verified

---

## 1. Overview
Milestone 12 expands Oracle Pool's cosmetic customization into a fully modular **`STYLE`** storefront with **4 dedicated sub-tabs** (`TABLES`, `CUES`, `FX`, `BALLS`) and **per-item subsequent color unlocks** across every category. Every visual effect is strictly cosmetic with zero alteration to deterministic 480Hz physics (`BilliardsPhysics.gd`) or synchronous lookahead (`TrajectoryPredictor.gd`).

## 2. Key Features

### 2.1 Four Modular `STYLE` Sub-Tabs (`SkillShopPanel.gd`)
- **`[ TABLES ]` (9 Themes — 5 Static + 4 Semi-Animated):**
  - Existing static themes (*Classic Tournament*, *Neon Deep Space*, *Pro Tournament*, *Midnight Club*, *Astral Prism*) + 4 new semi-animated tables:
    - **Neon Pulse Grid** (`800 CR`): Breathing diamond circuit lattice in the cloth + twin chasing neon perimeter rail comets.
    - **Synth Velocity** (`950 CR`, `TRAILS`): Subtle synthwave cloth grid, pulsing pocket halos, and luminous fading **ball-travel lines** rendered beneath rolling balls.
    - **Aurora Cosmos** (`1,100 CR`, `TRAILS`): Drifting twinkling starfield, sweeping translucent aurora cloth curtains, and starlight ball wakes.
    - **Imperial Chrono** (`1,250 CR`): Slowly rotating celestial compass filigree in the cloth + gliding golden metallic rail glints.
  - Every table theme has **5 OLED-contrast-validated color variations** (starter color included free on unlock; 4 extra color unlocks at `100–150 CR` each).
- **`[ CUES ]` (7 Cue Designs — 5 Existing + 2 New):**
  - Adds **Stormbreaker Alloy** (`600 CR`, tri-band metallic tech shaft with collar ring) and **Obsidian Viper** (`750 CR`, stealth matte-black shaft with glowing ferrule and triple grip bands).
  - Every cue includes 1 starter color trim free + **5 extra color trims** (`100–125 CR` each: *Electric Teal*, *Cobalt Blue*, *Venom Green*, *Crimson Red*, *Solar Gold*, *Plasma Violet*).
- **`[ FX ]` (Decoupled Elemental Ball Contact FX):**
  - Pair any Cue Stick with any Ball Contact Effect: **No Ball FX** (Free), **Electric Arcs** (`500 CR`), **Kinetic Sparks** (`500 CR`), **Billowing Smoke** (`550 CR`), **Blazing Flames** (`600 CR`), and **Arcane Vapor** (`650 CR`).
  - Ignites the cue ball on strike and transfers visually onto every contacted object ball during the shot, fading smoothly as balls come to rest.
  - Every elemental FX includes 1 starter color free + **5 extra colors** (`125 CR` each: *Electric Teal*, *Electric Blue*, *Electric Green*, *Electric Red*, *Solar Amber*, *Plasma Violet*).
- **`[ BALLS ]` (All 10 Solo Ball Skins — CR-Gated, Solo Mode Only):**
  - 8-Ball and 9-Ball always remain classic regulation pool balls.
  - Preserves all 6 original procedural styles (*Jewel Gloss Solids* `200 CR`, *Tournament Stripes* `250 CR`, *Equatorial Rings* `300 CR`, *Two-Tone Split* `350 CR`, *Marbled Swirl* `450 CR`, *Constellation Dots* `500 CR`) and adds 2 new 3D procedural sphere skins: **Neon Plasma Bands** (`650 CR`) and **Solar Starburst** (`750 CR`).
  - Players start with **Classic Regulation** (Free) and **Random Unlocked Mix** (Free shuffle strictly across owned ball skins and owned palettes).
  - Each unlockable Ball Skin includes **Curated Mix** free as its starter palette (preserving all existing Solo multi-color & mirror-symmetry variety) plus **4 unlockable curated color packs** (`100 CR` each: *Crimson & Gold*, *Cobalt & Sky*, *Violet & Magenta*, *Obsidian & Gold*).

### 2.2 Per-Item Color Unlock UX
- Circular tactile color swatches appear directly inside every customizable card.
- **Owned colors:** 1-tap equips the color and updates the card preview and live table immediately.
- **Locked colors (on owned items):** Tap 1 previews that exact color right inside the card and arms inline 2-tap confirmation; Tap 2 unlocks and auto-equips it.
- **Locked items:** Tapping any color swatch previews that color on the card before unlocking the parent item.
- Animated table swatches and elemental FX cards animate live inside the Shop!

## 3. Persistence & Verification
- Backwards-compatible `user://progression.json` extensions (`unlocked_fx`, `equipped_fx`, `unlocked_ball_skins`, `equipped_ball_skin`, `unlocked_colors`, `equipped_colors`) preserve all legacy Credits, Skills, Themes, and Cues seamlessly.
- Verified with expanded unit suites (`test_themes_and_juice.gd` & `test_progression_and_skills.gd`), `tools/run_gates.ps1`, and 16:9 / 20:9 OpenGL visual captures.
