# QuiverMaster

All-in-one Hunter ammo & quiver manager for **WoW Forever** and **Classic**, featuring Boss/Trash quick-swap, exact-round vendor restocking, quiver auto-sorting, and a live ammo & combat time-left HUD.

---

### Quick Features
- **Live Ammo & Combat Time-Left HUD:** Tracks equipped and backup ammo counts separately, estimates combat burn rate in minutes remaining, and supports 6 built-in themes plus a live Custom Style builder.
- **Boss / Trash Quick-Swap & Upward Alert:** Alerts you when targeting Raid or 5-Man Dungeon bosses with lesser ammo equipped and lets you swap via HUD click, Action Bar macro button, or keybind.
- **Exact-Round Vendor Auto-Restock:** Automatically detects your equipped ranged weapon (**Arrows** for Bows/Crossbows, **Bullets** for Guns) and buys the exact rounds needed to top off partial and empty stacks.
- **Live Restock Preview & Gold Reserve:** Shows your current vendor ammo count, exact net rounds to buy (`+X to buy`), and grand total with backup ammo right inside the options panel while protecting your gold reserve.
- **Quiver Overflow Auto-Sorting:** Automatically merges partial stacks and moves ammo from general bags into open quiver or ammo pouch slots.
- **Three-Tier Customizable Ammo Alerts:** Configurable **Ammo Reminder**, **Low Ammo**, and **Critical Ammo** thresholds (set any slider to 0 to disable) with per-tier **Chat**, **Center-Screen**, and **Sound** dropdown controls plus live **Test** buttons.
- **Minimap & Addon Drawer Icon:** Native minimap button (also detected by UI drawers like ElvUI and EllesmereUI) for one-click settings access or right-click ammo swapping.

---

### Feature Descriptions

#### Live Ammo HUD & Theme Customization
- **Separate Equipped & Backup Readout:** Displays your currently loaded ammo count alongside your reserve ammo count with inline icons, color-coded by your warning thresholds.
- **Combat Burn-Rate Estimator:** Measures shots fired during combat to calculate your average rounds per minute and display live estimated combat time remaining.
- **6 Built-In Themes + Custom Style Builder:** Choose between **Classic**, **Black Modern**, **Slate**, **Hunter Green**, **Quiver Leather**, and **Borderless**, or customize background RGBA, border toggle/color, border style (Solid, Double, Tooltip, Gold Trim), and border thickness (1px–3px).

#### Boss / Trash Quick-Swap & Upward HUD Alert
- **Boss Lesser-Ammo Alert:** Detects Raid bosses and level-appropriate 5-Man Dungeon bosses when you are carrying higher item-level ammo in your bags and pops an upward alert banner above the HUD.
- **Action Bar Draggable Swap Button & Keybind:** Click the HUD swap icon, drag it onto any Action Bar slot to create a self-updating `/qm swap` macro, or bind a key under **Options -> Key Bindings -> QuiverMaster**.

#### Exact-Round Vendor Auto-Restock & Overflow Buffers
- **Equipped Ranged Weapon Matching:** Automatically buys **Arrows** when a Bow or Crossbow is equipped and **Bullets** when a Gun is equipped, selecting the highest usable vendor tier while skipping restocks if you are carrying higher-level crafted or Auction House ammo.
- **Dynamic Quiver Cap & Overflow Sliders:** Scales automatically to your equipped quiver or ammo pouch slots, supports 0–10 overflow bag stacks, and displays a live summary of your current vendor count and exact `+X to buy` rounds before you visit a merchant.
- **Reputation-Aware Gold Reserve:** Protects 0–5g in your bags so vendor restocking never leaves you without travel or repair money.
- **Automatic Quiver Sorting:** Consolidates partial stacks and shifts ammo from general bags into open quiver slots whenever bags update or combat ends.

#### Three-Tier Customizable Ammo Alerts
- **Independent Threshold Sliders (0 = Off):** Set custom round thresholds for **Ammo Reminder**, **Low Ammo Warning**, and **Critical Ammo Warning**, or slide any tier to `0 (Off)` to disable it completely.
- **Per-Tier Chat, Center-Screen & Sound Controls:** Independently toggle **Chat** messages and **Center-Screen** raid-style banners for each tier, pick from 9 built-in combat alert sounds (**Raid Warning**, **Battle Horn**, **Ready Check**, **Alarm Clock**, **Timer Bell**, **Minimap Ping**, **PvP Chime**, **Auction Bell**, or **None**) via a popup selector, and preview any tier instantly with its **Test** button.

---

### Slash Commands
- `/qm` or `/quivermaster` — Open the QuiverMaster options panel
- `/qm themes` — Open HUD Themes & Custom Style Builder
- `/qm swap` — Quick-swap between usable ammo types in your bags
- `/qm bossalert` — Toggle Boss lesser-ammo HUD alert
- `/qm equip` — Toggle Better Ammo HUD Alert
- `/qm shuffle` — Toggle automatic quiver overflow sorting
- `/qm restock` — Toggle vendor auto-restock
- `/qm hud` — Show or hide the ammo HUD
- `/qm lock` — Lock or unlock the ammo HUD position
- `/qm reset` — Reset the ammo HUD position to screen center

---

### Installation
1. Download and extract the `QuiverMaster` folder into `World of Warcraft/_classic_era_/Interface/AddOns/` (or your WoW client's `Interface/AddOns/` directory).
2. Restart World of Warcraft or type `/reload`.
