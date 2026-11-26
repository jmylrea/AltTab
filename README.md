# AltTab

A modern, dark-themed alt manager for **World of Warcraft Forever** (`Interface: 16001`), built from scratch in a single self-contained addon folder with zero external dependencies.

## Features

- **Overview**
  - **Summary**: Sortable character list with class-colored names, decimal level progress (e.g., `24.6`), average item level, live + offline Rested XP % (automatically accounting for Legacy Talent rested XP bonuses), gold, zone, and last seen time.
  - **Bags & Bank**: Per-slot bag and bank size breakdown (e.g., `16/10/10/8/6` and `28/12/10/...`) plus free/total capacity.
  - **Professions & Cooldowns**: Primary and secondary profession ranks plus a unified **Cooldowns** view tracking tradeskill and item cooldowns (including Salt Shaker & Snowmaster 9000).
  - **Activity & Alerts**: Actionable alerts for expiring mail, unspent Class & Legacy talent points, ready profession cooldowns, full bags, and rested XP status.
- **Characters**: Inspect any character's Bags & Bank, Class Talents, Legacy Talents, Quest Log, and Mailbox.
- **Equipment**: 19-slot cross-alt equipment grid with quality borders, item level badges, live uncached item refresh, Shift-click linking, and Ctrl-click dressing room.
- **Reputations**: Color-coded cross-alt faction standing matrix with hover progress tooltips.
- **Lockouts**: Per-character raid and dungeon lockouts with boss progress and reset countdowns.
- **Search**: Instant cross-alt item search across Bags, Bank, Equipped gear, and Mailbox with quality filters.
- **Cross-Alt Tooltips**: Shows item counts across all characters (`Bags`, `Bank`, `Equipped`, `Mail`, and `Total Owned`) directly in item tooltips.

## Slash Commands

- `/alttab` or `/at` — Toggle the AltTab window
- `/alttab scan` — Rescan the current character
- `/alttab search <term>` — Open directly to Search with a query

## Installation

1. Copy the `AltTab` folder into `World of Warcraft\_forever_\Interface\AddOns\`.
2. Restart WoW (or exit to character select) and enable **AltTab** in the AddOns list.
3. Log briefly onto each alt (and visit a banker/mailbox once) to populate their offline data.

## License

MIT — see [LICENSE](LICENSE).
