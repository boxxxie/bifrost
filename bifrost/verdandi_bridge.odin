package bifrost

import "base:intrinsics"
import "core:unicode/utf8"
import verdandi "verdandi:."
import xitdb "xitdb:."

// =============================================================================
// Layer 1: Generic `verdandi` HFSM Mode Bridge (Zero-Allocation)
// =============================================================================

BI_VERDANDI_ROOT_KEY :: "__bifrost_verdandi"

// Unavailable action display policy for `verdandi` bridge bindings and state rules.
// Zero value is `.Hidden` so omitted struct fields never leave unavailable actions `.Enabled`.
Verdandi_Unavailable_Policy :: enum u8 {
	Hidden = 0,
	Disabled_Dimmed,
}

// Maps a Bifrost keymap action (`action_name` or pre-hashed `action_id`) to a `verdandi` event.
Verdandi_Action_Binding :: struct($Event_ID: typeid) where intrinsics.type_is_enum(Event_ID) {
	action_name: string,
	action_id:   u64,
	event:       Event_ID,
	unavailable: Verdandi_Unavailable_Policy,
}

// Declarative state-based availability gate for non-transition Bifrost actions.
// Leave `require_state` or `forbid_state` as `State_ID(0)` (`.None`) to omit that check.
Verdandi_State_Action_Rule :: struct($State_ID: typeid) where intrinsics.type_is_enum(State_ID) {
	action_name:   string,
	action_id:     u64,
	require_state: State_ID,
	forbid_state:  State_ID,
	unavailable:   Verdandi_Unavailable_Policy,
}

// Refactor-safe name-based HFSM snapshot marshaled to/from `xitdb`.
Verdandi_Persisted_State :: struct {
	active_state: string,
	history:      []verdandi.History_Entry,
}

@(private="file")
unavailable_policy_to_availability :: proc "contextless" (policy: Verdandi_Unavailable_Policy) -> Action_Availability {
	return .Disabled_Dimmed if policy == .Disabled_Dimmed else .Hidden
}

@(private="file")
resolve_verdandi_action_id :: proc(action_id: u64, action_name: string) -> u64 {
	if action_id != 0 {
		return action_id
	}
	if len(action_name) > 0 {
		return hash_id(action_name)
	}
	return 0
}

@(private="file")
append_utf8_truncated :: proc "contextless" (dst: []u8, pos: ^int, src: string) -> (truncated: bool) {
	if pos == nil || pos^ >= len(dst) || len(src) == 0 {
		return pos != nil && pos^ >= len(dst) && len(src) > 0
	}
	i := 0
	for i < len(src) {
		_, rune_len := utf8.decode_rune_in_string(src[i:])
		step := max(1, rune_len)
		if i + step > len(src) {
			step = len(src) - i
		}
		if pos^ + step > len(dst) {
			return true
		}
		copy(dst[pos^:pos^ + step], src[i:i + step])
		pos^ += step
		i += step
	}
	return false
}

// Routes `inp.triggered_action_id` into `verdandi.dispatch` via `bindings` with an explicit payload.
// When `consume_on_handled` is true and `status == .Handled`, clears the triggered action
// fields on `inp` so downstream handlers do not double-dispatch the same key press.
dispatch_verdandi_triggered_action_with_payload :: proc(
	inp: ^Input_State,
	m: ^verdandi.Machine($State_ID, $Event_ID, $Ctx, $Payload),
	ctx: ^Ctx,
	bindings: []Verdandi_Action_Binding(Event_ID),
	payload: Payload,
	consume_on_handled := true,
) -> (ev: Event_ID, status: verdandi.Dispatch_Status, matched: bool) {
	if inp == nil || m == nil || inp.triggered_action_id == 0 {
		return {}, .Unhandled, false
	}

	act_id := inp.triggered_action_id
	for b in bindings {
		if resolve_verdandi_action_id(b.action_id, b.action_name) != act_id {
			continue
		}
		status = verdandi.dispatch(m, ctx, b.event, payload)
		if consume_on_handled && status == .Handled {
			inp.triggered_action_id   = 0
			inp.triggered_action_name = ""
			inp.has_triggered_enum    = false
			inp.triggered_enum_val    = 0
		}
		return b.event, status, true
	}

	return {}, .Unhandled, false
}

