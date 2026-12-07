package bifrost

import "core:fmt"
import "core:mem"
import "core:testing"
import actor "actor:."
import verdandi "verdandi:."
import xitdb "xitdb:."

@(test)
test_default_mode_router_topology_and_transition_matrix :: proc(t: ^testing.T) {
	r: Default_UI_Mode_Router
	testing.expect(t, default_mode_router_init(&r))
	defer default_mode_router_destroy(&r)

	// FR-9: Topology validation must return 0 diagnostics
	diags, v_err := verdandi.validate(&r.def)
	defer delete(diags)
	testing.expect_value(t, v_err, nil)
	testing.expect_value(t, len(diags), 0)
	testing.expect(t, r.def.preorder_lca, "UI_Mode_State must use strict preorder for O(1) LCA")

	// Initial leaf is Normal.Navigating
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Navigating)
	testing.expect(t, default_mode_router_is_in(&r, .Normal))
	testing.expect(t, !default_mode_router_is_in(&r, .Overlay))

	// Zero-allocation check across full transition matrix
	track: mem.Tracking_Allocator
	mem.tracking_allocator_init(&track, context.allocator)
	defer mem.tracking_allocator_destroy(&track)
	prev_alloc := context.allocator
	context.allocator = mem.tracking_allocator(&track)
	defer context.allocator = prev_alloc

	// Navigating <-> Pane_Resize
	testing.expect_value(t, default_mode_router_dispatch(&r, .Enter_Resize), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Pane_Resize)
	testing.expect_value(t, default_mode_router_dispatch(&r, .Enter_Resize), verdandi.Dispatch_Status.Unhandled)
	testing.expect_value(t, default_mode_router_dispatch(&r, .Exit_Resize), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Navigating)

	// Normal.Navigating -> Overlay.Filter_Input -> Overlay.Command_Palette -> Overlay.Modal
	testing.expect_value(t, default_mode_router_dispatch(&r, .Open_Filter), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Filter_Input)
	testing.expect(t, default_mode_router_is_in(&r, .Overlay))

	testing.expect_value(t, default_mode_router_dispatch(&r, .Open_Palette), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Command_Palette)

	testing.expect_value(t, default_mode_router_dispatch(&r, .Open_Modal), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Modal)

	// Modal intentionally traps Open_Palette and Open_Filter
	testing.expect_value(t, default_mode_router_dispatch(&r, .Open_Palette), verdandi.Dispatch_Status.Unhandled)
	testing.expect_value(t, default_mode_router_dispatch(&r, .Open_Filter), verdandi.Dispatch_Status.Unhandled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Modal)

	// Bubbling .Dismiss restores Normal.Navigating via (H*)
	testing.expect_value(t, default_mode_router_dispatch(&r, .Dismiss), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Navigating)

	// Deep History (H*): Pane_Resize -> Overlay.Command_Palette -> .Dismiss restores Pane_Resize
	testing.expect_value(t, default_mode_router_dispatch(&r, .Enter_Resize), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_dispatch(&r, .Open_Palette), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Command_Palette)
	testing.expect_value(t, default_mode_router_dispatch(&r, .Dismiss), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Pane_Resize)

	// Deep History (H*): Pane_Resize -> Filter_Input -> Modal -> .Dismiss still restores Pane_Resize
	testing.expect_value(t, default_mode_router_dispatch(&r, .Open_Filter), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_dispatch(&r, .Open_Modal), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_dispatch(&r, .Dismiss), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Pane_Resize)

	// Reset clears history and returns to Navigating
	testing.expect(t, default_mode_router_reset(&r))
	testing.expect_value(t, default_mode_router_active(&r), UI_Mode_State.Navigating)

	// Rebind repairs machine.def after a by-value copy
	r_copy := r
	default_mode_router_rebind(&r_copy)
	testing.expect(t, r_copy.machine.def == &r_copy.def)
	testing.expect_value(t, default_mode_router_dispatch(&r_copy, .Enter_Resize), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(&r_copy), UI_Mode_State.Pane_Resize)
	// Avoid double-free of shared compiled slices: r owns def, r_copy is a shallow alias for rebind test
	r_copy.def = {}

	// Zero heap allocations during all runtime dispatches
	testing.expect_value(t, track.total_allocation_count, 0)
	for _, entry in track.allocation_map {
		testing.expect(t, false, fmt.tprintf("Unexpected runtime allocation: %v bytes at %v", entry.size, entry.location))
	}
}

