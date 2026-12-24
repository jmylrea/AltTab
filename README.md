# AltTab

An account-wide alt manager built specifically for **World of Warcraft Forever** (`Interface: 16001`) in a single lightweight, self-contained addon with zero required dependencies and real-time event-driven updates.

## Highlights

- **Zero-Burden Real-Time Sync:** Automatically tracks inventory, bank, keyring, 19-slot equipment & durability, gold & session `+/-` profit, rested XP, active & Chronobooned **World Buffs**, Hearthstone bind & cooldown, professions, skill-up recipes & reagents, cooldowns, currencies, talents, quests, lockouts, in-transit mail, posted auctions, and `/played` (silently, with no chat spam) as you play.
- **Dual UI Themes & Flexible Display Controls:** Ships with a **Blizzard Default** theme (native WoW portrait frame, metallic borders, crimson & gold accents) and a **Modern Dark** theme (obsidian charcoal & emerald), plus **Window Scale (`70%–125%`)**, **Window Opacity (`35%–100%`)**, **Fade While Moving**, **Auto-Close in Combat**, and compact **`760×460` side-by-side resizing** for 1080p, laptop, and ultrawide screens alike.
- **DataBar (`LibDataBroker-1.1`) & Rich Minimap Launcher:** Works out of the box as a **Broker Plugin** on **EllesmereUI DataBars**, Titan Panel, Bazooka, ChocolateBar, and ElvUI DataTexts (with 5 selectable inline text formats), paired with a rich summary tooltip, session gold tracker, and an optional color-coded **Minimap Alert Badge** dot.
- **Smart Faction & Ruleset Scoping:** Automatically scopes views and tooltips to your active character's faction and ruleset (e.g., `Alliance · RP`, `Horde · Normal`), with a one-click **Header Switcher Pill** to inspect your other factions, rulesets, or `All Characters` anytime.
- **Seamless Mailbox Logistics:** Adds a compact **`Alts v`** recipient dropdown inside WoW's Send Mail `"To:"` box (showing each alt's professions and free bag slots) and records packages sent to your own alts into their mailbox inventory immediately on send.

## Pages & Features

- **Overview**
  - **Summary:** Persisted sortable character table with class-colored names, decimal level progress (e.g., `34.6`), average item level, color-coded gear **Durability %**, live + offline **Rested XP %** (accounting for Legacy Talent rested bonuses), active & Chronobooned **World Buffs** (icons + shortest remaining timer, pausing offline and ticking live online), gold, current location, **Hearthstone** bind location & cooldown, and last seen status.
  - **Bags & Bank:** Per-slot bag and Forever `48`-slot default bank + extra bank bag breakdown alongside color-tiered free/total capacity.
  - **Professions:** Icon-aligned primary and secondary skills (including **First Aid**, **Cooking**, and **Fishing**) color-coded by progression tier (`0–74` grey, `75–149` red, `150–224` orange, `225–299` yellow, `300` green). Hovering any profession cell reveals **learned Orange / Yellow / Green skill-up recipes**, required reagents, cap warnings, and how many crafts are available on that alt vs across your other alts.
  - **Currencies:** Account-wide currency matrix with icon headers, native currency tooltips, and account totals.
  - **Activity:** Mail count, active posted **Auctions**, quests, non-expired raid/dungeon lockouts, played time, and guild at a glance.
  - **Cooldowns:** Unified tracker for tradeskill cooldowns and multi-day profession items (Salt Shaker, Snowmaster 9000) with PC-reboot timer wraparound protection.
  - **Alerts:** Prioritized warnings for expiring mail, broken or low-durability gear (`[REPAIR]`), unspent Class & Legacy talent points, ready profession cooldowns, nearly full bags, and capped rested XP.
