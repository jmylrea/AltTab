## v1.4.0

### New & Improved
- **FishTab Addon Integration:** Added a dedicated **FishTab** screen (only visible when **FishTab** is installed) with two sub-tabs:
  - **Alt Summary:** Compares Fishing skill, equipped/bagged fishing rod & lures, total catches, Open Water / Pool split, getaway miss %, zones fished, top catch, and last fished time across all alts.
  - **Where to Fish:** Account-wide fish ledger with `All` / `Open Water` / `Pools` filters, best recorded spots & catch rates, zone skill requirements (`min / no-miss`), and per-alt readiness tooltips.
- **Minimap Button Collector & Addon Compartment Support:** Automatically registers AltTab's minimap icon via `LibDBIcon-1.0` when available (preserving the alert badge dot and Settings toggle), registers with Blizzard's native **Addon Compartment**, and exposes `.icon` / `.dataObject` on the fallback minimap button for full compatibility with button-bag addons like **AllInOne**.
