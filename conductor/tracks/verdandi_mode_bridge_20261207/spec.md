# Specification: Generic `verdandi` HFSM Mode Bridge & Optional UI Mode Router

## 1. Overview
Introduce first-class, zero-allocation `package verdandi` (planned submodule `deps/verdandi`) Hierarchical Finite State Machine (HFSM) support in `package bifrost` using a two-layer architecture:

1. **Layer 1 — Generic `verdandi` Bridge (`bifrost/verdandi_bridge.odin`):** Polymorphic helpers parameterized on `$State_ID, $Event_ID, $Ctx, $Payload` so **any** Bifrost application (both synchronous Mode A immediate-mode loops and Mode B `UI_Coordinator_State` apps) can bring its own app-specific `verdandi.Machine` and connect it to `bifrost/keymap.odin` (`Action_Spec.availability`), `bifrost/status_bars.odin` (`ui_key_hint_bar`, `ui_focus_breadcrumb_bar`, `ui_which_key_overlay`), and `bifrost/workspace_persistence.odin` (`snapshot_names` / `hydrate_by_name`).
2. **Layer 2 — Optional Default Preset (`bifrost/mode_router.odin`):** A batteries-included, opt-in `Default_UI_Mode_Router` for `UI_Coordinator_State` (`bifrost/ui_coordinator.odin`) modeling standard TUI top-level interaction modes with `(H*)` deep history restoration, explicit `Definition` ownership, and deterministic reconciliation with imperative widget state.

---

## 2. Architectural Invariants & Non-Goals

- **Preserve `inp.editing_id != 0` text-capture guards:** `bifrost/keymap.odin`, `bifrost/input.odin`, and `bifrost/status_bars.odin` MUST continue using `inp.editing_id != 0` to suppress printable single-key bindings inside text inputs (`ui_text_input`, `ui_text_area`, both in-pane and overlay). `verdandi` mode checks act as an **additive** action-availability layer (via `Action_Spec.availability`), never a replacement for `editing_id != 0`.
- **Keep `Input_State` non-generic:** `Input_State` MUST NOT become polymorphic over `$State_ID` / `$Event_ID`. Mode projections into `Input_State` use fixed inline buffers (zero heap allocations) and existing `Action_Spec.availability` slots.
- **Keep orthogonal timeline state orthogonal:** `UI_Coordinator_State.pinned_moment` (`LIVE` vs. `PINNED`) is data/timeline state, **not** mutually exclusive with `Navigating` or `Pane_Resize`. Because `verdandi` is single-active-leaf (no orthogonal regions), `pinned_moment` stays orthogonal on `UI_Coordinator_State` rather than being collapsed as a sibling state under `Normal`.
- **Preserve dynamic focus & byte parsers:** `bifrost/focus_scope.odin` (dynamic per-frame `u64` focus trees and `H`/`H*` scope memory) and `bifrost/ansi_parser.odin` remain completely intact.
- **Opt-in & backwards-compatible:** Existing Bifrost apps and tests MUST compile and behave identically without enabling `Default_UI_Mode_Router`.

---

## 3. Functional Requirements

### Layer 1: Generic `verdandi` Bridge (`bifrost/verdandi_bridge.odin`)

- **FR-1 (Action ↔ Event Mapping & Trigger Dispatch):**
  - Define `Verdandi_Action_Binding($Event_ID)` mapping a Bifrost `action_name` / `action_id: u64` to an `Event_ID` and an unavailable policy (`disabled_mode: Action_Availability` defaulting to `.Hidden`, optionally `.Disabled_Dimmed`).
  - Provide `dispatch_verdandi_triggered_action(inp, m, ctx, bindings, payload = {}) -> (ev: Event_ID, status: verdandi.Dispatch_Status, matched: bool)` to route `inp.triggered_action_id` into `verdandi.dispatch` without `rawptr` callback fragility.

