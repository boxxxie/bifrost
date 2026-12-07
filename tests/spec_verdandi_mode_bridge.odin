package bifrost_tests

import "core:testing"
import "../bifrost"
import verdandi "verdandi:."

// =============================================================================
// Layer 1: Executable Specifications — Generic `verdandi` Bridge & Mode Router
// =============================================================================

@(private="file")
ATDD_App_State :: enum u8 {
	None = 0,
	Browse,
	List,
	Detail,
}

@(private="file")
ATDD_App_Event :: enum u8 {
	Open_Detail,
	Back,
	Export,
}

@(private="file")
ATDD_App_Ctx :: struct {
	can_export: bool,
}

@(test)
@(scenario)
spec_verdandi_mode_badge_and_palette_availability_render_to_vt :: proc(t: ^testing.T) {
	s := scenario(t, w = 84, h = 18)

	spec := verdandi.Spec(ATDD_App_State, ATDD_App_Event, ATDD_App_Ctx, verdandi.No_Payload){
		initial = .Browse,
		states  = #partial {
			.Browse = {initial = .List, label = "BROWSE"},
			.List   = {parent = .Browse, label = "LIST"},
			.Detail = {parent = .Browse, label = "DETAIL"},
		},
		rules = {
			{from = .List, on = .Open_Detail, to = .Detail},
			{from = .Detail, on = .Back, to = .List},
			{
				from  = .Browse,
				on    = .Export,
				to    = .Detail,
				guard = proc(ctx: ^ATDD_App_Ctx, _p: verdandi.No_Payload) -> bool {
					return ctx != nil && ctx.can_export
				},
			},
		},
	}

	def: verdandi.Definition(ATDD_App_State, ATDD_App_Event, ATDD_App_Ctx, verdandi.No_Payload)
	then.verdandi_ok(verdandi.compile(&def, spec) == nil, "Expected verdandi.compile to succeed")
	defer verdandi.destroy_definition(&def)

	ctx := ATDD_App_Ctx{can_export = false}
	m: verdandi.Machine(ATDD_App_State, ATDD_App_Event, ATDD_App_Ctx, verdandi.No_Payload)
	then.verdandi_ok(verdandi.init(&m, &def, &ctx) == .Handled, "Expected verdandi.init to be Handled")

	cp: bifrost.Command_Palette
	bifrost.command_palette_init(&cp, &s.input)
	_ = bifrost.register_action_spec(&s.input, &cp, bifrost.Action_Spec{
		action_name = "item.detail",
		chord_spec  = "d",
		label       = "Open Detail",
		desc        = "Detail",
		show_in_bar = true,
	})
	_ = bifrost.register_action_spec(&s.input, &cp, bifrost.Action_Spec{
		action_name = "item.back",
		chord_spec  = "b",
		label       = "Back To List",
		desc        = "Back",
		show_in_bar = true,
	})
	_ = bifrost.register_action_spec(&s.input, &cp, bifrost.Action_Spec{
		action_name = "item.export",
		chord_spec  = "e",
		label       = "Export Item",
		desc        = "Export",
		show_in_bar = true,
	})

	bindings := []bifrost.Verdandi_Action_Binding(ATDD_App_Event){
		{action_name = "item.detail", event = .Open_Detail},
		{action_name = "item.back", event = .Back},
		{action_name = "item.export", event = .Export, unavailable = .Disabled_Dimmed},
	}

	bifrost.sync_verdandi_availability(&s.input, &m, &ctx, bindings)
	bifrost.sync_verdandi_mode_badge(&s.input, &m, show_path = false)

	// 1. Idle frame renders `[LIST]` badge in the VT hint bar and omits hidden `Back`
	upon.rendering_frame(proc(lctx: ^bifrost.Layout_Context, scr: ^bifrost.Screen) {
		sc := current_scenario()
		if bifrost.container(lctx, "v_root", bifrost.Box_Config{dir = .Column, width = bifrost.fixed(84), height = bifrost.fixed(18)}) {
			_ = bifrost.leaf(lctx, "v_body", 84, 16, bifrost.Box_Config{width = bifrost.grow(1), height = bifrost.grow(1), focus_flags = {.Focusable, .Default_Focus}, focusable = true})
			_ = bifrost.ui_key_hint_bar(lctx, scr, &sc.input, "v_hints")
		}
	})
	then.vt_contains_text("[LIST]")
	then.vt_contains_text("Detail")
	then.vt_contains_text("Back", false)

	// 2. Command Palette rendered to VT omits `.Hidden` ("Back To List") and dims `.Disabled_Dimmed` ("Export Item")
	cp.is_open = true
	s.input.event_userdata = &cp
	defer s.input.event_userdata = nil
	upon.rendering_frame(proc(lctx: ^bifrost.Layout_Context, scr: ^bifrost.Screen) {
		sc := current_scenario()
		pal := (^bifrost.Command_Palette)(sc.input.event_userdata)
		if bifrost.container(lctx, "v_root", bifrost.Box_Config{dir = .Column, width = bifrost.fixed(84), height = bifrost.fixed(18)}) {
			_ = bifrost.leaf(lctx, "v_body", 84, 17, bifrost.Box_Config{width = bifrost.grow(1), height = bifrost.grow(1)})
			_ = bifrost.ui_key_hint_bar(lctx, scr, &sc.input, "v_hints")
		}
		bifrost.ui_command_palette(lctx, scr, &sc.input, pal, 54, 6)
	})
	then.vt_contains_text("Open Detail")
	then.vt_contains_text("Export Item")
	then.vt_contains_text("Back To List", false)
	then.vt_text_style_has("Open Detail", .Dim, false)
	then.vt_text_style_has("Export Item", .Dim, true)
}

