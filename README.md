# QuiverMaster

**QuiverMaster** is a lightweight, zero-dependency ammo management addon for **World of Warcraft Classic** Hunters. It keeps your best ammo equipped, organizes your quiver automatically, restocks exact rounds at vendors, and gives you a clean on-screen HUD tracking remaining ammo and estimated combat time left.

## Features

* **Auto-Equip Best Ammo:** Automatically equips the highest item-level usable arrows or bullets in your bags (safely respecting combat lockdowns and swapping immediately if your active stack runs out).
* **Auto-Shuffle Overflow into Quiver:** Consolidates partial stacks of identical ammo and moves loose stacks from general bags into open quiver or ammo pouch slots.
* **Smart Exact-Round Vendor Auto-Restock:** Automatically buys the exact rounds needed to top off partial and empty stacks when opening a merchant—while skipping restocks if you are carrying higher-level Auction House or crafted ammo so your gold and bag space stay safe.
* **Dynamic Quiver Cap & Overflow Buffer Sliders:** Set a **Vendor Restock Cap** that automatically scales to your equipped quiver's slot count (or cap at a smaller backup stack count if you run AH/crafted ammo for bosses), plus an **Overflow Vendor Restock** slider (`0`–`10` extra stacks) to store buffer stacks in general bags.
* **Gold-Aware Restocking & Gold Reserve Slider:** Reads the vendor's actual reputation-discounted price so low-gold characters never hit insufficient-funds errors, and includes a **Vendor Restock Gold Reserve** slider (`0`–`5g`) to protect gold for repairs, flight paths, and skill training.
* **Ammo & Time-Left HUD:** Displays total remaining ammo, quiver vs. main-bag breakdown on hover, and estimated combat time left based on your live shots-per-minute rate.
* **Customizable Warnings:** Configurable Reminder, Low Ammo, and Critical Ammo alerts with audio cues.
* **In-Game Options Panel:** Full settings menu under **Options -> AddOns -> QuiverMaster** (or `/qm`) with toggles for every feature, live sliders, and a **HUD Scale** slider.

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