// Routes `inp.triggered_action_id` into `verdandi.dispatch` using a zero-initialized `Payload`.
dispatch_verdandi_triggered_action_bare :: proc(
	inp: ^Input_State,
	m: ^verdandi.Machine($State_ID, $Event_ID, $Ctx, $Payload),
	ctx: ^Ctx,
	bindings: []Verdandi_Action_Binding(Event_ID),
	consume_on_handled := true,
) -> (ev: Event_ID, status: verdandi.Dispatch_Status, matched: bool) {
	return dispatch_verdandi_triggered_action_with_payload(inp, m, ctx, bindings, Payload{}, consume_on_handled)
}

dispatch_verdandi_triggered_action :: proc{
	dispatch_verdandi_triggered_action_with_payload,
	dispatch_verdandi_triggered_action_bare,
}

// Synchronizes `Action_Spec.availability` on `inp` for every action in `bindings` using
// `verdandi.available_events` (zero heap allocations; guards are evaluated with zero `Payload{}`).
// Mutates `spec.availability` directly without clobbering custom `spec.avail_proc` callbacks.
sync_verdandi_availability :: proc(
	inp: ^Input_State,
	m: ^verdandi.Machine($State_ID, $Event_ID, $Ctx, $Payload),
	ctx: ^Ctx,
	bindings: []Verdandi_Action_Binding(Event_ID),
	check_guards := true,
) {
	if inp == nil || m == nil || m.def == nil || !m.def.compiled || len(bindings) == 0 {
		return
	}

	avail_buf: [len(Event_ID)]Event_ID
	avail_events := verdandi.available_events(m, ctx, avail_buf[:], check_guards)
	enabled: [Event_ID]bool
	for ev in avail_events {
		enabled[ev] = true
	}

	for b in bindings {
		act_id := resolve_verdandi_action_id(b.action_id, b.action_name)
		if act_id == 0 {
			continue
		}
		target_avail := Action_Availability.Enabled if enabled[b.event] else unavailable_policy_to_availability(b.unavailable)
		for i := 0; i < inp.action_spec_cnt; i += 1 {
			if inp.action_specs[i].action_id == act_id {
				inp.action_specs[i].availability = target_avail
			}
		}
	}
}

// Synchronizes `Action_Spec.availability` on `inp` for non-transition actions based on
// `O(1)` `verdandi.is_in_state` ancestry checks (`require_state` / `forbid_state`).
// Mutates `spec.availability` directly without clobbering custom `spec.avail_proc` callbacks.
sync_verdandi_state_actions :: proc(
	inp: ^Input_State,
	m: ^verdandi.Machine($State_ID, $Event_ID, $Ctx, $Payload),
	rules: []Verdandi_State_Action_Rule(State_ID),
) {
	if inp == nil || m == nil || m.def == nil || !m.def.compiled || len(rules) == 0 {
		return
	}

	for r in rules {
		act_id := resolve_verdandi_action_id(r.action_id, r.action_name)
		if act_id == 0 {
			continue
		}
		allowed := true
		if r.require_state != State_ID(0) && !verdandi.is_in_state(m, r.require_state) {
			allowed = false
		}
		if allowed && r.forbid_state != State_ID(0) && verdandi.is_in_state(m, r.forbid_state) {
			allowed = false
		}
		target_avail := Action_Availability.Enabled if allowed else unavailable_policy_to_availability(r.unavailable)
		for i := 0; i < inp.action_spec_cnt; i += 1 {
			if inp.action_specs[i].action_id == act_id {
				inp.action_specs[i].availability = target_avail
			}
		}
	}
}

