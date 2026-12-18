# QuiverMaster

**QuiverMaster** is a lightweight, zero-dependency ammo manager for **WoW Classic** Hunters. It automatically equips your highest-tier usable ammo, keeps your quiver sorted, refills exact rounds at merchants based on your equipped weapon, and tracks your remaining shots and combat time right on your screen.

---

## Quick Features

- **Smart Exact-Round Vendor Auto-Restock** (matches equipped Bows/Crossbows/Guns; buys exact rounds to fill partial stacks first)
- **Dynamic Quiver Cap & Overflow Buffer Sliders** (scales to your quiver slots + `0–10` extra bag overflow stacks)
- **Auto-Equip Best Ammo & Hot-Swap** (automatically equips highest item-level usable ammo, even mid-combat)
- **Boss / Trash Quick-Swap & Boss Lesser-Ammo Alert** (cycles 2–3+ ammo types via HUD button, action bar drag, minimap right-click, or keybind)
- **6 Visual HUD Themes + Live Custom Style Builder** (**Classic**, **Black Modern**, **Slate**, **Hunter Green**, **Quiver Leather**, **Borderless**, and custom RGBA/border controls)
- **Quiver Sorting & Overflow Bag Consolidation** (automatically merges partial stacks and moves loose ammo into quiver slots)
- **Combat Ammo & Time-Left HUD** (live shot counts, quiver vs. bag breakdown tooltip, and combat duration estimate)
- **Gold-Aware Restocking & Low-Ammo Alerts** (reputation-aware pricing, `0–5g` gold reserve protection, and sound/visual warnings)
- **Minimap & Addon Drawer Integration** (native draggable minimap icon + automatic EllesmereUI/ElvUI drawer support)
- **Zero External Dependencies** (pure Blizzard API, lightweight memory footprint)

---

## Feature Descriptions

### Exact-Round Vendor Auto-Restock & Overflow Buffers
- **Matches Equipped Ranged Weapon:** Automatically detects your currently equipped ranged weapon when you open a merchant window—buying **Arrows** for Bows and Crossbows, or **Bullets** for Guns.
- **Exact Individual-Round Top-Off:** Because WoW's vendor UI only lets players manually buy full 200-round stacks, QuiverMaster uses the merchant API to buy the **exact number of individual rounds** needed to top off partial stacks first, then buys full stacks up to your configured cap—even while carrying higher-level Auction House or crafted Boss ammo in your quiver.
- **Dynamic Quiver Cap & Overflow Sliders:** Set a Vendor Restock Cap that automatically scales to your equipped quiver's slot count (or cap lower to reserve slots for crafted/AH ammo), plus an Overflow Vendor Restock slider (`0–10` extra stacks) to store buffer stacks in your general bags for long raids or dungeon runs.
- **Gold-Aware Pricing & Gold Reserve:** Reads the vendor's actual reputation-discounted price so low-gold characters never trigger insufficient-funds errors, and enforces your Vendor Restock Gold Reserve (`0–5g`) so restocking never spends gold needed for repairs, flight paths, or training.

### Auto-Equip, Boss/Trash Quick-Swap & Boss Lesser-Ammo Alert
- **Automatic Best-Ammo Equip:** Automatically equips the highest item-level usable arrows or bullets in your bags (safely respecting combat lockdowns and hot-swapping immediately if your active stack runs out).
- **Multi-Ammo Quick-Swap Button:** Unchecking Auto-Equip Best Ammo enables a square next-ammo icon button on the HUD (which you can also drag onto any Action Bar slot with live icon updates) to cycle smoothly across 2, 3, or more usable ammo types.
- **Upward-Growing Boss Lesser-Ammo Alert:** When targeting a Raid or Dungeon boss while wearing lesser ammo, an upward-growing alert pill appears right above the HUD so you can swap in one click—or ignore it if you're intentionally saving expensive Boss ammo on progression pulls or lower-level farms.

### Quiver Organization & Overflow Shuffling
- **Automatic Stack Consolidation:** Automatically merges partial stacks of matching ammo and moves loose stacks from your general bags into open quiver or ammo pouch slots as space frees up.

### Visual HUD Themes & Live Custom Style Builder
- **6 One-Click Theme Presets:** Match your UI scheme under **Options -> AddOns -> QuiverMaster -> Themes** (or `/qm themes`) with live preview cards for **Classic**, **Black Modern**, **Slate**, **Hunter Green**, **Quiver Leather**, and **Borderless**.
- **Live Custom Style Builder:** Design your own HUD look with RGBA background and border color pickers, border toggle, 4 border styles (**Solid**, **Double**, **Tooltip**, **Gold Trim**), and `1px–3px` border thickness.

### Combat Ammo HUD, Timer & Low-Ammo Warnings
- **Live Combat Readout:** Displays your active ammo count and icon alongside your total backup reserve count and icon, shows a quiver vs. main-bag breakdown on hover, and estimates combat time remaining once you start shooting.
- **Customizable Threshold Alerts:** Configure Reminder, Low Ammo, and Critical Ammo thresholds with sound alerts and HUD scaling under **Options -> AddOns -> QuiverMaster** (or `/qm`).

### Minimap & Addon Drawer Button
- **Instant Access:** Includes a draggable minimap icon that automatically integrates into addon drawers like **EllesmereUI** and **ElvUI**.
- **Quick Controls:** **Left-Click** to open the QuiverMaster settings panel, or **Right-Click** to quick-swap between your usable ammo types.

---

## Slash Commands & Keybindings

- `/qm` — Open the QuiverMaster options panel
- `/quivermaster` — Open the QuiverMaster options panel
- `/qm themes` — Open the HUD Themes & Custom Style Builder tab
- `/qm swap` — Cycle/swap between your usable ammo types (Boss / Trash)
- `/qm restock` — Manually trigger vendor ammo restock while at a merchant
- `/qm shuffle` — Consolidate and move loose ammo from bags into your quiver
- `/qm hud` — Toggle the ammo HUD visibility on or off
- `/qm lock` — Lock or unlock the ammo HUD frame position
- `/qm reset` — Reset the ammo HUD position to the center of the screen
- `/qm status` — Print current ammo counts, equipped weapon type, and restock cap status in chat

- **Keybindings:** Open **Esc -> Key Bindings -> QuiverMaster** to bind **Quick-Swap Ammo** to any key or mouse button.

---

## Installation

1. Install directly through the **CurseForge App** (search for **QuiverMaster**), or download the latest release `.zip` and extract the `QuiverMaster` folder into your `Interface\AddOns\` directory.
2. Restart World of Warcraft or type `/reload`.
