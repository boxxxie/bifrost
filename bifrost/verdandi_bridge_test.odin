package bifrost

import "core:strings"
import "core:testing"
import "core:unicode/utf8"
import verdandi "verdandi:."
import xitdb "xitdb:."

@(private="file")
Bridge_Test_State :: enum u8 {
	None = 0,
	Browse,
	List,
	Detail,
	Dialog,
	Confirm,
	Help,
}

@(private="file")
Bridge_Test_Event :: enum u8 {
	Open_Detail,
	Back,
	Open_Confirm,
	Open_Help,
	Close_Dialog,
}

@(private="file")
Bridge_Test_Ctx :: struct {
	allow_confirm: bool,
}

@(private="file")
compile_bridge_test_def :: proc(t: ^testing.T) -> verdandi.Definition(Bridge_Test_State, Bridge_Test_Event, Bridge_Test_Ctx, verdandi.No_Payload) {
	spec := verdandi.Spec(Bridge_Test_State, Bridge_Test_Event, Bridge_Test_Ctx, verdandi.No_Payload){
		initial = .Browse,
		states  = #partial {
			.Browse  = {initial = .List, label = "Browse"},
			.List    = {parent = .Browse, label = "List"},
			.Detail  = {parent = .Browse, label = "Detail"},
			.Dialog  = {initial = .Confirm, label = "Dialog"},
			.Confirm = {parent = .Dialog, label = "Confirm"},
			.Help    = {parent = .Dialog}, // Intentional empty label to verify state_name fallback
		},
		rules = {
			{from = .List, on = .Open_Detail, to = .Detail},
			{from = .Detail, on = .Back, to = .List},
			{
				from  = .Browse,
				on    = .Open_Confirm,
				to    = .Confirm,
				guard = proc(ctx: ^Bridge_Test_Ctx, _p: verdandi.No_Payload) -> bool {
					return ctx != nil && ctx.allow_confirm
				},
			},
			{from = .Browse, on = .Open_Help, to = .Help},
			{from = .Dialog, on = .Close_Dialog, to = .Browse, history = .Deep},
		},
	}

	def: verdandi.Definition(Bridge_Test_State, Bridge_Test_Event, Bridge_Test_Ctx, verdandi.No_Payload)
	err := verdandi.compile(&def, spec)
	testing.expect_value(t, err, nil)
	return def
}

