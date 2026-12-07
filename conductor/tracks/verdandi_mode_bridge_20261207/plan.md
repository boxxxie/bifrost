# Implementation Plan: Generic `verdandi` HFSM Mode Bridge & Optional UI Mode Router

## Phase 1: Submodule, Collection & CI Wiring
- [x] Task: Add `verdandi` as a pinned GitHub git submodule at `deps/verdandi` (`https://github.com/boxxxie/verdandi.git`)
- [x] Task: Wire `-collection:verdandi=./deps/verdandi/verdandi` in `ols.json`, `.github/workflows/ci.yml` (`ODIN_COLLECTIONS`), `.github/workflows/release.yml`, `bifrost/codegen/codegen_test.odin`, `README.md`, `usage_rules.md`, `docs/NAVIGATION_AND_DSL_GUIDE.md`, and `docs/widget/virtual_list_and_table.md`
- [x] Task: Verify `odin check bifrost` resolves `import verdandi "verdandi:."` cleanly

## Phase 2: Generic `verdandi` Bridge (`bifrost/verdandi_bridge.odin`), Palette Availability & Status Bar Hooks
- [x] Task: Add fixed-capacity mode badge fields (`mode_badge_buf`, `mode_badge_len`, `mode_badge_fg`, `mode_badge_bg`) to `Input_State` (`bifrost/input.odin`) and render raw badge text as `"[%s] "` in `bifrost/status_bars.odin` (`build_key_hints_paint`) below active transient badges (`[CHORD]`, `[COUNT]`/`[C-u]`/`[SUFFIX]`, `[RESIZE]`, `[EDIT]`)
- [x] Task: Update `bifrost/command_palette.odin` (`update_palette_matches` and `ui_command_palette`) to honor `resolve_spec_availability` (omit `.Hidden`, dim `.Disabled_Dimmed`, and refresh when `cp.dirty` is set)
- [x] Task: Implement `bifrost/verdandi_bridge.odin` with polymorphic zero-alloc helpers:
  - `Verdandi_Unavailable_Policy` (`.Hidden = 0`, `.Disabled_Dimmed`), `Verdandi_Action_Binding($Event_ID)`, and `Verdandi_State_Action_Rule($State_ID)`
  - `dispatch_verdandi_triggered_action` (with `hash_id(action_name)` fallback and `consume_on_handled`)
  - `sync_verdandi_availability` (backed by `verdandi.available_events` without clobbering `avail_proc`)
  - `sync_verdandi_state_actions` (backed by `verdandi.is_in_state`)
  - `sync_verdandi_mode_badge` (backed by `verdandi.active_path` + `label`/`state_name`, UTF-8-safe truncation)
  - `Verdandi_Persisted_State`, `save_verdandi_state_to_xitdb`, and `load_verdandi_state_from_xitdb` wrapping `verdandi.snapshot_names` / `verdandi.hydrate_by_name`
- [x] Task: Write unit tests (`bifrost/verdandi_bridge_test.odin`) using a custom app HFSM verifying action availability filtering (including `ui_command_palette` `.Hidden`/`.Disabled_Dimmed` and `avail_proc` precedence), Vim/Helix/Emacs hint-bar parity, `editing_id != 0` preservation for in-pane editors, `xitdb` `snapshot_names`/`hydrate_by_name` round-trips, and 0 memory leaks

## Phase 3: Optional `Default_UI_Mode_Router` Preset (`bifrost/mode_router.odin`) & Coordinator Integration
- [x] Task: Implement `bifrost/mode_router.odin` with `UI_Mode_State` (`Normal(Navigating | Pane_Resize)`, `Overlay(Filter_Input | Command_Palette | Modal)`), `UI_Mode_Event` (no `.None` sentinel), `UI_Mode_Ctx` (`resize_splitter_id`, `filter_widget_id`), `Default_UI_Mode_Router`, `default_mode_router_init`, `default_mode_router_rebind`, and `default_mode_router_destroy`
- [x] Task: Write unit tests (`bifrost/mode_router_test.odin`) verifying the full transition matrix, bubbling `.Dismiss`, `Overlay -> Normal` `(H*)` deep history restoration, `verdandi.validate(&def)` returning 0 diagnostics, zero runtime allocations, and 0 memory leaks
- [x] Task: Wire opt-in `mode_router: ^Default_UI_Mode_Router`, `ui_coordinator_enable_default_mode_router`, and `ui_coordinator_dispatch_mode` onto `UI_Coordinator_State` (`bifrost/ui_coordinator.odin`) with cleanup in `ui_coordinator_destroy`, `"palette.toggle"` interception before `update_command_palette`, palette-before-`ui_post_resolve_step` reconciliation, `Splitter_Submode.Resize` restoration on `(H*)` re-entry, `wants_focus_id`-safe filter reconciliation, and `Overlay.Modal` reconciliation
- [x] Task: Update `bifrost/workspace_persistence.odin` (`load_ui_workspace_db_coord`) to reset `coord.mode_router` to `Normal.Navigating` and clear `palette_open` / `palette.is_open` on workspace load

## Phase 4: End-to-End Verification & Docs
- [x] Task: Add ATDD or coordinator integration tests verifying `Ctrl+P` palette toggle & Modal blocking, Palette -> `"filter.focus"` transition, modal dismissal `(H*)` restoration of `Splitter_Submode.Resize`, mouse-blur / `Esc` filter reconciliation, `spawn_ui_coordinator` pointer stability, `load_ui_workspace_from_xitdb` reset, and orthogonal `pinned_moment` preservation across `Overlay`/`Pane_Resize` transitions
- [x] Task: Run full verification gates (`odin check`, `odin doc`, `odin test bifrost`, `odin test bifrost/codegen`, `odin test tests`, `--atdd`, `--lint-temp`, and all headless `examples/` including `heimdall_inspector` and `xitdb_explorer`)
- [x] Task: Document `verdandi_bridge.odin` and `Default_UI_Mode_Router` in `usage_rules.md` and `docs/NAVIGATION_AND_DSL_GUIDE.md`
