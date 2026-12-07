# Specification: Generic `verdandi` HFSM Mode Bridge & Optional UI Mode Router

## 1. Overview
Introduce first-class, zero-allocation `package verdandi` (pinned GitHub submodule at `deps/verdandi` -> `https://github.com/boxxxie/verdandi.git`) Hierarchical Finite State Machine (HFSM) support in `package bifrost` using a two-layer architecture:

1. **Layer 1 — Generic `verdandi` Bridge (`bifrost/verdandi_bridge.odin`):** Polymorphic helpers parameterized on `$State_ID, $Event_ID, $Ctx, $Payload` so **any** Bifrost application (both synchronous Mode A immediate-mode loops and Mode B `UI_Coordinator_State` apps) can bring its own app-specific `verdandi.Machine` and connect it to `bifrost/keymap.odin` (`Action_Spec.availability`), `bifrost/command_palette.odin` (`ui_command_palette` availability filtering/dimming), `bifrost/status_bars.odin` (`ui_key_hint_bar`, `ui_which_key_overlay`), and `bifrost/workspace_persistence.odin` (`xitdb` persistence via `verdandi.snapshot_names` / `verdandi.hydrate_by_name`).
2. **Layer 2 — Optional Default Preset (`bifrost/mode_router.odin`):** A batteries-included, opt-in `Default_UI_Mode_Router` for `UI_Coordinator_State` (`bifrost/ui_coordinator.odin`) modeling standard TUI top-level interaction modes with `(H*)` deep history restoration, heap-owned `^Default_UI_Mode_Router` attachment (safe across `actor.spawn` value copies), and deterministic reconciliation with imperative widget state.

---

## 2. Architectural Invariants & Non-Goals

- **Preserve `inp.editing_id != 0` text-capture guards:** `bifrost/keymap.odin`, `bifrost/input.odin`, and `bifrost/status_bars.odin` MUST continue using `inp.editing_id != 0` to suppress printable single-key bindings inside text inputs (`ui_text_input`, `ui_text_area`, both in-pane and overlay). `verdandi` mode checks act as an **additive** action-availability layer (via `Action_Spec.availability`), never a replacement for `editing_id != 0`.
- **Keep `Input_State` non-generic:** `Input_State` MUST NOT become polymorphic over `$State_ID` / `$Event_ID`. Mode projections into `Input_State` use fixed inline buffers (zero heap allocations) and existing `Action_Spec.availability` slots.
- **Keep orthogonal timeline state orthogonal:** `UI_Coordinator_State.pinned_moment` (`LIVE` vs. `PINNED`) is data/timeline state, **not** mutually exclusive with `Navigating` or `Pane_Resize`. Because `verdandi` is single-active-leaf (no orthogonal regions), `pinned_moment` stays orthogonal on `UI_Coordinator_State` rather than being collapsed as a sibling state under `Normal`.
- **Preserve dynamic focus & byte parsers:** `bifrost/focus_scope.odin` (dynamic per-frame `u64` focus trees and `H`/`H*` scope memory) and `bifrost/ansi_parser.odin` remain completely intact.
- **Opt-in & backwards-compatible:** Existing Bifrost apps and tests MUST compile (with `-collection:verdandi=./deps/verdandi/verdandi`) and behave identically without enabling `Default_UI_Mode_Router`.

---

## 3. Functional Requirements

### Layer 1: Generic `verdandi` Bridge (`bifrost/verdandi_bridge.odin`)

