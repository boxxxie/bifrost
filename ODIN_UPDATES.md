# Odin Language & Stdlib Updates for `bifrost`

**Source:** `odin_features_for_repos.md` (2026-11-30)  
**Local compiler:** `dev-2026-12-nightly` (`709b1cf`)  
**Target Odin versions:** `dev-2026-11` / `dev-2026-12`

## Active `dev-2026-12` Compiler Diagnostics (Observed)
- **`deps/heimdall/heimdall/schema_gen.odin:66-76` (compile error):** `#soa` fixed-array field accesses now type as `[]T` rather than `[^]T`, causing 11 assignment/cast errors in `deps/heimdall` v0.1.0. Requires updating `deps/heimdall`.
- **`runtime.Type_Info.variant` pointer cases (deprecation warning):**
  - `bifrost/keymap.odin:1320`: update `case reflect.Type_Info_Enum:` → `case ^reflect.Type_Info_Enum:`.
  - `deps/xitdb/xitdb/dsl.odin:1676,1771,1919`: same value-case deprecation warnings (check newer `xitdb` submodule bump).
- **Flow-based stack escape analysis (`#7802`):** `tests/spec_chart.odin:59` and `:205` emit stack-escape warnings on `bifrost.ui_chart(...)` compound literal configs (will fail under `-warnings-as-errors`).

## Breaking-Change Watch (`dev-2026-10` → `dev-2026-11+`)
- `core:fmt` (`#7724`, `#7904`): Width specifiers pad with spaces by default unless `0` is given; width counts runes rather than bytes.
- `core:strconv` (`#7616`): `strconv.parse_int` no longer reports `ok = true` on integer overflow.

## Applicable Updates

### `dev-2026-11`
- **`core:odin/parser` error recovery + `-export-semantics:<json|cbor>` (`#7848`, `#7871`, `#7876`)**: Improves AST/parser tooling resilience over partially edited files and exposes resolved compiler semantics directly.

### `dev-2026-12`
- **Allocator-free `hodgepodge_sort` (`#8618`)**: In `bifrost/csv_grid.odin`, constant-comparator specialization (`-o:speed`) + Powersort/drop-merge directly accelerates already-mostly-sorted CSV columns with zero heap allocations and guaranteed stability.
- **`map_entry` pointer stability (`#8643`)**: Low exposure in `bifrost` (31 `map[` references across `bifrost/`, `tests/`, and `examples/`; single `delete_key` call at `bifrost/input.odin:813`).