- **Characters**
  - **Bags, Bank & Keyring:** Visual item grids with `Shift-Click` chat/AH linking and `Ctrl-Click` Dressing Room preview.
  - **Weapons:** Weapon skill progress with **untrained** class weapons highlighted at the top alongside their faction-specific capital Weapon Master city & NPC.
  - **Talents & Legacy Talents:** Invested Class Talent trees and WoW Forever Legacy Talent perks with rank-accurate descriptions.
  - **Milestones:** Per-character progression checklist covering **Riding (`60%` / `100%`)**, **Bag, Reagent Bag & Bank Slot unlocks**, **Artisan (`300`) profession caps**, **Onyxia's Lair attunement**, and **11 Classic & Forever dungeon keys, mallets & scepters**.
  - **Quests, Mailbox & Auctions:** Active quest log, inbox list (including `[In Transit]` alt-sent packages, attachment tooltips, and expiry timers), and active posted Auction House listings with automatic mailbox expiry/sale reconciliation.
- **Equipment:** 19-slot cross-alt gear comparison matrix with quality borders, item level badges, broken-item (`!`) highlights, and saved per-slot `cur / max` durability tooltips.
- **Reputations:** Cross-alt faction standing matrix with synced horizontal scrolling and hover progress tooltips.
- **Milestones:** Cross-alt completionist matrix tracking 22 milestones across all characters with 5-tier progression color coding and click-to-inspect drill-down.
- **Lockouts:** Active raid and dungeon lockouts with clickable character headers, boss progress, and reset timers.
- **Search:** Live search-as-you-type across **Bags, Bank, Keyring, Equipped gear, Mail, and Posted Auctions** with rarity filters and one-click drill-down.
- **Settings:** Switch themes (`Blizzard Default` / `Modern Dark`), adjust **Window Scale** (`70%–125%`) and **Window Opacity** (`35%–100%`), pick your **DataBar / Broker Text** format, toggle the minimap icon, minimap alert badge, mailbox `"Alts"` picker, item/recipe tooltips, skill-up material tooltips, **Fade While Moving**, and **Auto-Close in Combat**, or reset window layout.

## Cross-Alt Item, Recipe & Material Tooltips

- **Complete Account Item Counts:** Hovering any item displays quantities across your same-faction/ruleset characters (`Bags`, `Bank`, `Keyring`, `Equipped`, `Mail`, `AH`, and `Total Owned`).
- **Skill-Up Material Lookup:** Hovering cloth, ore, bars, herbs, leather, and other crafting materials shows **`Skill-Up Material For`**, listing which alts (`< 300` skill) gain Orange/Yellow skill-ups from that material, their current rank (and `[Capped]` warnings), and required quantity per craft (including raw cloth-to-bolt Tailoring equivalence, while filtering out common vendor threads/vials/spices).
- **Recipe Learning Status:** Hovering any recipe, pattern, plans, schematic, formula, or manual lists which of your other alts **Can Learn Now** and **Can Learn Later** (`current/required` skill), automatically hiding alts who already know it.

## Controls, Shortcuts & Slash Commands

- **Minimap & DataBar Click Shortcuts:**
  - `Left-Click` — Toggle AltTab window
  - `Right-Click` — Open directly to `Overview → Alerts` (`Right-Drag` moves the minimap icon)
  - `Middle-Click` *(or `Shift + Left-Click`)* — Open directly to **Item Search** with the search input focused
  - `Ctrl + Right-Click` — Open **Settings**
  - `Alt + Left-Click` — Reset the session gold counter
- **Native Keybindings:** Bind **Toggle AltTab Window** and **Open AltTab Item Search** under **Options → Keybindings → AddOns → AltTab**.
- **Remove Old Alts:** `Right-Click` any offline character on the **Overview** table or **Characters** selector bar to remove them from saved data.
- **Slash Commands:**
  - `/alttab` or `/at` — Toggle the AltTab window
  - `/at search <query>` — Open directly to Item Search
  - `/at minimap` — Show or hide the minimap button
  - `/at scan` — Force a manual scan of the current character

## Installation

Install via the **CurseForge App** (search **AltTab**), or manually:
1. Place the `AltTab` folder inside `World of Warcraft\_forever_\Interface\AddOns\`.
2. Enable **AltTab** in the AddOns menu and log briefly onto each alt (visiting your banker, mailbox, Auction House, and profession windows once) to populate their offline data.

## License

MIT — see [LICENSE](LICENSE).