@(test)
test_verdandi_bridge_dispatch_availability_and_palette :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)

	def := compile_bridge_test_def(t)
	defer verdandi.destroy_definition(&def)

	ctx := Bridge_Test_Ctx{allow_confirm = false}
	m: verdandi.Machine(Bridge_Test_State, Bridge_Test_Event, Bridge_Test_Ctx, verdandi.No_Payload)
	testing.expect_value(t, verdandi.init(&m, &def, &ctx), verdandi.Dispatch_Status.Handled)

	inp: Input_State
	cp: Command_Palette
	command_palette_init(&cp, &inp)

	// Register actions with Action_Spec + Command_Palette
	_ = register_action_spec(&inp, &cp, Action_Spec{
		action_name = "item.detail",
		chord_spec  = "d",
		label       = "Open Detail",
		desc        = "Detail",
		show_in_bar = true,
	})
	_ = register_action_spec(&inp, &cp, Action_Spec{
		action_name = "item.back",
		chord_spec  = "b",
		label       = "Go Back",
		desc        = "Back",
		show_in_bar = true,
	})
	_ = register_action_spec(&inp, &cp, Action_Spec{
		action_name = "item.confirm",
		chord_spec  = "x",
		label       = "Delete Confirm",
		desc        = "Delete",
		show_in_bar = true,
	})
	_ = register_action_spec(&inp, &cp, Action_Spec{
		action_name = "list.refresh",
		chord_spec  = "r",
		label       = "Refresh List",
		desc        = "Refresh",
		show_in_bar = true,
	})
	// Action with custom avail_proc: sync_verdandi_* must not clobber avail_proc
	custom_avail := proc(_id: u64, _ud: rawptr) -> Action_Availability {
		return .Disabled_Dimmed
	}
	_ = register_action_spec(&inp, &cp, Action_Spec{
		action_name = "help.open",
		chord_spec  = "?",
		label       = "Open Help",
		desc        = "Help",
		show_in_bar = true,
		avail_proc  = custom_avail,
	})

	bindings := []Verdandi_Action_Binding(Bridge_Test_Event){
		{action_name = "item.detail", event = .Open_Detail}, // Zero-value unavailable == .Hidden
		{action_name = "item.back", event = .Back},
		{action_name = "item.confirm", event = .Open_Confirm, unavailable = .Disabled_Dimmed},
		{action_name = "help.open", event = .Open_Help},
	}
	state_rules := []Verdandi_State_Action_Rule(Bridge_Test_State){
		{action_name = "list.refresh", require_state = .Browse, forbid_state = .Detail},
	}

	sync_verdandi_availability(&inp, &m, &ctx, bindings)
	sync_verdandi_state_actions(&inp, &m, state_rules)

	// In .List with allow_confirm == false:
	// - item.detail: .Enabled
	// - item.back: .Hidden (default zero value)
	// - item.confirm: .Disabled_Dimmed (guard false)
	// - list.refresh: .Enabled (in .Browse, not in .Detail)
	// - help.open: avail_proc preserved -> resolves to .Disabled_Dimmed
	for i := 0; i < inp.action_spec_cnt; i += 1 {
		sp := inp.action_specs[i]
		switch sp.action_name {
		case "item.detail":  testing.expect_value(t, sp.availability, Action_Availability.Enabled)
		case "item.back":    testing.expect_value(t, sp.availability, Action_Availability.Hidden)
		case "item.confirm": testing.expect_value(t, sp.availability, Action_Availability.Disabled_Dimmed)
		case "list.refresh": testing.expect_value(t, sp.availability, Action_Availability.Enabled)
		case "help.open":
			testing.expect(t, sp.avail_proc != nil, "sync_verdandi_availability must not clobber avail_proc")
			testing.expect_value(t, resolve_spec_availability(&inp, sp), Action_Availability.Disabled_Dimmed)
		}
	}

	// Command Palette omits .Hidden ("Go Back") and marks .Disabled_Dimmed ("Delete Confirm") dimmed
	update_palette_matches(&cp, &inp, "")
	found_back := false
	found_confirm_dimmed := false
	found_detail_enabled := false
	for i := 0; i < cp.match_count; i += 1 {
		match := cp.matches[i]
		cmd := cp.commands[match.item_idx]
		if cmd.action == "item.back" {
			found_back = true
		}
		if cmd.action == "item.confirm" {
			found_confirm_dimmed = match.dimmed
		}
		if cmd.action == "item.detail" {
			found_detail_enabled = !match.dimmed
		}
	}
	testing.expect(t, !found_back, "Command Palette must omit .Hidden actions")
	testing.expect(t, found_confirm_dimmed, "Command Palette must mark .Disabled_Dimmed actions dimmed")
	testing.expect(t, found_detail_enabled, "Command Palette must include .Enabled actions")

	// Trigger "item.detail" -> dispatch_verdandi_triggered_action transitions to .Detail and consumes trigger
	inp.triggered_action_id   = hash_id("item.detail")
	inp.triggered_action_name = "item.detail"
	ev, status, matched := dispatch_verdandi_triggered_action(&inp, &m, &ctx, bindings)
	testing.expect(t, matched)
	testing.expect_value(t, ev, Bridge_Test_Event.Open_Detail)
	testing.expect_value(t, status, verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, m.active_leaf, Bridge_Test_State.Detail)
	testing.expect_value(t, inp.triggered_action_id, u64(0))

	// Re-sync in .Detail: item.back becomes .Enabled, item.detail & list.refresh become .Hidden
	// Command Palette auto-detects availability change without manual cp.dirty = true
	ctx.allow_confirm = true
	sync_verdandi_availability(&inp, &m, &ctx, bindings)
	sync_verdandi_state_actions(&inp, &m, state_rules)
	update_palette_matches(&cp, &inp, "")

	found_back = false
	found_detail := false
	found_refresh := false
	found_confirm_enabled := false
	for i := 0; i < cp.match_count; i += 1 {
		match := cp.matches[i]
		cmd := cp.commands[match.item_idx]
		switch cmd.action {
		case "item.back":    found_back = !match.dimmed
		case "item.detail":  found_detail = true
		case "list.refresh": found_refresh = true
		case "item.confirm": found_confirm_enabled = !match.dimmed
		}
	}
	testing.expect(t, found_back, "item.back must appear in palette after entering .Detail")
	testing.expect(t, !found_detail, "item.detail must be hidden in .Detail")
	testing.expect(t, !found_refresh, "list.refresh must be hidden by forbid_state=.Detail")
	testing.expect(t, found_confirm_enabled, "item.confirm must become enabled when guard turns true")
}