// Projects the active `verdandi` leaf label (or full root-to-leaf path when `show_path` is true)
// into `inp.mode_badge_buf` with zero heap allocations and UTF-8-safe truncation.
sync_verdandi_mode_badge :: proc(
	inp: ^Input_State,
	m: ^verdandi.Machine($State_ID, $Event_ID, $Ctx, $Payload),
	show_path := false,
	sep := " / ",
	fg: Color = {},
	bg: Color = {},
) {
	if inp == nil {
		return
	}
	if m == nil || m.def == nil || !m.def.compiled || m.active_leaf == State_ID(0) {
		inp.mode_badge_len = 0
		inp.mode_badge_fg  = {}
		inp.mode_badge_bg  = {}
		return
	}

	path_buf: [verdandi.MAX_DEPTH]State_ID
	path := verdandi.active_path(m, path_buf[:])
	if len(path) == 0 {
		inp.mode_badge_len = 0
		inp.mode_badge_fg  = {}
		inp.mode_badge_bg  = {}
		return
	}

	pos := 0
	if !show_path {
		leaf := path[len(path) - 1]
		lbl := m.def.states[leaf].label
		if len(lbl) == 0 {
			lbl, _ = verdandi.state_name(leaf)
		}
		append_utf8_truncated(inp.mode_badge_buf[:], &pos, lbl)
	} else {
		for s, idx in path {
			if idx > 0 {
				if append_utf8_truncated(inp.mode_badge_buf[:], &pos, sep) {
					break
				}
			}
			lbl := m.def.states[s].label
			if len(lbl) == 0 {
				lbl, _ = verdandi.state_name(s)
			}
			if append_utf8_truncated(inp.mode_badge_buf[:], &pos, lbl) {
				break
			}
		}
	}

	inp.mode_badge_len = pos
	inp.mode_badge_fg  = fg
	inp.mode_badge_bg  = bg
}

// Persists a `verdandi.Machine`'s active state and composite history into `xitdb` by enum name
// via `verdandi.snapshot_names` (refactor-safe across enum reordering).
save_verdandi_state_to_xitdb :: proc(
	db: ^xitdb.Database,
	key: string,
	m: ^verdandi.Machine($State_ID, $Event_ID, $Ctx, $Payload),
) -> bool {
	if db == nil || m == nil {
		return false
	}

	hist_buf: [len(State_ID)]verdandi.History_Entry
	active_name, history, snap_ok := verdandi.snapshot_names(m, hist_buf[:])
	if !snap_ok {
		return false
	}

	resolved_key := key if len(key) > 0 else "default"
	Tx_Ctx :: struct {
		key:  string,
		snap: Verdandi_Persisted_State,
	}
	tx_ctx := Tx_Ctx{
		key  = resolved_key,
		snap = Verdandi_Persisted_State{
			active_state = active_name,
			history      = history,
		},
	}

	tx := xitdb.tx_init(db, -1, false, context.temp_allocator)
	xitdb.tx_with_cursor(&tx, proc(cursor: ^xitdb.Write_Cursor, raw: rawptr) -> xitdb.Error {
		c := (^Tx_Ctx)(raw)
		steps := [2]xitdb.Path_Step{xitdb.hm(BI_VERDANDI_ROOT_KEY), xitdb.hm(c.key)}
		target := xitdb.write_steps_cursor(cursor^, steps[:]) or_return
		return xitdb.marshal(&target, c.snap)
	}, &tx_ctx)
	_, err := xitdb.tx_commit(&tx)
	return err == nil
}

// Restores a `verdandi.Machine`'s active state and composite history from `xitdb` by enum name
// via `verdandi.hydrate_by_name`. Unmarshals transiently on `context.temp_allocator` because
// `hydrate_by_name` retains no string slices.
@(require_results)
load_verdandi_state_from_xitdb :: proc(
	db: ^xitdb.Database,
	key: string,
	m: ^verdandi.Machine($State_ID, $Event_ID, $Ctx, $Payload),
	def: ^verdandi.Definition(State_ID, Event_ID, Ctx, Payload),
) -> (err: verdandi.Hydrate_Error, found: bool) {
	if db == nil {
		return .None, false
	}

	resolved_key := key if len(key) > 0 else "default"
	moment_cur, _, m_err := xitdb_open_moment_cursor(db, -1)
	if m_err != nil {
		return .None, false
	}
	steps := [2]xitdb.Path_Step{xitdb.hm(BI_VERDANDI_ROOT_KEY), xitdb.hm(resolved_key)}
	state_maybe, r_err := xitdb.read_steps_cursor(moment_cur, steps[:])
	if r_err != nil {
		return .None, false
	}
	state_cur, exists := state_maybe.?
	if !exists {
		return .None, false
	}

	parsed, u_err := xitdb.unmarshal(Verdandi_Persisted_State, state_cur, context.temp_allocator)
	if u_err != nil {
		return .Invalid_Active_State, true
	}

	return verdandi.hydrate_by_name(m, def, parsed.active_state, parsed.history), true
}