@(test)
@(scenario)
spec_actor_coordinator_default_mode_router_palette_modal_and_pinned_moment :: proc(t: ^testing.T) {
	_ = actor_scenario(t, w = 100, h = 24, num_workers = 2, active_collection = "$records")

	given.default_mode_router()

	upon.worker_committing_batch("$records", "rec", 1, 8, true, "m0")
	upon.worker_committing_batch("$records", "rec", 9, 8, true, "m1")
	upon.ticking_ui_frame(1)

	then.ui_mode_is(.Navigating)
	then.ui_screen_contains_text("[NAV]")

	// Pin Moment @0 orthogonally
	upon.sending_ui_msg(bifrost.UI_Msg(bifrost.UI_Msg_Select_Moment{moment_idx = 0, pin = true}))
	upon.ticking_ui_frame(2)
	then.ui_active_moment_is(0, 1, true)
	then.ui_screen_contains_text("PINNED @0")

	// Open Command Palette via Ctrl+P
	upon.sending_ui_key(.Rune, 'p', ctrl = true)
	upon.ticking_ui_frame(3)
	then.ui_mode_is(.Command_Palette)
	then.ui_palette_open_is(true)
	then.ui_screen_contains_text("Command Palette")

	// Dismiss via Escape -> returns to Normal.Navigating and preserves orthogonal PINNED @0
	upon.sending_ui_key(.Escape)
	upon.ticking_ui_frame(4)
	then.ui_mode_is(.Navigating)
	then.ui_palette_open_is(false)
	then.ui_screen_omits_text("Command Palette")
	then.ui_screen_contains_text("PINNED @0")

	// Open Modal -> Ctrl+P is blocked while in Overlay.Modal
	upon.dispatching_ui_mode(.Open_Modal)
	upon.sending_ui_key(.Rune, 'p', ctrl = true)
	upon.ticking_ui_frame(5)
	then.ui_mode_is(.Modal)
	then.ui_palette_open_is(false)
	then.ui_screen_omits_text("Command Palette")

	// Dismiss Modal -> returns to Navigating with PINNED @0 intact
	upon.dispatching_ui_mode(.Dismiss)
	upon.ticking_ui_frame(6)
	then.ui_mode_is(.Navigating)
	then.ui_screen_contains_text("PINNED @0")
}