@(test)
test_verdandi_bridge_mode_badge_hints_and_editing_guard :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)

	def := compile_bridge_test_def(t)
	defer verdandi.destroy_definition(&def)

	ctx := Bridge_Test_Ctx{allow_confirm = true}
	m: verdandi.Machine(Bridge_Test_State, Bridge_Test_Event, Bridge_Test_Ctx, verdandi.No_Payload)
	testing.expect_value(t, verdandi.init(&m, &def, &ctx), verdandi.Dispatch_Status.Handled)

	lctx: Layout_Context
	defer layout_destroy(&lctx)
	scr: Screen
	testing.expect_value(t, screen_init(&scr, 80, 10), nil)
	defer screen_destroy(&scr)

	inp: Input_State
	_ = register_action_spec(&inp, nil, Action_Spec{
		action_name = "item.detail",
		chord_vim   = "d",
		chord_helix = "d",
		chord_emacs = "<C-d>",
		desc        = "Detail",
		show_in_bar = true,
	})

	// 1. Leaf label & full path badge projection
	sync_verdandi_mode_badge(&inp, &m, show_path = false)
	testing.expect_value(t, string(inp.mode_badge_buf[:inp.mode_badge_len]), "List")

	sync_verdandi_mode_badge(&inp, &m, show_path = true)
	testing.expect_value(t, string(inp.mode_badge_buf[:inp.mode_badge_len]), "Browse / List")

	// Fallback to verdandi.state_name when State_Spec.label is empty (.Help)
	testing.expect_value(t, verdandi.dispatch(&m, &ctx, .Open_Help), verdandi.Dispatch_Status.Handled)
	sync_verdandi_mode_badge(&inp, &m, show_path = true)
	testing.expect_value(t, string(inp.mode_badge_buf[:inp.mode_badge_len]), "Dialog / Help")
	testing.expect_value(t, verdandi.dispatch(&m, &ctx, .Close_Dialog), verdandi.Dispatch_Status.Handled)

	// UTF-8 safe truncation at 64 bytes ("Browse" 6 + "  " 2 + 18*3 = 62 bytes; 19th '—' straddles 64)
	long_sep := "  ————————————————————→ "
	sync_verdandi_mode_badge(&inp, &m, show_path = true, sep = long_sep)
	badge_str := string(inp.mode_badge_buf[:inp.mode_badge_len])
	testing.expect(t, inp.mode_badge_len > 0 && inp.mode_badge_len < len(inp.mode_badge_buf), "Expected truncation before splitting 3-byte rune")
	testing.expect(t, utf8.valid_string(badge_str), "Truncated mode badge must remain valid UTF-8")
	testing.expect(t, !strings.has_suffix(badge_str, "List"), "Truncated path must not glue subsequent segments into leftover bytes")

	// Render hint bar across Vim / Helix / Emacs styles with mode badge
	sync_verdandi_mode_badge(&inp, &m, show_path = false)
	for style in ([]Keymap_Style{.Vim, .Helix, .Emacs}) {
		set_keymap_style(&inp, style)
		begin_frame(&scr)
		begin_layout(&lctx, 80, 10)
		if container(&lctx, "root", Box_Config{dir = .Column, width = fixed(80), height = fixed(10)}) {
			ui_text_input(&lctx, &scr, &inp, "note_input", Text_Input_Config{
				width       = grow(1),
				height      = fixed(1),
				focus_flags = {.Focusable, .Captures_Text, .Auto_Edit},
			})
			_ = ui_key_hint_bar(&lctx, &scr, &inp, "hint_bar")
		}
		end_layout(&lctx)

		inp.focused_id = 0
		inp.editing_id = 0
		refresh_dynamic_bars(&scr, &lctx, &inp)
		paint := scr.paints[hash_id("hint_bar")]
		testing.expect(t, strings.has_prefix(paint.text, "[List] "), "Hint bar must render mode badge when no transient badge is active")
		if style == .Emacs {
			testing.expect(t, strings.contains(paint.text, "Ctrl+D"), "Emacs chord must be preserved alongside mode badge")
		} else {
			testing.expect(t, strings.contains(paint.text, "d"), "Vim/Helix chord must be preserved alongside mode badge")
		}
	}

	// 2. Preserve inp.editing_id != 0 text-capture guard even when HFSM is in .Browse/.List
	set_keymap_style(&inp, .Vim)
	begin_frame(&scr)
	begin_layout(&lctx, 80, 10)
	if container(&lctx, "root", Box_Config{dir = .Column, width = fixed(80), height = fixed(10)}) {
		ui_text_input(&lctx, &scr, &inp, "note_input", Text_Input_Config{
			width       = grow(1),
			height      = fixed(1),
			focus_flags = {.Focusable, .Captures_Text, .Auto_Edit},
		})
		_ = ui_key_hint_bar(&lctx, &scr, &inp, "hint_bar")
	}
	end_layout(&lctx)

	inp.wants_focus_id = hash_id("note_input")
	resolve_input(&inp, &lctx)
	testing.expect_value(t, inp.editing_id, hash_id("note_input"))

	// Transient [EDIT] badge takes precedence over [List]
	refresh_dynamic_bars(&scr, &lctx, &inp)
	testing.expect(t, strings.has_prefix(scr.paints[hash_id("hint_bar")].text, "[EDIT] "))

	// Pressing 'd' inserts 'd' into the text input instead of triggering "item.detail"
	inp.triggered_action_id = 0
	resolve_input(&inp, &lctx, Key_Event{code = .Rune, ch = 'd', codepoint = 'd', text_buf = {0 = 'd'}, text_len = 1})
	testing.expect_value(t, inp.triggered_action_id, u64(0))
	testing.expect_value(t, get_text(&inp, "note_input"), "d")
}

