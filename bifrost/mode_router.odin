package bifrost

import verdandi "verdandi:."

// =============================================================================
// Layer 2: Optional Default UI Mode Router (`package verdandi` HFSM Preset)
// =============================================================================

// Strict preorder hierarchy (`parent < child`) for O(1) bitmask LCA in `package verdandi`.
UI_Mode_State :: enum u8 {
	None = 0,
	Normal,
	Navigating,
	Pane_Resize,
	Overlay,
	Filter_Input,
	Command_Palette,
	Modal,
}

// Concrete UI interaction mode events (no `.None` sentinel so `verdandi.validate` reports 0 unused events).
UI_Mode_Event :: enum u8 {
	Enter_Resize,
	Exit_Resize,
	Open_Filter,
	Open_Palette,
	Open_Modal,
	Dismiss,
}

// Context carried by `Default_UI_Mode_Router` for imperative widget reconciliation.
UI_Mode_Ctx :: struct {
	resize_splitter_id: u64,
	modal_capture_id:   u64,
	filter_widget_id:   string,
	filter_widget_hash: u64,
}

// Opt-in top-level TUI interaction mode router backed by `package verdandi`.
// Owns its compiled `Definition` and per-instance `Machine` cleanly (zero runtime allocations).
Default_UI_Mode_Router :: struct {
	def:         verdandi.Definition(UI_Mode_State, UI_Mode_Event, UI_Mode_Ctx, verdandi.No_Payload),
	machine:     verdandi.Machine(UI_Mode_State, UI_Mode_Event, UI_Mode_Ctx, verdandi.No_Payload),
	ctx:         UI_Mode_Ctx,
	initialized: bool,
}

// Compiles the default UI mode topology and initializes `r.machine` in `Normal.Navigating`.
default_mode_router_init :: proc(
	r: ^Default_UI_Mode_Router,
	allocator := context.allocator,
	filter_widget_id := "search_box",
) -> bool {
	if r == nil {
		return false
	}

	spec := verdandi.Spec(UI_Mode_State, UI_Mode_Event, UI_Mode_Ctx, verdandi.No_Payload){
		initial = .Normal,
		states  = #partial {
			.Normal          = {initial = .Navigating, label = "NORMAL"},
			.Navigating      = {parent = .Normal, label = "NAV"},
			.Pane_Resize     = {parent = .Normal, label = "RESIZE"},
			.Overlay         = {initial = .Command_Palette, label = "OVERLAY"},
			.Filter_Input    = {parent = .Overlay, label = "FILTER"},
			.Command_Palette = {parent = .Overlay, label = "PALETTE"},
			.Modal           = {parent = .Overlay, label = "MODAL"},
		},
		rules = {
			{from = .Navigating, on = .Enter_Resize, to = .Pane_Resize},
			{from = .Pane_Resize, on = .Exit_Resize, to = .Navigating},
			{from = .Normal, on = .Open_Filter, to = .Filter_Input},
			{from = .Normal, on = .Open_Palette, to = .Command_Palette},
			{from = .Filter_Input, on = .Open_Palette, to = .Command_Palette},
			{from = .Normal, on = .Open_Modal, to = .Modal},
			{from = .Command_Palette, on = .Open_Modal, to = .Modal},
			{from = .Filter_Input, on = .Open_Modal, to = .Modal},
			{from = .Overlay, on = .Dismiss, to = .Normal, history = .Deep},
		},
	}

	if err := verdandi.compile(&r.def, spec, allocator); err != nil {
		r.initialized = false
		return false
	}

	r.ctx = UI_Mode_Ctx{
		filter_widget_id   = filter_widget_id,
		filter_widget_hash = hash_id(filter_widget_id) if len(filter_widget_id) > 0 else 0,
	}
	if verdandi.init(&r.machine, &r.def, &r.ctx) != .Handled {
		verdandi.destroy_definition(&r.def)
		r.initialized = false
		return false
	}
	r.initialized = true
	return true
}

// Repairs `r.machine.def` after a by-value struct move for standalone `Default_UI_Mode_Router` owners.
default_mode_router_rebind :: proc "contextless" (r: ^Default_UI_Mode_Router) {
	if r == nil || !r.initialized {
		return
	}
	r.machine.def = &r.def
}

// Resets an initialized mode router back to `Normal.Navigating` and clears ephemeral history.
default_mode_router_reset :: proc(r: ^Default_UI_Mode_Router) -> bool {
	if r == nil || !r.initialized {
		return false
	}
	r.ctx.resize_splitter_id = 0
	r.ctx.modal_capture_id   = 0
	return verdandi.init(&r.machine, &r.def, &r.ctx) == .Handled
}

// Releases the compiled `verdandi.Definition` and zeroes `r`.
default_mode_router_destroy :: proc(r: ^Default_UI_Mode_Router) {
	if r == nil {
		return
	}
	verdandi.destroy_definition(&r.def)
	r^ = {}
}

// Dispatches an interaction mode event into `r.machine`.
default_mode_router_dispatch :: proc(r: ^Default_UI_Mode_Router, ev: UI_Mode_Event) -> verdandi.Dispatch_Status {
	if r == nil || !r.initialized {
		return .Unhandled
	}
	return verdandi.dispatch(&r.machine, &r.ctx, ev)
}

// O(1) ancestry check against the current mode state.
default_mode_router_is_in :: proc(r: ^Default_UI_Mode_Router, state: UI_Mode_State) -> bool {
	if r == nil || !r.initialized {
		return false
	}
	return verdandi.is_in_state(&r.machine, state)
}

// Returns the active leaf `UI_Mode_State` (or `.None` if uninitialized).
default_mode_router_active :: proc "contextless" (r: ^Default_UI_Mode_Router) -> UI_Mode_State {
	if r == nil || !r.initialized {
		return .None
	}
	return r.machine.active_leaf
}
