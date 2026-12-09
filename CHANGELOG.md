## v1.0.1

### New & Improved
- **Major Memory Footprint Reduction:** Deduplicated Legacy Talents, Class Talents, currencies, and plain container item metadata into a shared account catalog with automatic lossless migration on load, cutting multi-alt memory usage by up to 75–80%.
- **Version & Performance Diagnostics Badge:** Added a compact version indicator above `Settings` in the left sidebar with a hover diagnostics popup showing live memory usage, native `C_AddOnProfiler` CPU frame metrics, saved character count, and click-to-refresh garbage collection.
