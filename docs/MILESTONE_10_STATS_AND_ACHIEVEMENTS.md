# Milestone 10: Career Stats, Achievements & Navigation Polish

**Branch:** `feature/milestone-10-stats-and-achievements`  
**Status:** Implemented & Verified

---

## 1. Overview
Milestone 10 adds persistent **Career Stats**, a **14-Achievement Trophy System** (`1,050 CR` total bonus credit pool) with queued non-blocking toast notifications, and an auto-saving **Save & Start Screen** navigation option inside in-game Settings. Shot Replay & Rewind were intentionally omitted to keep the mobile HUD uncluttered.

## 2. Key Features

### 2.1 Shot Classification (`Table.gd`)
- **True Bank Shot:** Object ball rebounds off a non-adjacent main cushion rail or obstacle before pocketing (excluding pocket jaws and rail-runners).
- **Combo Shot:** Non-break pocketed object ball (`bid != first_contact_id`) driven by an object-to-object ball collision rather than directly by the cue ball (`COMBO SHOT!` callout).
- **Carom Shot:** Non-break pocketed object ball (`bid != first_contact_id`) struck directly by the cue ball after contacting `first_contact_id` (`CAROM SHOT!` callout).
- **Clean Sweep (Solo Flawless):** Clearing a Solo layout with zero lives lost (`match_lives_lost == 0`, persisted across Save/Continue).
- **Break & Run:** Winning an 8-Ball or 9-Ball match vs. AI without fouling, missing after the break, or yielding a turn to the AI (`match_break_run_valid`, persisted across Save/Continue).

### 2.2 Career Stats & 14 Achievements (`AchievementCatalog.gd`, `StatsManager.gd`, `GameStateStore.gd`)
- Persisted in `user://stats.json` (wiped alongside `progression.json` and `save_game.json` via Start Screen's **Reset Progression** confirmation).
- **Integrity Guard:** Sandbox-tainted racks and 2P Local hotseat matches never increment career stats or unlock achievements.
- **14 Achievements (`1,050 CR` Pool):** *First Blood* (`+25 CR`), *Table Regular* (`+50 CR`), *Century Club* (`+100 CR`), *Bank Teller* (`+75 CR`), *Chain Reaction* (`+50 CR`), *Double Trouble* (`+50 CR`), *In the Zone* (`+75 CR`), *Unstoppable* (`+125 CR`), *Solo Finisher* (`+50 CR`), *Clean Sweep* (`+100 CR`), *8-Ball Champion* (`+75 CR`), *9-Ball Shark* (`+75 CR`), *Oracle Adept* (`+50 CR`), and *Break & Run* (`+150 CR`). Bonuses auto-credit straight into `user://progression.json`.

### 2.3 UI & Navigation Polish (`AchievementToast.gd`, `StatsPanel.gd`, `StartScreen.gd`, `SettingsPanel.gd`, `HUD.gd`)
- **Queued `AchievementToast`:** Anchored below `TopSafeMargin`, `MOUSE_FILTER_IGNORE` across its entire subtree, smooth slide/fade in-hold-out cycling through simultaneous unlocks with upgrade chime audio.
- **Shared `StatsPanel` Modal:** Tabbed **`ACHIEVEMENTS (N/14)`** (touch-scrollable cards with procedural golden trophies, CR badges, and progress bars) and **`CAREER STATS`** (2-column grid for Match Record & Shot Mastery), mounted on both `StartScreen` (`SHOP | TROPHIES` in Row 2) and in-game `SettingsPanel` (`SHOP | TROPHIES`).
- **Auto-Saving `SAVE & START SCREEN`:** Added directly above `FORFEIT GAME` inside in-game `SettingsPanel`, saving the active match to `save_game.json` and returning cleanly to `StartScreen` with `CONTINUE` ready.
