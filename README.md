# AltTab

An account-wide alt manager built specifically for **World of Warcraft Forever** (`Interface: 16001`) in a single lightweight, self-contained addon with zero external dependencies and real-time event-driven updates.

## Highlights

- **Zero-Burden Real-Time Sync:** Automatically updates inventory, bank, keyring, equipment, gold, rested XP, professions, recipes, cooldowns, currencies, talents, quests, lockouts, and `/played` (silently, with no chat spam) as you play.
- **Dual UI Themes:** Ships with a **Blizzard Default** theme (native WoW portrait frame, metallic borders, crimson & gold accents) and a **Modern Dark** theme (obsidian charcoal & emerald), switchable under **Settings**.
- **Smart Faction & Ruleset Scoping:** Automatically scopes views and tooltips to your active character's faction and ruleset (e.g., `Alliance · RP`, `Horde · RP`), with a one-click **Header Switcher Pill** to inspect your other factions, rulesets, or `All Characters` anytime.

## Pages & Features

- **Overview**
  - **Summary:** Sortable character table with class-colored names, decimal level progress (e.g., `26.2`), average item level, live + offline Rested XP % (accounting for Legacy Talent rested bonuses), gold, location, and last seen status.
  - **Bags & Bank:** Per-slot bag and Forever `48`-slot default bank + extra bank bag breakdown (e.g., `20/12/12/12/12/6` and `48/12/12/0/0/0/0`) alongside free/total capacity.
  - **Professions:** Icon-aligned primary and secondary skills (including **First Aid**) color-coded by progression tier (`0–74` grey, `75–149` red, `150–224` orange, `225–299` yellow, `300` green).
  - **Currencies:** Account-wide currency matrix with icon headers, native currency tooltips, and totals.
  - **Activity:** Mail count, active quests, raid/dungeon lockouts, played time, and guild at a glance.
  - **Cooldowns:** Unified tracker for tradeskill cooldowns and multi-day profession items (Salt Shaker, Snowmaster 9000).
  - **Alerts:** Actionable warnings for expiring mail, unspent Class & Legacy talent points, ready profession cooldowns, nearly full bags, and capped rested XP.
- **Characters**
  - **Bags, Bank & Keyring:** Visual item grids with `Shift-Click` chat/AH linking and `Ctrl-Click` Dressing Room preview.
  - **Weapons:** Weapon skill progress with **untrained** class weapons highlighted at the top alongside their faction-specific capital Weapon Master city & NPC.
  - **Talents & Legacy Talents:** Invested Class Talent trees and WoW Forever Legacy Talent perks with rank-accurate descriptions.
  - **Milestones:** Per-character progression checklist covering **Riding (`60%` / `100%`)**, **Bag, Reagent Bag & Bank Slot unlocks**, **Artisan (`300`) profession caps**, **Onyxia's Lair attunement**, and **11 Classic & Forever dungeon keys, mallets & scepters**.
  - **Quests & Mailbox:** Active quest log and inbox list with attachment hover tooltips and `Shift-Click` item linking.
- **Equipment:** 19-slot cross-alt gear comparison matrix with quality borders, item level badges, and modified-click item linking/preview.
- **Reputations:** Cross-alt faction standing matrix with hover progress tooltips.
- **Milestones:** Cross-alt completionist matrix tracking 22 milestones across all characters (Level 60, Riding, Bag/Reagent/Bank slots, Profession 300 caps, Onyxia attunement, and Dungeon Keys) with green/amber/dark cells and click-to-inspect drill-down.
- **Lockouts:** Active raid and dungeon lockouts with boss progress and reset timers.
- **Search:** Instant item search across **Bags, Bank, Keyring, Equipped gear, and Mail** with rarity filters and click-to-inspect.
- **Settings:** Switch themes (`Blizzard Default` / `Modern Dark`), show or hide the minimap icon, toggle item/recipe tooltips, or reset window position & size.

## Cross-Alt Item & Recipe Tooltips

- **Item Counts:** Hovering any item displays quantities across your same-faction/ruleset characters (`Bags`, `Bank`, `Keyring`, `Equipped`, `Mail`, and `Total Owned`).
- **Recipe Learning Status:** Hovering any recipe, pattern, plans, schematic, formula, or manual lists which of your other alts **Can Learn Now** (with current skill) and **Can Learn Later** (`current/required` skill), automatically hiding alts who already know it.

## Controls, Keybindings & Slash Commands

- **Native Keybindings:** Bind **Toggle AltTab Window** and **Open AltTab Item Search** under **Options → Keybindings → AddOns → AltTab**.
- **Remove Old Alts:** `Right-Click` any offline character on the **Overview** table or **Characters** bar to remove them from saved data.
- **Slash Commands:**
  - `/alttab` or `/at` — Toggle the AltTab window
  - `/at search <query>` — Open directly to Item Search
  - `/at minimap` — Show or hide the minimap button
  - `/at scan` — Force a manual scan of the current character

## Installation

Install via the **CurseForge App** (search **AltTab**), or manually:
1. Place the `AltTab` folder inside `World of Warcraft\_forever_\Interface\AddOns\`.
2. Enable **AltTab** in the AddOns menu and log briefly onto each alt (visiting your banker, mailbox, and profession windows once) to populate their offline data.

## License

MIT — see [LICENSE](LICENSE).
