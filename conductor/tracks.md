# Project Tracks

This file tracks all major tracks for the `bifrost` project. Each track has its own detailed specification, reference docs, and implementation plan in its respective folder.


## Active Tracks

- [~] **Track 22: Generic `verdandi` HFSM Mode Bridge & Optional UI Mode Router (`bifrost/verdandi_bridge.odin`, `bifrost/mode_router.odin`, `bifrost/ui_coordinator.odin`, `bifrost/status_bars.odin`)**
  *Link: [./tracks/verdandi_mode_bridge_20261207/](./tracks/verdandi_mode_bridge_20261207/)*

## Archived Tracks

- [x] **Track 1: Core Layout Solver, Z-Layers & Tear-Free Cell Diff Renderer (`bifrost/layout.odin`, `bifrost/renderer.odin`)**
  *Link: [./archive/layout_and_renderer_20261103/](./archive/layout_and_renderer_20261103/)*

---

- [x] **Track 2: Z-Aware Input Routing, Scoped Focus Domains & Hit-Testing (`bifrost/input.odin`)**
  *Link: [./archive/input_focus_and_hit_test_20261103/](./archive/input_focus_and_hit_test_20261103/)*

---

- [x] **Track 3: Virtualized `xitdb` Lists, UTF-8 Text Filter, Splitters & Command Palette (`bifrost/scroll.odin`, `bifrost/text_input.odin`, `bifrost/splitter.odin`, `bifrost/keymap.odin`, `bifrost/command_palette.odin`)**
  *Link: [./archive/xitdb_widgets_and_palette_20261103/](./archive/xitdb_widgets_and_palette_20261103/)*

---

- [x] **Track 4: POSIX Raw Terminal Backend & ANSI / Kitty / Mouse SGR Parser (`bifrost/terminal.odin`, `bifrost/ansi_parser.odin`)**
  *Link: [./archive/terminal_and_input_parser_20261103/](./archive/terminal_and_input_parser_20261103/)*

---

- [x] **Track 5: Sleipnir Actor Runtime Bridge & Interactive `xitdb` Inspector App (`bifrost/ui_coordinator.odin`, `bifrost/xitdb_bridge.odin`, `examples/xitdb_inspector/`)**
  *Link: [./archive/sleipnir_xitdb_inspector_20261103/](./archive/sleipnir_xitdb_inspector_20261103/)*

---

- [x] **Master Reference Blueprint: Core Actor-Driven Odin TUI Engine (`building_an_actor_driven_odin_tui.md`)**
  *Link: [./archive/actor_xitdb_tui_20261103/](./archive/actor_xitdb_tui_20261103/)*

---

- [x] **Track 6: Hierarchical Focus Scope Tree, Shallow/Deep History (`H`/`H*`) & Two-Stage Edit (`bifrost/layout.odin`, `bifrost/focus_scope.odin`, `bifrost/input.odin`, `bifrost/text_input.odin`, `bifrost/command_palette.odin`)**
  *Link: [./archive/focus_scope_tree_and_history_20261104/](./archive/focus_scope_tree_and_history_20261104/)*

---

- [x] **Track 7: 2D Spatial Navigation, Virtualized List Paging & Bottom-Up Bubbling (`bifrost/spatial_nav.odin`, `bifrost/input.odin`, `bifrost/scroll.odin`, `examples/kanban_board/`, `examples/widget_gallery/`)**
  *Link: [./archive/spatial_2d_nav_and_bubbling_20261104/](./archive/spatial_2d_nav_and_bubbling_20261104/)*

---

- [x] **Track 8: Declarative Key-Chord DSL, Multi-Style Keymaps (`Vim`/`Helix`/`Emacs`), Contextual Hint/Which-Key Bars & AST Codegen (`bifrost/keymap.odin`, `bifrost/status_bars.odin`, `bifrost/codegen/`, `tools/bifrost_gen/`, `examples/keymap_workbench/`)**
  *Link: [./archive/keymap_chord_dsl_and_ast_gen_20261104/](./archive/keymap_chord_dsl_and_ast_gen_20261104/)*