@(test)
test_coordinator_mode_router_palette_modal_filter_and_resize_h_star :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)

	core := xitdb.core_memory_init(context.allocator)
	defer _ = xitdb.core_destroy(&core)

	db, db_err := xitdb.database_init(&core)
	testing.expect_value(t, db_err, nil)
	shared := Xitdb_Shared_Handle{db = &db}

	coord: UI_Coordinator_State
	testing.expect(t, ui_coordinator_init(&coord, 80, 24, &shared))
	defer ui_coordinator_destroy(&coord)

	// Enabling is idempotent and boots in Normal.Navigating
	testing.expect(t, ui_coordinator_enable_default_mode_router(&coord))
	testing.expect(t, ui_coordinator_enable_default_mode_router(&coord))
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)

	// Initial frame layout
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)

	// Pin a moment to verify orthogonal `pinned_moment` survives all Overlay/Pane_Resize transitions
	coord.pinned_moment = true
	coord.active_moment_idx = 3

	// 1. Enter Pane_Resize on "main_split" via focus + Enter
	coord.input.wants_focus_id = hash_id("main_split")
	ui_coordinator_flush_frame(&coord)
	testing.expect(t, is_focused(&coord.input, "main_split"))

	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Enter}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, get_scope_submode_by_hash(&coord.input, hash_id("main_split")), u8(Splitter_Submode.Resize))
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Pane_Resize)
	testing.expect(t, coord.pinned_moment, "pinned_moment must stay orthogonal during Pane_Resize")

	// 2. Open Command Palette via Ctrl+P while in Pane_Resize -> Overlay.Command_Palette
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{ch = 'p', ctrl = true}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Command_Palette)
	testing.expect(t, coord.palette_open && coord.palette.is_open)

	// 3. Dismiss Palette via Escape -> (H*) restores Normal.Pane_Resize AND Splitter_Submode.Resize!
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Escape}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Pane_Resize)
	testing.expect(t, !coord.palette_open && !coord.palette.is_open)
	testing.expect(t, is_focused(&coord.input, "main_split"))
	testing.expect_value(t, get_scope_submode_by_hash(&coord.input, hash_id("main_split")), u8(Splitter_Submode.Resize))
	testing.expect(t, coord.pinned_moment, "pinned_moment must survive Palette -> (H*) Pane_Resize")

	// 4. Open Modal while in Pane_Resize -> Ctrl+P and UI_Msg_Palette_Toggle{open=true} are blocked!
	testing.expect_value(t, ui_coordinator_dispatch_mode(&coord, .Open_Modal), verdandi.Dispatch_Status.Handled)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Modal)

	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{ch = 'p', ctrl = true}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Modal)
	testing.expect(t, !coord.palette_open && !coord.palette.is_open, "Ctrl+P must be blocked while in Overlay.Modal")

	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Palette_Toggle{open = true}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Modal)
	testing.expect(t, !coord.palette_open && !coord.palette.is_open)

	// UI_Msg_Palette_Toggle{open = false} must NOT dismiss Overlay.Modal
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Palette_Toggle{open = false}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Modal)

	// Dismiss Modal -> restores Pane_Resize via (H*), then Enter exits resize -> Navigating
	testing.expect_value(t, ui_coordinator_dispatch_mode(&coord, .Dismiss), verdandi.Dispatch_Status.Handled)
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Pane_Resize)

	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Enter}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)

	// 5. Open Palette -> select "Focus Search Filter" (filter.focus) -> reconciles Dismiss before Open_Filter
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Palette_Toggle{open = true}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Command_Palette)

	set_text(&coord.input, coord.palette.input_id, "Focus Search Filter")
	coord.palette.dirty = true
	update_palette_matches(&coord.palette, &coord.input, "Focus Search Filter")
	testing.expect(t, coord.palette.match_count >= 1)

	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Enter}))
	ui_coordinator_flush_frame(&coord)
	testing.expect(t, !coord.palette_open && !coord.palette.is_open)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Filter_Input)
	testing.expect(t, is_focused(&coord.input, "search_box"))

	// 6. Blur search_box via Escape -> reconciles Filter_Input -> Normal.Navigating
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Escape}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)

	// 7. Save workspace, re-open Palette, then load workspace -> mode_router resets to Navigating while pinned_moment persists
	testing.expect(t, save_ui_workspace_to_xitdb(&coord, "mode_ws"))
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Palette_Toggle{open = true}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Command_Palette)

	coord.pinned_moment = false
	testing.expect(t, load_ui_workspace_from_xitdb(&coord, "mode_ws"))
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)
	testing.expect(t, !coord.palette_open && !coord.palette.is_open)
	testing.expect(t, coord.pinned_moment, "Orthogonal pinned_moment must restore from workspace snapshot")

	// 8. Loading workspace while in Pane_Resize clears Splitter_Submode.Resize and stays Navigating after flush_frame
	coord.input.wants_focus_id = hash_id("main_split")
	ui_coordinator_flush_frame(&coord)
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Enter}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Pane_Resize)
	testing.expect(t, load_ui_workspace_from_xitdb(&coord, "mode_ws"))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)

	// 9. Mouse-click into search_box during Pane_Resize preserves (H*) Pane_Resize, and mouse-click blur restores it
	coord.input.wants_focus_id = hash_id("main_split")
	ui_coordinator_flush_frame(&coord)
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Enter}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Pane_Resize)

	sb_rect, sb_ok := get_inner_rect(&coord.layout_ctx, "search_box")
	testing.expect(t, sb_ok)
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Mouse{x = sb_rect.x + 1, y = sb_rect.y, button = 1, action = .Press}))
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Mouse{x = sb_rect.x + 1, y = sb_rect.y, button = 1, action = .Release}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Filter_Input)

	rec_rect, rec_ok := get_inner_rect(&coord.layout_ctx, "records_pane")
	testing.expect(t, rec_ok)
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Mouse{x = rec_rect.x + 1, y = rec_rect.y + 1, button = 1, action = .Press}))
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Mouse{x = rec_rect.x + 1, y = rec_rect.y + 1, button = 1, action = .Release}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Pane_Resize)
}

