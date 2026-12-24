# QuiverMaster

**QuiverMaster** is a lightweight, modern Hunter ammo tracker, automated quiver organizer, and smart vendor restocker built for World of Warcraft Classic Era / 1.15+ / 1.60+ clients.

---

## Key Features

### 1. Live Ammo HUD & Quick-Swap
* **Active vs. Backup Tracking:** Displays your currently equipped ammo count and icon separately from secondary/boss reserve ammo in your quiver or bags.
* **Real-Time Burn Rate & Time Remaining:** Calculates live rounds-per-minute during combat encounters and estimates remaining shooting time (`1h 12m`, `14m`, etc.).
* **1-Click & Keybind Ammo Swapping:** Click the HUD swap icon, use `/qm swap`, bind a key under **Options → Key Bindings → QuiverMaster**, or drag the auto-updating `QuiverMasterSwap` macro directly onto any action bar.
* **Smart Equip & Boss Reminders:**
  * Alerts you immediately if your ammo slot empties out (`0` rounds) or when higher-item-level ammo is sitting in your bags.
  * **Boss Lesser-Ammo Alert:** Detects Raid and Dungeon bosses when carrying both trash and boss ammo, reminding you to swap before pulling (or after Feign Death).

### 2. Quiver-Cap Anchored Auto-Vendor & Manual Restock Card
* **Dual-Thumb Auto-Vendor Target Bar:**
  * **Left Segment (`Q:1` to `Q Full`):** Sets how many quiver stacks to fill automatically at ammo vendors.
  * **Right Segment (`+0` to `+16` Bag Overflow):** Unlocks automatically once your quiver target reaches `Q Full` (remembering your previous overflow setting whenever you temporarily lower the quiver target).
  * **4 Quick Presets:** `Manual Card (0+0)`, `Full Quiver`, and 2 customizable user preset slots (`Left-Click` to load, `Right-Click` or `Shift-Click` to save and rename).
* **Manual Vendor Restock Card (`0+0` Mode):**
  * Setting the target to `0` (`Manual Card (0+0)`) disables auto-buying and opens a compact restock card docked beside the merchant window whenever you talk to an ammo vendor.
  * **Leveling Upgrade Banner:** Automatically highlights when a vendor sells higher-level arrows/bullets than what you currently have equipped.
  * **Low-Tier Vendor Protection:** Automatically aborts auto-buying if a vendor only sells arrows/bullets below your character's level tier, popping up the Manual Restock Card with a warning banner and two-click confirmation instead.
  * **Top Off Partial Stack + Stack Slider:** Rounds partial stacks up to `200` and lets you select exact full stacks (`0–20`) with live gold/silver/copper cost before clicking **Buy**.
* **Gold Reserve Protection:** Protects a configurable gold floor (`0g` to `5g`) from being spent on automatic restocks.

### 3. Auto-Shuffle & Threshold Alerts
* **Auto-Shuffle Overflow to Quiver:** Automatically consolidates partial ammo stacks and moves overflow ammo from main bags into open quiver/ammo pouch slots out of combat.
* **Three-Tier Low Ammo Alerts:** Customizable **Reminder**, **Low**, and **Critical** thresholds with independent HUD Banner, Chat, Center-Screen Raid Warning, and Sound alerts.

### 4. Themes & Bar Customization (`/qm themes`)
* **8 Built-In Themes:** `Emerald Glass`, `Classic`, `Black Modern`, `Slate`, `Hunter Green`, `Quiver Leather`, `Arcane Sentinel`, and `Borderless`.
* **Live Bar Customizer:** Customize Track BG, Quiver Fill, Overflow Fill, Slot Ticks, and Border colors with opacity, plus toggle border thickness (`Off`, `1px`, `2px`), slot tick dividers, and bar height (`8px`–`20px`).

---

## Slash Commands

| Command | Description |
| :--- | :--- |
| `/qm` or `/qm options` | Open the QuiverMaster settings panel |
| `/qm themes` | Open the Themes & Bar Customization page |
| `/qm swap` | Cycle between usable ammo types in bags (Boss / Trash) |
| `/qm hud` | Toggle the Ammo HUD visibility |
| `/qm lock` | Lock or unlock the Ammo HUD position |
| `/qm equip` | Toggle the Better Ammo HUD Alert |
| `/qm bossalert` | Toggle the Boss Lesser-Ammo Alert |
| `/qm shuffle` | Toggle automatic bag-to-quiver ammo shuffling |
| `/qm reset` | Reset the Ammo HUD to its default screen position |

---

## Installation

1. Download or clone the repository into your World of Warcraft `Interface\AddOns\` folder so the path is:
   ```text
   World of Warcraft\_forever_\Interface\AddOns\QuiverMaster\
   ```
2. Ensure `QuiverMaster.toc`, `QuiverMaster.lua`, and `icon.tga` are inside that folder.
3. Restart the game or type `/reload` in chat.