---

- [x] **Track 9: Sleipnir Actor Command Routing, Focus Unification & `xitdb` Persistence (`bifrost/ui_coordinator.odin`, `bifrost/ui_actions_effects.odin`, `bifrost/workspace_persistence.odin`, `examples/log_monitor/`, `examples/xitdb_inspector/`)**
  *Link: [./archive/sleipnir_actor_action_routing_20261104/](./archive/sleipnir_actor_action_routing_20261104/)*

---

- [x] **Master Reference Blueprint: Layered Focus Trees, 2D Spatial Navigation, Chord DSL & Actor Command Routing (`docs/NAVIGATION_AND_DSL_GUIDE.md`)**
  *Link: [./archive/ui_navigation_blueprint_20261104/](./archive/ui_navigation_blueprint_20261104/)*

---

- [x] **Track 10: Windows ConPTY / Console VT Terminal Backend & Multi-OS GitHub Actions CI Matrix (`bifrost/terminal.odin`, `.github/workflows/ci.yml`)**
  *Link: [./archive/windows_terminal_and_github_actions_ci_20261106/](./archive/windows_terminal_and_github_actions_ci_20261106/)*

---

- [x] **Track 11: Multi-Line Text Editor (`bifrost/text_area.odin`)**
  *Link: [./archive/multiline_text_area_20261106/](./archive/multiline_text_area_20261106/)*

---

- [x] **Track 12: Virtualized Collapsible Tree (`bifrost/tree.odin`)**
  *Link: [./archive/virtualized_collapsible_tree_20261106/](./archive/virtualized_collapsible_tree_20261106/)*

---

- [x] **Track 13: Focus-Scope-Integrated Tab Bar (`bifrost/tabs.odin`)**
  *Link: [./archive/focus_scoped_tabs_20261106/](./archive/focus_scoped_tabs_20261106/)*

---

- [x] **Track 14: Braille & Sparkline Data-Viz Canvas (`bifrost/canvas.odin`)**
  *Link: [./archive/braille_and_sparkline_canvas_20261106/](./archive/braille_and_sparkline_canvas_20261106/)*

---

- [x] **Track 15: Form Controls Suite (`bifrost/form_controls.odin`)**
  *Link: [./archive/form_controls_20261108/](./archive/form_controls_20261108/)*

---

- [x] **Track 16: Progress Bars, Gauges & Indeterminate Spinners (`bifrost/progress.odin`)**
  *Link: [./archive/progress_and_spinners_20261108/](./archive/progress_and_spinners_20261108/)*

---

- [x] **Track 17: Cartesian 2D Coordinate Charts & Categorical Bar Charts (`bifrost/chart.odin`)**
  *Link: [./archive/charts_and_plots_20261108/](./archive/charts_and_plots_20261108/)*

---

- [x] **Track 18: Word-Wrapped Rich Text Paragraph & Markdown Document Viewer (`bifrost/paragraph.odin`)**
  *Link: [./archive/rich_text_and_markdown_20261108/](./archive/rich_text_and_markdown_20261108/)*

---

- [x] **Track 19: Turnkey Modal Dialogs, Floating Toasts & Contextual Tooltips (`bifrost/dialogs.odin`)**
  *Link: [./archive/dialogs_toasts_tooltips_20261108/](./archive/dialogs_toasts_tooltips_20261108/)*

---

- [x] **Track 20: Auto-Scrolling Log Stream Viewer, Table Column Controls & OSC 8 Hyperlinks (`bifrost/log_stream.odin`, `bifrost/scroll.odin`, `bifrost/renderer.odin`)**
  *Link: [./archive/log_stream_and_table_controls_20261108/](./archive/log_stream_and_table_controls_20261108/)*

---

- [x] **Track 21: Table UI Enhancements & High-Performance Data Grid (`bifrost/table.odin`, `bifrost/scroll.odin`, `bifrost/csv_grid.odin`)**
  *Link: [./archive/table_ui_enhancements_20261109/](./archive/table_ui_enhancements_20261109/)*
