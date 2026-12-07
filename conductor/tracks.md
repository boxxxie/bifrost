# Project Tracks

This file tracks all major tracks for the `bifrost` project. Each track has its own detailed specification, reference docs, and implementation plan in its respective folder.

---

- [x] **Track 1: Core Layout Solver, Z-Layers & Tear-Free Cell Diff Renderer (`bifrost/layout.odin`, `bifrost/renderer.odin`)**
  *Link: [./tracks/layout_and_renderer_20261103/](./tracks/layout_and_renderer_20261103/)*

---

- [x] **Track 2: Z-Aware Input Routing, Scoped Focus Domains & Hit-Testing (`bifrost/input.odin`)**
  *Link: [./tracks/input_focus_and_hit_test_20261103/](./tracks/input_focus_and_hit_test_20261103/)*

---

- [x] **Track 3: Virtualized `xitdb` Lists, UTF-8 Text Filter, Splitters & Command Palette (`bifrost/scroll.odin`, `bifrost/text_input.odin`, `bifrost/splitter.odin`, `bifrost/keymap.odin`, `bifrost/command_palette.odin`)**
  *Link: [./tracks/xitdb_widgets_and_palette_20261103/](./tracks/xitdb_widgets_and_palette_20261103/)*

---

- [x] **Track 4: POSIX Raw Terminal Backend & ANSI / Kitty / Mouse SGR Parser (`bifrost/terminal.odin`, `bifrost/ansi_parser.odin`)**
  *Link: [./tracks/terminal_and_input_parser_20261103/](./tracks/terminal_and_input_parser_20261103/)*

---

- [x] **Track 5: Sleipnir Actor Runtime Bridge & Interactive `xitdb` Inspector App (`bifrost/ui_coordinator.odin`, `bifrost/xitdb_bridge.odin`, `examples/xitdb_inspector/`)**
  *Link: [./tracks/sleipnir_xitdb_inspector_20261103/](./tracks/sleipnir_xitdb_inspector_20261103/)*

---

- [x] **Master Reference Blueprint: Core Actor-Driven Odin TUI Engine (`building_an_actor_driven_odin_tui.md`)**
  *Link: [./tracks/actor_xitdb_tui_20261103/](./tracks/actor_xitdb_tui_20261103/)*

---

- [x] **Track 6: Hierarchical Focus Scope Tree, Shallow/Deep History (`H`/`H*`) & Two-Stage Edit (`bifrost/layout.odin`, `bifrost/focus_scope.odin`, `bifrost/input.odin`, `bifrost/text_input.odin`, `bifrost/command_palette.odin`)**
  *Link: [./tracks/focus_scope_tree_and_history_20261104/](./tracks/focus_scope_tree_and_history_20261104/)*

---

- [x] **Track 7: 2D Spatial Navigation, Virtualized List Paging & Bottom-Up Bubbling (`bifrost/spatial_nav.odin`, `bifrost/input.odin`, `bifrost/scroll.odin`, `examples/kanban_board/`, `examples/widget_gallery/`)**
  *Link: [./tracks/spatial_2d_nav_and_bubbling_20261104/](./tracks/spatial_2d_nav_and_bubbling_20261104/)*

---

- [x] **Track 8: Declarative Key-Chord DSL, Multi-Style Keymaps (`Vim`/`Helix`/`Emacs`), Contextual Hint/Which-Key Bars & AST Codegen (`bifrost/keymap.odin`, `bifrost/status_bars.odin`, `bifrost/codegen/`, `tools/bifrost_gen/`, `examples/keymap_workbench/`)**
  *Link: [./tracks/keymap_chord_dsl_and_ast_gen_20261104/](./tracks/keymap_chord_dsl_and_ast_gen_20261104/)*

---

- [x] **Track 9: Sleipnir Actor Command Routing, Focus Unification & `xitdb` Persistence (`bifrost/ui_coordinator.odin`, `bifrost/ui_actions_effects.odin`, `bifrost/workspace_persistence.odin`, `examples/log_monitor/`, `examples/xitdb_inspector/`)**
  *Link: [./tracks/sleipnir_actor_action_routing_20261104/](./tracks/sleipnir_actor_action_routing_20261104/)*