- **FR-2 (Keymap Availability & Footer Affordance Sync):**
  - Provide `sync_verdandi_availability(inp, m, ctx, bindings)` using `verdandi.available_events` (stack buffer, zero heap allocations) to update bound `Action_Spec.availability` slots (`.Enabled` when the mapped `Event_ID` is currently dispatchable, otherwise `binding.disabled_mode`).
  - Provide `sync_verdandi_state_actions(inp, m, rules)` using `O(1)` `verdandi.is_in_state` so non-transition actions (e.g., background navigation or pane actions) can declare `require_state` / `forbid_state` (for instance, hiding `Normal`-only actions while in `.Overlay` without affecting `Modal` bindings or in-pane `editing_id`).
  - Because `keymap.odin`, `ui_key_hint_bar`, `ui_which_key_overlay`, and `ui_command_palette` already honor `Action_Spec.availability`, Vim/Helix/Emacs chords and labels remain single-source-of-truth in `keymap.odin`.

- **FR-3 (Zero-Alloc Mode Badge & Active Path Projection):**
  - Add fixed-capacity mode badge fields on `Input_State` (`mode_badge_buf: [64]u8`, `mode_badge_len: int`, `mode_badge_fg: Color`, `mode_badge_bg: Color`) rendered by `status_bars.odin` (`build_key_hints_paint` / `ui_focus_breadcrumb_bar`) when non-empty, taking precedence below active transient badges (`[CHORD]`, `[COUNT]`, `[RESIZE]`, `[EDIT]`).
  - Provide `sync_verdandi_mode_badge(inp, m, show_path = false)` reading `verdandi.active_path` and each state's `label` (falling back to `verdandi.state_name`) directly into `inp.mode_badge_buf` with zero heap allocations.

- **FR-4 (Refactor-Safe Persistence Helpers):**
  - Provide thin helpers wrapping `verdandi.snapshot_names` and `verdandi.hydrate_by_name` so apps storing workspace state in `xitdb` (or custom stores) can persist/restore active mode and history by enum name rather than raw ordinals.

### Layer 2: Optional Default UI Mode Router (`bifrost/mode_router.odin`)

- **FR-5 (Default Interaction Mode Hierarchy):**
  Model top-level TUI interaction modes with `UI_Mode_State` (`State_ID(0) = .None`, preorder enum ordering for `O(1)` LCA):
  - `Normal` (composite, initial = `.Navigating`)
    - `Navigating` (leaf, default mode)
    - `Pane_Resize` (leaf, keyboard splitter resize submode)
  - `Overlay` (composite, initial = `.Command_Palette`)
    - `Filter_Input` (leaf, overlay search/filter input)
    - `Command_Palette` (leaf, floating command launcher)
    - `Modal` (leaf, modal dialog / detail inspector)

- **FR-6 (Concrete `UI_Mode_Event` Catalog & Transition Matrix):**
  Define `UI_Mode_Event` (`u8`) with explicit, non-ambiguous transitions:

| Event | From | To | History | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `.Enter_Resize` | `Normal.Navigating` | `Normal.Pane_Resize` | `.None` | Enters keyboard splitter resize |
| `.Exit_Resize` | `Normal.Pane_Resize` | `Normal.Navigating` | `.None` | Exits splitter resize (`Enter`/`Esc` or mouse blur) |
| `.Open_Filter` | `Normal` (bubbles) | `Overlay.Filter_Input` | `.None` | Opens/focuses filter overlay |
| `.Open_Palette` | `Normal`, `Overlay.Filter_Input` | `Overlay.Command_Palette` | `.None` | Opens command palette (blocked from `Overlay.Modal`) |
| `.Open_Modal` | `Normal`, `Overlay.Command_Palette`, `Overlay.Filter_Input` | `Overlay.Modal` | `.None` | Opens modal dialog |
| `.Dismiss` | `Overlay` (bubbles) | `Normal` | `.Deep` `(H*)` | `Esc` / close restores exact prior `Normal` leaf (`Navigating` or `Pane_Resize`) |

  - Opening `Overlay.Command_Palette` from `Overlay.Modal` is intentionally disallowed (modal traps interaction until dismissed).
  - Dismissing an overlay (`Overlay -> Normal` with `history = .Deep`) restores `Pane_Resize` if the overlay was opened while resizing, or `Navigating` otherwise.