@(test)
test_coordinator_mode_router_real_confirm_dialog_auto_reconcile :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)

	Dialog_App_State :: struct {
		show_confirm: bool,
		last_result:  Dialog_Result,
	}

	app := Dialog_App_State{show_confirm = true}
	coord: UI_Coordinator_State
	testing.expect(t, ui_coordinator_init(&coord, 80, 24, nil, proc(c: ^UI_Coordinator_State) {
		a := (^Dialog_App_State)(c.user_ptr)
		c.use_widget_pipeline = true
		begin_frame(&c.screen)
		begin_layout(&c.layout_ctx, i32(c.cols), i32(c.rows))
		if container(&c.layout_ctx, "dlg_root", Box_Config{
			dir         = .Column,
			width       = fixed(i32(c.cols)),
			height      = fixed(i32(c.rows)),
			focus_flags = {.Focus_Scope},
			focus_scope = true,
		}) {
			_ = leaf(&c.layout_ctx, "main_pane", 40, 10, Box_Config{
				width       = grow(1),
				height      = grow(1),
				focus_flags = {.Focusable, .Default_Focus},
				focusable   = true,
			})
		}
		if a.show_confirm {
			res := ui_confirm_dialog(&c.layout_ctx, &c.screen, &c.input, "confirm_delete", Confirm_Dialog_Config{
				title   = "Confirm Delete",
				message = "Delete selected record?",
			})
			if res != .Pending {
				a.last_result  = res
				a.show_confirm = false
			}
		}
		end_layout(&c.layout_ctx)
	}))
	defer ui_coordinator_destroy(&coord)
	coord.user_ptr = &app

	testing.expect(t, ui_coordinator_enable_default_mode_router(&coord))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Modal)

	// Confirm via Enter (button activation, NO escape_modal_id / backdrop_clicked_id) -> unmounts modal & dismisses .Modal
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Enter}))
	ui_coordinator_flush_frame(&coord)
	ui_coordinator_flush_frame(&coord)
	testing.expect(t, !app.show_confirm)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)

	// Re-open confirm dialog and dismiss via Escape -> must not boomerang back into .Modal
	app.show_confirm = true
	app.last_result  = .Pending
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Modal)

	transitions_before_esc := coord.mode_router.machine.transition_cnt
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Escape}))
	ui_coordinator_flush_frame(&coord)
	ui_coordinator_flush_frame(&coord)
	testing.expect(t, !app.show_confirm)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)
	testing.expect_value(t, coord.mode_router.machine.transition_cnt, transitions_before_esc + 1)
}