- **FR-1 (Action ↔ Event Mapping & Trigger Dispatch):**
  - Define `Verdandi_Unavailable_Policy :: enum u8 { Hidden = 0, Disabled_Dimmed }` (so Odin's zero value is `.Hidden`, avoiding the `Action_Availability(0) == .Enabled` zero-value footgun).
  - Define `Verdandi_Action_Binding($Event_ID)` mapping a Bifrost `action_name: string` / optional pre-hashed `action_id: u64` (falling back to `hash_id(action_name)` when `action_id == 0`) to an `event: Event_ID` and `unavailable: Verdandi_Unavailable_Policy` (default `.Hidden`).
  - Provide `dispatch_verdandi_triggered_action(inp, m, ctx, bindings, payload = {}, consume_on_handled = true) -> (ev: Event_ID, status: verdandi.Dispatch_Status, matched: bool)` to route `inp.triggered_action_id` into `verdandi.dispatch` without `rawptr` callback fragility. When `consume_on_handled` is true and `status == .Handled`, clear `inp.triggered_action_id` and `inp.triggered_action_name` to prevent double-dispatch.

- **FR-2 (Keymap & Command Palette Availability Sync):**
  - Provide `sync_verdandi_availability(inp, m, ctx, bindings)` using `verdandi.available_events` (stack buffer `[len(Event_ID)]Event_ID`, zero heap allocations; payload-dependent guards are evaluated with zero `Payload{}`) to update bound `Action_Spec.availability` slots (`.Enabled` when dispatchable, otherwise `.Hidden` or `.Disabled_Dimmed` per `binding.unavailable`).
  - Provide `Verdandi_State_Action_Rule($State_ID)` (`action_name: string`, `action_id: u64`, `require_state: State_ID`, `forbid_state: State_ID`, `unavailable: Verdandi_Unavailable_Policy`) and `sync_verdandi_state_actions(inp, m, rules)` using `O(1)` `verdandi.is_in_state` so non-transition actions (e.g., background navigation or pane actions) can be gated by active state without affecting `Modal` bindings or in-pane `editing_id`.
  - **Availability Precedence & Limitations:** `sync_verdandi_*` mutates `spec.availability` directly without clobbering `spec.avail_proc` (custom `avail_proc` continues to take precedence inside `resolve_spec_availability`). Bindings created via raw `bind_key` / `bind_chord` (`spec_idx == 0`) have no `Action_Spec` and are not gated by `sync_verdandi_*`.
  - **Command Palette Availability Support (`bifrost/command_palette.odin`):** Update `update_palette_matches` and `ui_command_palette` to consult `resolve_spec_availability` for each command's `action_id`: omit `.Hidden` commands from matches, render `.Disabled_Dimmed` commands dimmed (and non-dispatchable), and allow `sync_verdandi_*` (or callers) to mark `cp.dirty = true` when availability changes so cached palette matches refresh immediately.
  - Because `keymap.odin`, `ui_key_hint_bar`, `ui_which_key_overlay`, and `ui_command_palette` all honor `Action_Spec.availability`, Vim/Helix/Emacs chords and labels remain single-source-of-truth in `keymap.odin`.

- **FR-3 (Zero-Alloc Mode Badge & Active Path Projection):**
  - Add fixed-capacity mode badge fields on `Input_State` (`mode_badge_buf: [64]u8`, `mode_badge_len: int`, `mode_badge_fg: Color`, `mode_badge_bg: Color`) rendered by `status_bars.odin` (`build_key_hints_paint`) when non-empty, taking precedence below active transient badges (`[CHORD]`, `[COUNT]`/`[C-u]`/`[SUFFIX]`, `[RESIZE]`, `[EDIT]`).
  - `mode_badge_buf` stores raw label text (e.g. `"Navigating"` or `"Normal / Navigating"`); `build_key_hints_paint` formats it as `"[%s] "` (consistent with `"[RESIZE] "` and `"[EDIT] "`), falling back to `cfg.mode_fg` / `cfg.mode_bg` when `inp.mode_badge_fg` / `inp.mode_badge_bg` are `.Default`.
  - Provide `sync_verdandi_mode_badge(inp, m, show_path = false)` reading `verdandi.active_path` and each state's `label` (falling back to `verdandi.state_name`) directly into `inp.mode_badge_buf` with zero heap allocations, UTF-8-safe truncation at 64 bytes, and clearing `inp.mode_badge_len = 0` if `m` is nil/uncompiled.

- **FR-4 (Refactor-Safe `xitdb` Persistence Helpers):**
  - Define `Verdandi_Persisted_State :: struct { active_state: string, history: []verdandi.History_Entry }`.
  - Provide `save_verdandi_state_to_xitdb(db, key, m)` and `load_verdandi_state_from_xitdb(db, key, m, def) -> (err: verdandi.Hydrate_Error, found: bool)` wrapping `verdandi.snapshot_names` / `verdandi.hydrate_by_name` and `xitdb.marshal` / `xitdb.unmarshal` (using `context.temp_allocator` safely since `hydrate_by_name` retains no string slices), so apps storing workspace state in `xitdb` can persist/restore active mode and history by enum name rather than raw ordinals.

### Layer 2: Optional Default UI Mode Router (`bifrost/mode_router.odin`)

- **FR-5 (Default Interaction Mode Hierarchy):**
  Model top-level TUI interaction modes with `UI_Mode_State` (`State_ID(0) = .None`, strict preorder enum ordering for `O(1)` LCA):
  - `Normal` (composite, initial = `.Navigating`)
    - `Navigating` (leaf, default mode)
    - `Pane_Resize` (leaf, keyboard splitter resize submode)
  - `Overlay` (composite, initial = `.Command_Palette`)
    - `Filter_Input` (leaf, search/filter input mode)
    - `Command_Palette` (leaf, floating command launcher)
    - `Modal` (leaf, modal dialog / detail inspector)

- **FR-6 (Concrete `UI_Mode_Event` Catalog & Transition Matrix):**
  Define `UI_Mode_Event` (`u8`) **without** a `.None` sentinel (so `verdandi.validate` reports 0 `.Unused_Event` diagnostics), with explicit, non-ambiguous transitions:

| Event | From | To | History | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `.Enter_Resize` | `Normal.Navigating` | `Normal.Pane_Resize` | `.None` | Enters keyboard splitter resize |
| `.Exit_Resize` | `Normal.Pane_Resize` | `Normal.Navigating` | `.None` | Exits splitter resize (`Enter`/`Esc` or mouse blur) |
| `.Open_Filter` | `Normal` (bubbles) | `Overlay.Filter_Input` | `.None` | Opens/focuses filter input |
| `.Open_Palette` | `Normal`, `Overlay.Filter_Input` | `Overlay.Command_Palette` | `.None` | Opens command palette (blocked from `Overlay.Modal`) |
| `.Open_Modal` | `Normal`, `Overlay.Command_Palette`, `Overlay.Filter_Input` | `Overlay.Modal` | `.None` | Opens modal dialog |
| `.Dismiss` | `Overlay` (bubbles) | `Normal` | `.Deep` `(H*)` | `Esc` / close restores exact prior `Normal` leaf (`Navigating` or `Pane_Resize`) |

  - Opening `Overlay.Command_Palette` from `Overlay.Modal` is intentionally disallowed (modal traps interaction until dismissed).
  - Dismissing an overlay (`Overlay -> Normal` with `history = .Deep`) restores `Pane_Resize` if the overlay was opened while resizing, or `Navigating` otherwise.

- **FR-7 (`Definition` Ownership, `actor.spawn` Safety & Zero-Leak Guarantee):**
  - `Default_UI_Mode_Router` embeds `def: verdandi.Definition(...)`, `machine: verdandi.Machine(...)`, `ctx: UI_Mode_Ctx` (including `resize_splitter_id: u64` and `filter_widget_id: string` defaulting to `"search_box"`), and `initialized: bool`.
  - Provide `default_mode_router_init(r: ^Default_UI_Mode_Router, allocator := context.allocator) -> bool`, `default_mode_router_rebind(r: ^Default_UI_Mode_Router)` (repairs `r.machine.def = &r.def` if moved), and `default_mode_router_destroy(r: ^Default_UI_Mode_Router)` (calls `verdandi.destroy_definition(&r.def)`).
  - On `UI_Coordinator_State`, store `mode_router: ^Default_UI_Mode_Router` (`nil` when disabled — zero struct bloat for opt-out coordinators, no separate `mode_router_enabled` bool, and completely safe across `spawn_ui_coordinator` / `actor.spawn` value copies).
  - Provide `ui_coordinator_enable_default_mode_router(coord, filter_widget_id = "search_box") -> bool` (idempotent; allocates and initializes `coord.mode_router`) and `ui_coordinator_dispatch_mode(coord, ev: UI_Mode_Event) -> verdandi.Dispatch_Status`. `ui_coordinator_destroy` automatically destroys and frees `coord.mode_router` when non-nil.

- **FR-8 (Source-of-Truth & Imperative Reconciliation Contract):**
  When `coord.mode_router != nil` on `UI_Coordinator_State`:
  - **Command Palette (Message & Keyboard Parity):**
    - `UI_Msg_Palette_Toggle{open = true}` dispatches `.Open_Palette`; `coord.palette_open` and `coord.palette.is_open` mirror `verdandi.is_in_state(&m, .Command_Palette)` — if `.Open_Palette` is `.Unhandled` (e.g. while in `Overlay.Modal`), the palette MUST remain closed and `wants_focus_id` MUST NOT be overwritten.
    - `UI_Msg_Palette_Toggle{open = false}` dispatches `.Dismiss` **only** if currently in `.Command_Palette` (never dismissing `.Modal` or `.Filter_Input`).
    - Keyboard `"palette.toggle"` (`Ctrl+P` / `M-x`): in `ui_coordinator_flush_frame`, intercept `"palette.toggle"` **before** `update_command_palette` and route through `mode_router` (`.Dismiss` if in `.Command_Palette`, `.Open_Palette` otherwise), so `Overlay.Modal` reliably blocks `Ctrl+P` despite `palette.toggle`'s `.Global_Always` raw binding.
    - Palette self-close reconciliation (Enter / click / Esc / backdrop): run **before** `ui_post_resolve_step` so selecting `"filter.focus"` from the Command Palette cleanly transitions `Command_Palette --(.Dismiss)--> Normal --(.Open_Filter)--> Filter_Input`.
  - **Splitter Resize & `(H*)` Restoration:**
    - When entering `Normal.Pane_Resize`, record the focused splitter hash in `ctx.resize_splitter_id`.
    - Because `focus_scope.odin`'s `set_focused_node` calls `cleanup_splitter_submode_on_blur` whenever an `Overlay` steals focus from a splitter, transitioning `Overlay --(.Dismiss)--> Normal.Pane_Resize` via `(H*)` MUST re-apply `Splitter_Submode.Resize` to `ctx.resize_splitter_id` (and request focus on `ctx.resize_splitter_id` if returning from inline `Filter_Input`) **before** blur reconciliation runs.
    - Post-`resolve_input` reconciliation: if in `Normal.Navigating` and the focused splitter has `Splitter_Submode.Resize`, dispatch `.Enter_Resize`; if in `Normal.Pane_Resize` (and not awaiting a pending `wants_focus_id` to `ctx.resize_splitter_id`) and focus blurred or exited `.Resize`, dispatch `.Exit_Resize`.
  - **Filter Input (`wants_focus_id` Safe):**
    - `filter.focus` dispatches `.Open_Filter` and sets `wants_focus_id = hash_id(filter_widget_id)`.
    - Post-`resolve_input` reconciliation runs after `wants_focus_id` has been resolved (skipping dismiss while `wants_focus_id == filter_hash`): if in `Normal` and `focused_id == filter_hash || editing_id == filter_hash` (e.g. mouse click or Tab into `search_box`), dispatch `.Open_Filter`; if in `Overlay.Filter_Input` and `focused_id != filter_hash && editing_id != filter_hash` (mouse blur or `Esc`), dispatch `.Dismiss`.
  - **Modal (`Overlay.Modal`):**
    - Apps may drive `Overlay.Modal` explicitly via `ui_coordinator_dispatch_mode(coord, .Open_Modal)` / `.Dismiss`.
    - Post-`resolve_input` reconciliation also auto-syncs non-palette capturing modals: if `inp.active_capture_id != 0 && inp.active_capture_id != hash_id(coord.palette.id)` record `modal_capture_id` and dispatch `.Open_Modal`; if in `.Modal` and `modal_capture_id != 0 && inp.active_capture_id == 0`, dispatch `.Dismiss`.
  - **Workspace Persistence (`bifrost/workspace_persistence.odin`):**
    - `load_ui_workspace_db_coord` MUST reset `coord.mode_router` (when non-nil) cleanly back to `Normal.Navigating` via `verdandi.init` (clearing ephemeral overlays/resize history) and sync `coord.palette_open = false` / `coord.palette.is_open = false`, while `pinned_moment` continues persisting orthogonally via `UI_Workspace_Snapshot.pinned_moment`.

- **FR-9 (Topology Validation):**
  - Unit tests MUST run `verdandi.validate(&r.def)` and assert `len(diags) == 0` (no unreachable states, non-final dead ends, shadowed rules, or unused events) with `defer delete(diags)`.

---

## 4. Acceptance Criteria
- `verdandi` is pinned as a git submodule at `deps/verdandi` (`https://github.com/boxxxie/verdandi.git`) and wired via `-collection:verdandi=./deps/verdandi/verdandi` in `ols.json`, `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `bifrost/codegen/codegen_test.odin`, `README.md`, `usage_rules.md`, `docs/NAVIGATION_AND_DSL_GUIDE.md`, and `docs/widget/virtual_list_and_table.md`.
- Generic bridge unit tests verify:
  - Custom app-defined `State`/`Event` enums drive `Action_Spec.availability` via `sync_verdandi_availability` and `sync_verdandi_state_actions` (including zero-value `.Hidden` default and `avail_proc` non-clobbering).
  - `ui_command_palette` omits `.Hidden` actions and dims `.Disabled_Dimmed` actions, refreshing when availability changes.
  - `dispatch_verdandi_triggered_action` routes triggered keymap actions into `verdandi.dispatch` and consumes `triggered_action_id` on `.Handled`.
  - `sync_verdandi_mode_badge` projects active mode labels into `ui_key_hint_bar` with 0 heap allocations, UTF-8-safe truncation, and preserves Vim/Helix/Emacs chords.
  - `inp.editing_id != 0` continues suppressing single-key shortcuts for in-pane text inputs even when the mode machine is in `.Normal`.
  - `save_verdandi_state_to_xitdb` / `load_verdandi_state_from_xitdb` round-trip state + history via `snapshot_names` / `hydrate_by_name` with 0 leaks.
- Default preset unit tests verify all transitions in FR-6, bubbling `.Dismiss`, `Overlay -> Normal (H*)` restoration (including `Splitter_Submode.Resize` re-application across `Command_Palette`, `Modal`, and `Filter_Input`), `Ctrl+P` blocking during `Overlay.Modal`, Palette -> `"filter.focus"` transition ordering, `wants_focus_id` filter timing, `spawn_ui_coordinator` pointer stability, `load_ui_workspace_from_xitdb` reset, `verdandi.validate(&def)` returning 0 diagnostics, and **0 memory leaks** under Odin's tracking allocator.
- Existing `bifrost`, `bifrost/codegen`, `tests/` (ATDD), and all headless example suites continue to pass with zero regressions.

---

## 5. Out of Scope
- Replacing `bifrost/focus_scope.odin` dynamic widget trees or `bifrost/ansi_parser.odin` with `verdandi`.
- Collapsing `UI_Coordinator_State.pinned_moment` into `UI_Mode_State`.
- Requiring Mode A immediate-mode apps to initialize a `verdandi` machine.