@(test)
test_verdandi_bridge_xitdb_persistence_round_trip :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)

	def := compile_bridge_test_def(t)
	defer verdandi.destroy_definition(&def)

	ctx := Bridge_Test_Ctx{allow_confirm = true}
	m1: verdandi.Machine(Bridge_Test_State, Bridge_Test_Event, Bridge_Test_Ctx, verdandi.No_Payload)
	testing.expect_value(t, verdandi.init(&m1, &def, &ctx), verdandi.Dispatch_Status.Handled)
	// Navigate to .Detail then open .Confirm so .Browse records .Detail in history_leaf
	testing.expect_value(t, verdandi.dispatch(&m1, &ctx, .Open_Detail), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, verdandi.dispatch(&m1, &ctx, .Open_Confirm), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, m1.active_leaf, Bridge_Test_State.Confirm)

	core := xitdb.core_memory_init(context.allocator)
	defer _ = xitdb.core_destroy(&core)

	db, db_err := xitdb.database_init(&core)
	testing.expect_value(t, db_err, nil)

	testing.expect(t, save_verdandi_state_to_xitdb(&db, "app_mode", &m1))

	m2: verdandi.Machine(Bridge_Test_State, Bridge_Test_Event, Bridge_Test_Ctx, verdandi.No_Payload)
	h_err, found := load_verdandi_state_from_xitdb(&db, "app_mode", &m2, &def)
	testing.expect(t, found)
	testing.expect_value(t, h_err, verdandi.Hydrate_Error.None)
	testing.expect_value(t, m2.active_leaf, Bridge_Test_State.Confirm)

	// Verify deep history (.Browse -> .Detail) survived xitdb persistence
	testing.expect_value(t, verdandi.dispatch(&m2, &ctx, .Close_Dialog), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, m2.active_leaf, Bridge_Test_State.Detail)

	// Missing key returns found = false cleanly
	m3: verdandi.Machine(Bridge_Test_State, Bridge_Test_Event, Bridge_Test_Ctx, verdandi.No_Payload)
	missing_err, missing_found := load_verdandi_state_from_xitdb(&db, "nonexistent", &m3, &def)
	testing.expect(t, !missing_found)
	testing.expect_value(t, missing_err, verdandi.Hydrate_Error.None)
}

@(private="file")
Payload_Test_State :: enum u8 {
	None = 0,
	Idle,
	Active,
}

@(private="file")
Payload_Test_Event :: enum u8 {
	Activate,
	Reset,
}

@(private="file")
Payload_Test_Ctx :: struct {
	last_code: int,
}

@(private="file")
Payload_Test_Data :: struct {
	code: int,
}