@(test)
test_coordinator_mode_router_spawn_pointer_stability :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)

	core := xitdb.core_memory_init(context.allocator)
	defer _ = xitdb.core_destroy(&core)

	db, db_err := xitdb.database_init(&core)
	testing.expect_value(t, db_err, nil)
	shared := Xitdb_Shared_Handle{db = &db}

	sched := new(actor.Scheduler, context.allocator)
	defer free(sched, context.allocator)
	testing.expect_value(t, actor.scheduler_init(sched, actor.Scheduler_Config{
		num_workers    = 1,
		num_shards     = 1,
		batch_quota    = 256,
		enable_parking = true,
	}, context.allocator), nil)

	// Enable mode_router BEFORE actor.spawn copies UI_Coordinator_State by value
	init_ptr := new(UI_Coordinator_State, context.allocator)
	defer free(init_ptr, context.allocator)
	testing.expect(t, ui_coordinator_init(init_ptr, 80, 24, &shared, nil, context.allocator))
	testing.expect(t, ui_coordinator_enable_default_mode_router(init_ptr))

	ui_actor, s_err := actor.spawn(sched, init_ptr^, ui_coordinator_receive, 1, context.allocator)
	testing.expect_value(t, s_err, nil)
	ui_rebind_internal_slices(&ui_actor.state)
	testing.expect(t, ui_actor.state.mode_router != nil)
	testing.expect(t, ui_actor.state.mode_router.machine.def == &ui_actor.state.mode_router.def)

	ui_pid := actor.pid(ui_actor)
	actor.scheduler_start(sched)
	actor.send(ui_pid, UI_Msg(UI_Msg_Palette_Toggle{open = true}))
	actor.send(ui_pid, UI_Msg(UI_Msg_Frame_Tick{tick_ns = 1}))
	actor.scheduler_wait_idle(sched)

	testing.expect_value(t, default_mode_router_active(ui_actor.state.mode_router), UI_Mode_State.Command_Palette)
	testing.expect(t, ui_actor.state.palette_open)

	ui_coordinator_destroy(&ui_actor.state)
	actor.scheduler_stop_and_destroy(sched)
}

