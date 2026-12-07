# Odin Language & Stdlib Updates for `bifrost`

**Source:** `odin_features_for_repos.md` (2026-11-30)  
**Local compiler:** `dev-2026-12-nightly` (`709b1cf`)  
**Target Odin version:** `dev-2026-12+`

## Active `dev-2026-12` Compiler Diagnostics (Observed)
- **`runtime.Type_Info.variant` pointer cases (deprecation warning):**
  - `deps/xitdb/xitdb/dsl.odin:1676,1771,1919`: still emits value-case deprecation warnings on `xitdb` `v2.2.3` (requires upstream `xitdb` fix).
- **Flow-based stack escape analysis (`#7802`):**
  - `examples/xitdb_inspector/main.odin:49` and `examples/csv_workbench/main.odin:622` (`actor.scheduler_init(&sched, ...)` storing into `_tls_active_sched`).

## Breaking-Change Watch (`dev-2026-10` → `dev-2026-12+`)
- `core:fmt` (`#7724`, `#7904`): Width specifiers pad with spaces by default unless `0` is given; width counts runes rather than bytes.
- `core:strconv` (`#7616`): `strconv.parse_int` no longer reports `ok = true` on integer overflow.

## Applicable Updates

### `dev-2026-11`
- **`core:odin/parser` error recovery + `-export-semantics:<json|cbor>` (`#7848`, `#7871`, `#7876`)**: Improves AST/parser tooling resilience over partially edited files and exposes resolved compiler semantics directly.

### `dev-2026-12`
- **Allocator-free `hodgepodge_sort` (`#8618`)**: In `bifrost/csv_grid.odin`, `slice.sort_by` uses `hodgepodge_sort` and automatically dispatches to `sort_by_constant` for constant comparators (`csv_sort_less_asc` / `csv_sort_less_desc`) when built with `-o:speed` or `-o:aggressive` (`ODIN_OPTIMIZATION_MODE >= .Speed`).