---

- [x] **Master Reference Blueprint: Layered Focus Trees, 2D Spatial Navigation, Chord DSL & Actor Command Routing (`docs/NAVIGATION_AND_DSL_GUIDE.md`)**
  *Link: [./tracks/ui_navigation_blueprint_20261104/](./tracks/ui_navigation_blueprint_20261104/)*

---

- [x] **Track 10: Windows ConPTY / Console VT Terminal Backend & Multi-OS GitHub Actions CI Matrix (`bifrost/terminal.odin`, `.github/workflows/ci.yml`)**
  *Link: [./tracks/windows_terminal_and_github_actions_ci_20261106/](./tracks/windows_terminal_and_github_actions_ci_20261106/)*

---

- [x] **Track 11: Multi-Line Text Editor (`bifrost/text_area.odin`)**
  *Link: [./tracks/multiline_text_area_20261106/](./tracks/multiline_text_area_20261106/)*

---

- [x] **Track 12: Virtualized Collapsible Tree (`bifrost/tree.odin`)**
  *Link: [./tracks/virtualized_collapsible_tree_20261106/](./tracks/virtualized_collapsible_tree_20261106/)*

---

- [x] **Track 13: Focus-Scope-Integrated Tab Bar (`bifrost/tabs.odin`)**
  *Link: [./tracks/focus_scoped_tabs_20261106/](./tracks/focus_scoped_tabs_20261106/)*

---

- [x] **Track 14: Braille & Sparkline Data-Viz Canvas (`bifrost/canvas.odin`)**
  *Link: [./tracks/braille_and_sparkline_canvas_20261106/](./tracks/braille_and_sparkline_canvas_20261106/)*

---

- [x] **Track 15: Form Controls Suite (`bifrost/form_controls.odin`)**
  *Link: [./tracks/form_controls_20261108/](./tracks/form_controls_20261108/)*

---

- [x] **Track 16: Progress Bars, Gauges & Indeterminate Spinners (`bifrost/progress.odin`)**
  *Link: [./tracks/progress_and_spinners_20261108/](./tracks/progress_and_spinners_20261108/)*

---

- [x] **Track 17: Cartesian 2D Coordinate Charts & Categorical Bar Charts (`bifrost/chart.odin`)**
  *Link: [./tracks/charts_and_plots_20261108/](./tracks/charts_and_plots_20261108/)*

---

- [x] **Track 18: Word-Wrapped Rich Text Paragraph & Markdown Document Viewer (`bifrost/paragraph.odin`)**
  *Link: [./tracks/rich_text_and_markdown_20261108/](./tracks/rich_text_and_markdown_20261108/)*

---

- [x] **Track 19: Turnkey Modal Dialogs, Floating Toasts & Contextual Tooltips (`bifrost/dialogs.odin`)**
  *Link: [./tracks/dialogs_toasts_tooltips_20261108/](./tracks/dialogs_toasts_tooltips_20261108/)*

---

- [x] **Track 20: Auto-Scrolling Log Stream Viewer, Table Column Controls & OSC 8 Hyperlinks (`bifrost/log_stream.odin`, `bifrost/scroll.odin`, `bifrost/renderer.odin`)**
  *Link: [./tracks/log_stream_and_table_controls_20261108/](./tracks/log_stream_and_table_controls_20261108/)*

---

- [x] **Track 21: Table UI Enhancements & High-Performance Data Grid (`bifrost/table.odin`, `bifrost/scroll.odin`, `bifrost/csv_grid.odin`)**
  *Link: [./tracks/table_ui_enhancements_20261109/](./tracks/table_ui_enhancements_20261109/)*

---

- [ ] **Track 22: Generic `verdandi` HFSM Mode Bridge & Optional UI Mode Router (`bifrost/verdandi_bridge.odin`, `bifrost/mode_router.odin`, `bifrost/ui_coordinator.odin`, `bifrost/status_bars.odin`)**
  *Link: [./tracks/verdandi_mode_bridge_20261207/](./tracks/verdandi_mode_bridge_20261207/)*