@(test)
test_coordinator_mode_router_programmatic_dispatch_and_mid_burst_modal :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)

	// 1. Programmatic dispatch round-trips + custom filter_widget_id & badge preservation
	coord: UI_Coordinator_State
	testing.expect(t, ui_coordinator_init(&coord, 80, 24, nil))
	defer ui_coordinator_destroy(&coord)

	testing.expect(t, ui_coordinator_enable_default_mode_router(&coord, "search_box"))
	ui_coordinator_flush_frame(&coord)

	// Custom badge styling survives non-transition flush_frame
	custom_fg := rgb(10, 20, 30)
	custom_bg := rgb(200, 150, 50)
	sync_verdandi_mode_badge(&coord.input, &coord.mode_router.machine, show_path = true, fg = custom_fg, bg = custom_bg)
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, coord.input.mode_badge_fg, custom_fg)
	testing.expect_value(t, coord.input.mode_badge_bg, custom_bg)

	// Programmatic .Open_Filter focuses search_box and stays in Filter_Input across flush_frame
	testing.expect_value(t, ui_coordinator_dispatch_mode(&coord, .Open_Filter), verdandi.Dispatch_Status.Handled)
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Filter_Input)
	testing.expect(t, is_focused(&coord.input, "search_box"))

	// Programmatic .Dismiss from Filter_Input leaves search_box and stays Navigating across flush_frame
	testing.expect_value(t, ui_coordinator_dispatch_mode(&coord, .Dismiss), verdandi.Dispatch_Status.Handled)
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)
	testing.expect(t, !is_focused(&coord.input, "search_box"))

	// Programmatic .Enter_Resize -> .Exit_Resize clears Splitter_Submode.Resize and stays Navigating
	coord.input.wants_focus_id = hash_id("main_split")
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, ui_coordinator_dispatch_mode(&coord, .Enter_Resize), verdandi.Dispatch_Status.Handled)
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Pane_Resize)
	testing.expect_value(t, get_scope_submode_by_hash(&coord.input, hash_id("main_split")), u8(Splitter_Submode.Resize))

	// Pane_Resize -> Palette -> "filter.focus" clears Splitter_Submode.Resize on main_split
	testing.expect_value(t, ui_coordinator_dispatch_mode(&coord, .Open_Palette), verdandi.Dispatch_Status.Handled)
	ui_coordinator_flush_frame(&coord)
	set_text(&coord.input, coord.palette.input_id, "Focus Search Filter")
	coord.palette.dirty = true
	update_palette_matches(&coord.palette, &coord.input, "Focus Search Filter")
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Enter}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Filter_Input)
	testing.expect_value(t, get_scope_submode_by_hash(&coord.input, hash_id("main_split")), u8(Splitter_Submode.Navigate))

	// Dismiss Filter_Input -> (H*) restores Pane_Resize -> programmatic .Exit_Resize clears resize submode
	_ = ui_reduce_single_msg(&coord, UI_Msg(UI_Msg_Key{code = .Escape}))
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Pane_Resize)
	testing.expect_value(t, ui_coordinator_dispatch_mode(&coord, .Exit_Resize), verdandi.Dispatch_Status.Handled)
	ui_coordinator_flush_frame(&coord)
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Navigating)
	testing.expect_value(t, get_scope_submode_by_hash(&coord.input, hash_id("main_split")), u8(Splitter_Submode.Navigate))

	// "filter.focus" rejected while in Overlay.Modal must NOT steal wants_focus_id
	testing.expect_value(t, ui_coordinator_dispatch_mode(&coord, .Open_Modal), verdandi.Dispatch_Status.Handled)
	coord.input.wants_focus_id        = 0
	coord.input.triggered_action_id   = hash_id("filter.focus")
	coord.input.triggered_action_name = "filter.focus"
	_ = ui_post_resolve_step(&coord)
	testing.expect_value(t, coord.input.wants_focus_id, u64(0))
	testing.expect_value(t, default_mode_router_active(coord.mode_router), UI_Mode_State.Modal)

	// Custom filter_widget_id survives idempotent re-enable with default arg
	testing.expect(t, ui_coordinator_enable_default_mode_router(&coord, "custom_filter"))
	testing.expect(t, ui_coordinator_enable_default_mode_router(&coord))
	testing.expect_value(t, coord.mode_router.ctx.filter_widget_id, "custom_filter")

	// 2. Coalesced mid-burst [Enter opens modal, Ctrl+P] must reconcile .Modal mid-burst and block palette
	Burst_App :: struct {
		modal_open: bool,
	}
	bapp: Burst_App
	bcoord: UI_Coordinator_State
	testing.expect(t, ui_coordinator_init(&bcoord, 80, 24, nil, proc(c: ^UI_Coordinator_State) {
		a := (^Burst_App)(c.user_ptr)
		c.use_widget_pipeline = true
		begin_frame(&c.screen)
		begin_layout(&c.layout_ctx, i32(c.cols), i32(c.rows))
		if container(&c.layout_ctx, "burst_root", Box_Config{
			dir         = .Column,
			width       = fixed(i32(c.cols)),
			height      = fixed(i32(c.rows)),
			focus_flags = {.Focus_Scope},
			focus_scope = true,
		}) {
			_ = ui_button(&c.layout_ctx, &c.screen, "open_modal_btn", Button_Spec{
				label       = "Open Modal",
				focus_flags = {.Focusable, .Default_Focus},
			})
		}
		if was_activated(&c.input, "open_modal_btn") {
			a.modal_open = true
		}
		if a.modal_open {
			_ = ui_confirm_dialog(&c.layout_ctx, &c.screen, &c.input, "burst_confirm", Confirm_Dialog_Config{
				title   = "Burst Modal",
				message = "Blocks palette mid-burst",
			})
		}
		c.palette.is_open = c.palette_open
		if c.palette.is_open {
			ui_command_palette(&c.layout_ctx, &c.screen, &c.input, &c.palette, 50, 6)
		}
		end_layout(&c.layout_ctx)
	}))
	defer ui_coordinator_destroy(&bcoord)
	bcoord.user_ptr = &bapp
	testing.expect(t, ui_coordinator_enable_default_mode_router(&bcoord))
	ui_coordinator_flush_frame(&bcoord)

	// Queue Enter (opens modal) + Ctrl+P (palette toggle) in a single coalesced burst
	_ = ui_reduce_single_msg(&bcoord, UI_Msg(UI_Msg_Key{code = .Enter}))
	_ = ui_reduce_single_msg(&bcoord, UI_Msg(UI_Msg_Key{ch = 'p', ctrl = true}))
	ui_coordinator_flush_frame(&bcoord)
	testing.expect(t, bapp.modal_open)
	testing.expect_value(t, default_mode_router_active(bcoord.mode_router), UI_Mode_State.Modal)
	testing.expect(t, !bcoord.palette_open && !bcoord.palette.is_open, "Mid-burst Ctrl+P must be blocked after modal opens")
	testing.expect_value(t, bcoord.mode_router.machine.transition_cnt, u64(2))
}