- **FR-7 (`Definition` Ownership, Lifecycle & Zero-Leak Guarantee):**
  - `Default_UI_Mode_Router` embeds `def: verdandi.Definition(...)`, `machine: verdandi.Machine(...)`, `ctx: UI_Mode_Ctx`, and `initialized: bool`.
  - Provide `default_mode_router_init(r: ^Default_UI_Mode_Router, allocator := context.allocator) -> bool` (compiles `r.def`, initializes `r.machine` pointing to `&r.def`) and `default_mode_router_destroy(r: ^Default_UI_Mode_Router)` (calls `verdandi.destroy_definition(&r.def)`).
  - Note: Because `r.machine.def` points to `&r.def`, `Default_UI_Mode_Router` MUST be initialized in place (heap or stable parent field like `UI_Coordinator_State.mode_router`) and never moved by value after `init`.
  - When enabled on `UI_Coordinator_State` via `ui_coordinator_enable_default_mode_router(coord)`, `ui_coordinator_destroy` automatically calls `default_mode_router_destroy(&coord.mode_router)`.

- **FR-8 (Source-of-Truth & Imperative Reconciliation Contract):**
  When `coord.mode_router_enabled` is true on `UI_Coordinator_State`:
  - **Command Palette:** `UI_Msg_Palette_Toggle` dispatches `.Open_Palette` / `.Dismiss` into `coord.mode_router`, and `coord.palette_open` / `coord.palette.is_open` mirrors `verdandi.is_in_state(&m, .Command_Palette)`. After `resolve_input`, if `ui_command_palette` closed itself via Enter/click (`!coord.palette.is_open` while `is_in_state(.Command_Palette)`), coordinator dispatches `.Dismiss` to reconcile immediately.
  - **Splitter Resize:** After `resolve_input`, if the focused splitter enters `Splitter_Submode.Resize` while in `Normal.Navigating`, dispatch `.Enter_Resize`; if focus blurs or exits `.Resize` (`cleanup_splitter_submode_on_blur`) while in `Normal.Pane_Resize`, dispatch `.Exit_Resize`.
  - **Filter Input:** `filter.focus` dispatches `.Open_Filter`; if mouse click moves focus/editing away from the filter target while in `Overlay.Filter_Input`, dispatch `.Dismiss`.
  - **Workspace Persistence:** `load_ui_workspace_from_xitdb` always boots the interaction router cleanly in `Normal.Navigating` (overlays and transient resize modes are ephemeral; `pinned_moment` continues persisting orthogonally via `UI_Workspace_Snapshot.pinned_moment`).

- **FR-9 (Topology Validation):**
  - Unit tests MUST run `verdandi.validate(&r.def)` and assert `len(diags) == 0` (no unreachable states, non-final dead ends, shadowed rules, or unused events) with `defer delete(diags)`.

---

## 4. Acceptance Criteria
- `verdandi` is pinned as a git submodule at `deps/verdandi` and wired via `-collection:verdandi=./deps/verdandi/verdandi` in `ols.json`, `.github/workflows/ci.yml`, `bifrost/codegen/codegen_test.odin`, `README.md`, and `usage_rules.md`.
- Generic bridge unit tests verify:
  - Custom app-defined `State`/`Event` enums drive `Action_Spec.availability` via `sync_verdandi_availability` and `sync_verdandi_state_actions`.
  - `dispatch_verdandi_triggered_action` routes triggered keymap actions into `verdandi.dispatch`.
  - `sync_verdandi_mode_badge` projects active mode labels into `ui_key_hint_bar` with 0 heap allocations and preserves Vim/Helix/Emacs chords.
  - `inp.editing_id != 0` continues suppressing single-key shortcuts for in-pane text inputs even when the mode machine is in `.Normal`.
  - Persistence helpers round-trip state + history via `snapshot_names` / `hydrate_by_name`.
- Default preset unit tests verify all transitions in FR-6, bubbling `.Dismiss`, `Overlay -> Normal (H*)` restoration, palette/splitter/filter reconciliation, `verdandi.validate(&def)` returning 0 diagnostics, and **0 memory leaks** under Odin's tracking allocator.
- Existing `bifrost`, `bifrost/codegen`, `tests/` (ATDD), and headless example suites continue to pass with zero regressions.

---

## 5. Out of Scope
- Replacing `bifrost/focus_scope.odin` dynamic widget trees or `bifrost/ansi_parser.odin` with `verdandi`.
- Collapsing `UI_Coordinator_State.pinned_moment` into `UI_Mode_State`.
- Requiring Mode A immediate-mode apps to initialize a `verdandi` machine.
