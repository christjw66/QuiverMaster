# QuiverMaster

**QuiverMaster** is a lightweight, zero-dependency ammo management addon for **World of Warcraft Classic** Hunters. It keeps your best ammo equipped, organizes your quiver automatically, restocks at vendors, and gives you a clean on-screen HUD tracking remaining rounds and estimated combat time left.

## Features

* **Auto-Equip Best Ammo:** Automatically equips the highest item-level usable arrows or bullets in your bags (safely respecting combat lockdowns and swapping immediately if your active stack runs out).
* **Auto-Shuffle Overflow into Quiver:** Consolidates partial stacks of identical ammo and moves loose stacks from general bags into open quiver/ammo pouch slots.
* **Smart Vendor Auto-Restock:** Automatically tops off your quiver when opening a merchant—while skipping restocks if you are carrying higher-level Auction House or crafted ammo so your gold and bag space stay safe.
* **Ammo & Time-Left HUD:** Displays total remaining ammo, quiver vs. main-bag breakdown on hover, and estimated combat time left based on your live shots-per-minute rate.
* **Customizable Warnings:** Configurable Reminder, Low Ammo, and Critical Ammo alerts with audio cues.
* **In-Game Options Panel:** Full settings menu under **Options -> AddOns -> QuiverMaster** (or `/qm`) with toggles for every feature, a live **HUD Scale** slider, and threshold sliders.

## Installation

1. Install via the **CurseForge App** by searching for **QuiverMaster**, or download the latest release zip from the CurseForge project page.
2. Extract the `QuiverMaster` folder into your WoW Classic `Interface\AddOns\` directory.
3. Restart WoW or type `/reload` in-game.

## Slash Commands

* `/qm` or `/qm options` — Open the QuiverMaster settings panel
* `/qm lock` — Lock or unlock the HUD position
* `/qm hud` — Show or hide the HUD
* `/qm equip` — Toggle auto-equipping best ammo
* `/qm shuffle` — Toggle auto-shuffling ammo into your quiver
* `/qm restock` — Toggle automatic vendor restocking
* `/qm reset` — Reset the HUD to its default screen position
