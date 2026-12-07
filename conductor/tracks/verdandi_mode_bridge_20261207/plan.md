# Implementation Plan: Generic `verdandi` HFSM Mode Bridge & Optional UI Mode Router

## Phase 1: Submodule, Collection & CI Wiring
- [ ] Task: Add `verdandi` as a pinned git submodule at `deps/verdandi`
- [ ] Task: Wire `-collection:verdandi=./deps/verdandi/verdandi` in `ols.json`, `.github/workflows/ci.yml` (`ODIN_COLLECTIONS`), `bifrost/codegen/codegen_test.odin`, `README.md`, and `usage_rules.md`
- [ ] Task: Verify `odin check bifrost` resolves `import verdandi "verdandi:."` cleanly

## Phase 2: Generic `verdandi` Bridge (`bifrost/verdandi_bridge.odin`) & Status Bar Hooks
- [ ] Task: Add fixed-capacity mode badge fields (`mode_badge_buf`, `mode_badge_len`, colors) to `Input_State` (`bifrost/input.odin`) and render them in `bifrost/status_bars.odin` (`build_key_hints_paint`) below active transient badges (`[CHORD]`, `[COUNT]`, `[RESIZE]`, `[EDIT]`)
- [ ] Task: Implement `bifrost/verdandi_bridge.odin` with polymorphic zero-alloc helpers:
  - `Verdandi_Action_Binding($Event_ID)` & `Verdandi_State_Action_Rule($State_ID)`
  - `dispatch_verdandi_triggered_action`
  - `sync_verdandi_availability` (backed by `verdandi.available_events`)
  - `sync_verdandi_state_actions` (backed by `verdandi.is_in_state`)
  - `sync_verdandi_mode_badge` (backed by `verdandi.active_path` + `label`/`state_name`)
  - Name-based persistence helpers wrapping `verdandi.snapshot_names` / `verdandi.hydrate_by_name`
- [ ] Task: Write unit tests (`bifrost/verdandi_bridge_test.odin`) using a custom app HFSM verifying action availability filtering, Vim/Helix/Emacs hint-bar parity, `editing_id != 0` preservation for in-pane editors, `snapshot_names`/`hydrate_by_name`, and 0 memory leaks

## Phase 3: Optional `Default_UI_Mode_Router` Preset (`bifrost/mode_router.odin`) & Coordinator Integration
- [ ] Task: Implement `bifrost/mode_router.odin` with `UI_Mode_State` (`Normal(Navigating | Pane_Resize)`, `Overlay(Filter_Input | Command_Palette | Modal)`), `UI_Mode_Event`, `Default_UI_Mode_Router`, `default_mode_router_init`, and `default_mode_router_destroy`
- [ ] Task: Write unit tests (`bifrost/mode_router_test.odin`) verifying the full transition matrix, bubbling `.Dismiss`, `Overlay -> Normal` `(H*)` deep history restoration, `verdandi.validate(&def)` returning 0 diagnostics, zero runtime allocations, and 0 memory leaks
- [ ] Task: Wire opt-in `mode_router` field and `ui_coordinator_enable_default_mode_router` onto `UI_Coordinator_State` (`bifrost/ui_coordinator.odin`) with cleanup in `ui_coordinator_destroy` and post-`resolve_input` reconciliation for command palette self-close, splitter resize blur, and filter focus blur

## Phase 4: End-to-End Verification & Docs
- [ ] Task: Add ATDD or coordinator integration tests verifying palette toggle, modal dismissal `(H*)` restoration, mouse-blur reconciliation, and orthogonal `pinned_moment` preservation across `Overlay`/`Pane_Resize` transitions
- [ ] Task: Run full verification gates (`odin check`, `odin test bifrost`, `odin test bifrost/codegen`, `odin test tests`, `--atdd`, `--lint-temp`, and headless `examples/` including `heimdall_inspector` and `xitdb_explorer`)
- [ ] Task: Document `verdandi_bridge.odin` and `Default_UI_Mode_Router` in `usage_rules.md` and `docs/NAVIGATION_AND_DSL_GUIDE.md`