@(test)
test_verdandi_bridge_payload_dispatch_and_corrupt_xitdb :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)

	spec := verdandi.Spec(Payload_Test_State, Payload_Test_Event, Payload_Test_Ctx, Payload_Test_Data){
		initial = .Idle,
		states  = #partial {
			.Idle   = {label = "Idle"},
			.Active = {label = "Active"},
		},
		rules = {
			{
				from   = .Idle,
				on     = .Activate,
				to     = .Active,
				action = proc(ctx: ^Payload_Test_Ctx, p: Payload_Test_Data) {
					ctx.last_code = p.code
				},
			},
			{from = .Active, on = .Reset, to = .Idle},
		},
	}

	def: verdandi.Definition(Payload_Test_State, Payload_Test_Event, Payload_Test_Ctx, Payload_Test_Data)
	testing.expect_value(t, verdandi.compile(&def, spec), nil)
	defer verdandi.destroy_definition(&def)

	ctx: Payload_Test_Ctx
	m: verdandi.Machine(Payload_Test_State, Payload_Test_Event, Payload_Test_Ctx, Payload_Test_Data)
	testing.expect_value(t, verdandi.init(&m, &def, &ctx), verdandi.Dispatch_Status.Handled)

	bindings := []Verdandi_Action_Binding(Payload_Test_Event){
		{action_name = "mode.activate", event = .Activate},
		{action_name = "mode.reset", event = .Reset},
	}

	inp: Input_State
	// 1. Unhandled event preserves triggered_action_id
	inp.triggered_action_id   = hash_id("mode.reset")
	inp.triggered_action_name = "mode.reset"
	ev_u, st_u, m_u := dispatch_verdandi_triggered_action(&inp, &m, &ctx, bindings, Payload_Test_Data{code = 7})
	testing.expect(t, m_u)
	testing.expect_value(t, ev_u, Payload_Test_Event.Reset)
	testing.expect_value(t, st_u, verdandi.Dispatch_Status.Unhandled)
	testing.expect_value(t, inp.triggered_action_id, hash_id("mode.reset"))

	// 2. Payload dispatch with consume_on_handled = false delivers payload and keeps triggered_action_id
	inp.triggered_action_id   = hash_id("mode.activate")
	inp.triggered_action_name = "mode.activate"
	ev_p, st_p, m_p := dispatch_verdandi_triggered_action(&inp, &m, &ctx, bindings, Payload_Test_Data{code = 42}, false)
	testing.expect(t, m_p)
	testing.expect_value(t, ev_p, Payload_Test_Event.Activate)
	testing.expect_value(t, st_p, verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, m.active_leaf, Payload_Test_State.Active)
	testing.expect_value(t, ctx.last_code, 42)
	testing.expect_value(t, inp.triggered_action_id, hash_id("mode.activate"))

	// 3. Corrupt xitdb record under __bifrost_verdandi/<key> returns (.Invalid_Active_State, true)
	core := xitdb.core_memory_init(context.allocator)
	defer _ = xitdb.core_destroy(&core)
	db, db_err := xitdb.database_init(&core)
	testing.expect_value(t, db_err, nil)

	tx := xitdb.tx_init(&db, -1, false, context.temp_allocator)
	xitdb.tx_with_cursor(&tx, proc(cursor: ^xitdb.Write_Cursor, _raw: rawptr) -> xitdb.Error {
		steps := [2]xitdb.Path_Step{xitdb.hm(BI_VERDANDI_ROOT_KEY), xitdb.hm("corrupt_key")}
		target := xitdb.write_steps_cursor(cursor^, steps[:]) or_return
		return xitdb.marshal(&target, i64(12345))
	}, nil)
	_, c_err := xitdb.tx_commit(&tx)
	testing.expect_value(t, c_err, nil)

	m_corrupt: verdandi.Machine(Payload_Test_State, Payload_Test_Event, Payload_Test_Ctx, Payload_Test_Data)
	h_err, found := load_verdandi_state_from_xitdb(&db, "corrupt_key", &m_corrupt, &def)
	testing.expect(t, found, "Existing corrupt key must report found = true")
	testing.expect_value(t, h_err, verdandi.Hydrate_Error.Invalid_Active_State)
}

@(test)
test_command_palette_availability_clamps_scroll_offset :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)

	inp: Input_State
	cp: Command_Palette
	command_palette_init(&cp, &inp)

	names := [8]string{"act.0", "act.1", "act.2", "act.3", "act.4", "act.5", "act.6", "act.7"}
	for name in names {
		_ = register_action_spec(&inp, &cp, Action_Spec{
			action_name = name,
			label       = name,
		})
	}

	update_palette_matches(&cp, &inp, "")
	testing.expect_value(t, cp.match_count, 8)

	slot := get_scroll_slot(&inp, hash_id(cp.list_id))
	slot.viewport_rows = 3
	slot.offset        = 5
	slot.selected_row  = 6

	// Hide 6 of the 8 actions so match_count shrinks to 2 (< previous offset 5)
	for i := 2; i < 8; i += 1 {
		set_action_availability(&inp, names[i], .Hidden)
	}
	update_palette_matches(&cp, &inp, "")
	testing.expect_value(t, cp.match_count, 2)
	testing.expect(t, slot.selected_row >= 0 && slot.selected_row < 2)
	testing.expect_value(t, slot.offset, i32(0))
}
