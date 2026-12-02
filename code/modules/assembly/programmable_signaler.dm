#define SIGNALER_BOARD_MAX_CHIPS 16
#define SIGNALER_BOARD_MAX_LINKS 40
#define SIGNALER_BOARD_PULSES_PER_SECOND 20
#define SIGNALER_BOARD_WIDTH 720
#define SIGNALER_BOARD_HEIGHT 560

/obj/item/assembly/signaler/programmable
	name = "programmable signaler"
	desc = "A controller that mounts inside a machine's wire panel. Chips on its board are wired together to pulse the machine's wires. Its socket takes a proximity sensor or timer."
	materials = list(MAT_METAL = 1000, MAT_GLASS = 500)
	var/datum/wires/panel
	var/obj/item/assembly/input_device
	/// Wire colours clipped to the board
	var/list/outputs = list()
	/// Chips on the board, keyed by their id as text
	var/list/chips = list()
	/// Links between chips: each is list(from chip id, output pin, to chip id, input pin)
	var/list/links = list()
	var/next_chip_id = 1
	var/armed = FALSE
	var/program_status = "Ready"
	/// The world second whose pulses are being counted
	var/pulse_second = 0
	/// Chip pulses so far this second, for the overload cut-off
	var/pulses_this_second = 0

/obj/item/assembly/signaler/programmable/Destroy()
	unmount()
	clear_input()
	QDEL_LIST_ASSOC_VAL(chips)
	links.Cut()
	return ..()

/obj/item/assembly/signaler/programmable/Moved(atom/oldloc, dir, forced = FALSE)
	. = ..()
	if(panel && loc != panel.holder)
		unmount()

/obj/item/assembly/signaler/programmable/activate()
	SHOULD_CALL_PARENT(FALSE)
	trigger("button", "Manual")

/obj/item/assembly/signaler/programmable/activate_self(mob/user)
	to_chat(user, SPAN_NOTICE("Mount [src] through a machine's wire panel to edit its board."))
	return ITEM_INTERACT_COMPLETE

/obj/item/assembly/signaler/programmable/signal_callback(relay_depth = 0)
	if(relay_depth <= SIGNALER_PROGRAM_RADIO_DEPTH)
		trigger("radio_in", "radio", relay_depth)

/obj/item/assembly/signaler/programmable/proc/unmount()
	if(!panel)
		return
	var/datum/wires/old_panel = panel
	panel = null
	old_panel.programmable_signaler = null
	outputs.Cut()
	armed = FALSE
	reset_board("Unmounted")
	update_input_host()
	SStgui.update_uis(old_panel)

/obj/item/assembly/signaler/programmable/proc/install_input(obj/item/assembly/input)
	input_device = input
	RegisterSignal(input, COMSIG_ASSEMBLY_PULSED, PROC_REF(on_input_pulse))
	RegisterSignal(input, list(COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING), PROC_REF(on_input_removed))
	update_input_host()

/obj/item/assembly/signaler/programmable/proc/clear_input()
	var/obj/item/assembly/input = input_device
	if(!input)
		return
	input_device = null
	UnregisterSignal(input, list(COMSIG_ASSEMBLY_PULSED, COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING))
	var/obj/item/assembly/prox_sensor/proximity = input
	if(istype(proximity) && !QDELING(proximity) && !QDELETED(proximity.proximity_monitor))
		proximity.proximity_monitor.set_host(proximity, proximity)
	return input

/obj/item/assembly/signaler/programmable/proc/update_input_host()
	var/obj/item/assembly/prox_sensor/proximity = input_device
	if(istype(proximity))
		if(QDELETED(proximity.proximity_monitor))
			proximity.proximity_monitor = new(proximity, proximity.scanning ? 1 : 0, FALSE)
		var/atom/host = panel ? panel.holder : src
		proximity.proximity_monitor.set_host(host, proximity)

/obj/item/assembly/signaler/programmable/proc/on_input_removed(obj/item/assembly/source)
	SIGNAL_HANDLER
	if(source.loc != src || QDELING(source))
		clear_input()
		set_status("Input removed")

/obj/item/assembly/signaler/programmable/proc/on_input_pulse(obj/item/assembly/source)
	SIGNAL_HANDLER
	if(source.loc == src)
		INVOKE_ASYNC(src, PROC_REF(trigger), "sensor", source.name)

/// Fires every trigger chip of `chip_type` (or only `only_chip`); TRUE if one fired
/obj/item/assembly/signaler/programmable/proc/trigger(chip_type, source, relay_depth = 0, datum/signaler_chip/only_chip)
	if(!panel || !armed || QDELETED(panel.holder) || loc != panel.holder)
		return FALSE
	var/fired = FALSE
	for(var/chip_id in chips)
		var/datum/signaler_chip/chip = chips[chip_id]
		if(chip.chip_type != chip_type || (only_chip && chip != only_chip))
			continue
		if(!spend_pulse())
			break
		if(!fired)
			set_status("Triggered by [source]")
		fired = TRUE
		chip.fire("out", relay_depth)
	return fired

/// Delivers a pulse from `chip`'s output pin `pin` to every chip linked to it
/obj/item/assembly/signaler/programmable/proc/fire_pin(datum/signaler_chip/chip, pin, relay_depth)
	for(var/list/link as anything in links)
		if(!armed || !panel)
			return
		if(link[1] != chip.id || link[2] != pin)
			continue
		var/datum/signaler_chip/target = chips["[link[3]]"]
		if(!target || !spend_pulse())
			continue
		target.receive(link[4], relay_depth)

/// Counts one chip pulse; FALSE once the board has made too many this second, which also clears waiting pulses
/obj/item/assembly/signaler/programmable/proc/spend_pulse()
	var/second = round(world.time / (1 SECONDS))
	if(second != pulse_second)
		pulse_second = second
		pulses_this_second = 0
	if(++pulses_this_second <= SIGNALER_BOARD_PULSES_PER_SECOND)
		return TRUE
	if(pulses_this_second == SIGNALER_BOARD_PULSES_PER_SECOND + 1)
		reset_board("Overloaded: more than [SIGNALER_BOARD_PULSES_PER_SECOND] pulses in a second")
	return FALSE

/// Clears waiting pulses and chip states, and shows `status`
/obj/item/assembly/signaler/programmable/proc/reset_board(status)
	for(var/chip_id in chips)
		var/datum/signaler_chip/chip = chips[chip_id]
		chip.reset_state()
	set_status(status)

/obj/item/assembly/signaler/programmable/proc/set_status(status)
	program_status = status
	if(panel)
		SStgui.update_uis(panel)

/obj/item/assembly/signaler/programmable/proc/count_chips(chip_type)
	. = 0
	for(var/chip_id in chips)
		var/datum/signaler_chip/chip = chips[chip_id]
		if(chip.chip_type == chip_type)
			.++

/// Chip types by key, and what the board's window needs to draw each one
/obj/item/assembly/signaler/programmable/proc/chip_catalog()
	var/static/list/catalog
	if(catalog)
		return catalog
	catalog = list()
	for(var/datum/signaler_chip/chip_path as anything in subtypesof(/datum/signaler_chip))
		var/datum/signaler_chip/chip = new chip_path
		catalog[chip.chip_type] = list(
			"path" = chip_path,
			"type" = chip.chip_type,
			"name" = chip.name,
			"desc" = chip.desc,
			"category" = chip.category,
			"inputs" = chip.inputs,
			"outputs" = chip.outputs,
			"max" = chip.max_per_board
		)
		qdel(chip)
	return catalog

/obj/item/assembly/signaler/programmable/proc/add_chip(chip_type, x, y)
	var/list/entry = chip_catalog()[chip_type]
	if(!entry || length(chips) >= SIGNALER_BOARD_MAX_CHIPS)
		return FALSE
	if(entry["max"] && count_chips(chip_type) >= entry["max"])
		return FALSE
	var/chip_path = entry["path"]
	var/datum/signaler_chip/chip = new chip_path
	chip.board = src
	chip.id = next_chip_id++
	place_chip(chip, x, y)
	chips["[chip.id]"] = chip
	if(istype(chip, /datum/signaler_chip/pulse_wire) && length(outputs))
		chip.set_setting("color", outputs[1])
	update_receiving()
	return chip

/obj/item/assembly/signaler/programmable/proc/remove_chip(chip_id)
	var/datum/signaler_chip/chip = chips["[chip_id]"]
	if(!chip)
		return FALSE
	for(var/i in length(links) to 1 step -1)
		var/list/link = links[i]
		if(link[1] == chip.id || link[3] == chip.id)
			links.Cut(i, i + 1)
	chips -= "[chip.id]"
	qdel(chip)
	update_receiving()
	return TRUE

/obj/item/assembly/signaler/programmable/proc/place_chip(datum/signaler_chip/chip, x, y)
	x = text2num("[x]")
	y = text2num("[y]")
	if(!isnum(x) || !isnum(y))
		return FALSE
	chip.x = clamp(round(x), 0, SIGNALER_BOARD_WIDTH)
	chip.y = clamp(round(y), 0, SIGNALER_BOARD_HEIGHT)
	return TRUE

/// Finds a link from one chip's output pin to another's input pin, by index in `links`
/obj/item/assembly/signaler/programmable/proc/find_link(from_id, out_pin, to_id, in_pin)
	for(var/i in 1 to length(links))
		var/list/link = links[i]
		if(link[1] == from_id && link[2] == out_pin && link[3] == to_id && link[4] == in_pin)
			return i
	return 0

/obj/item/assembly/signaler/programmable/proc/add_link(from_id, out_pin, to_id, in_pin)
	from_id = text2num("[from_id]")
	to_id = text2num("[to_id]")
	var/datum/signaler_chip/from_chip = chips["[from_id]"]
	var/datum/signaler_chip/to_chip = chips["[to_id]"]
	if(!from_chip || !to_chip || !(out_pin in from_chip.outputs) || !(in_pin in to_chip.inputs))
		return FALSE
	if(length(links) >= SIGNALER_BOARD_MAX_LINKS || find_link(from_id, out_pin, to_id, in_pin))
		return FALSE
	links += list(list(from_id, out_pin, to_id, in_pin))
	return TRUE

/obj/item/assembly/signaler/programmable/proc/remove_link(from_id, out_pin, to_id, in_pin)
	var/index = find_link(text2num("[from_id]"), out_pin, text2num("[to_id]"), in_pin)
	if(!index)
		return FALSE
	links.Cut(index, index + 1)
	return TRUE

/// The board listens on the radio only while it has a Radio In chip
/obj/item/assembly/signaler/programmable/proc/update_receiving()
	receiving = count_chips("radio_in") > 0

/obj/item/assembly/signaler/programmable/proc/program_data()
	var/input_active = FALSE
	if(istype(input_device, /obj/item/assembly/prox_sensor))
		var/obj/item/assembly/prox_sensor/proximity = input_device
		input_active = proximity.scanning
	else if(istype(input_device, /obj/item/assembly/timer))
		var/obj/item/assembly/timer/timer = input_device
		input_active = timer.timing
	var/list/chip_list = list()
	for(var/chip_id in chips)
		var/datum/signaler_chip/chip = chips[chip_id]
		chip_list += list(list(
			"id" = chip.id,
			"type" = chip.chip_type,
			"x" = chip.x,
			"y" = chip.y
		) + chip.chip_data())
	var/list/link_list = list()
	for(var/list/link as anything in links)
		link_list += list(list("from" = link[1], "out" = link[2], "to" = link[3], "in" = link[4]))
	var/list/catalog = list()
	for(var/chip_type in chip_catalog())
		var/list/entry = chip_catalog()[chip_type]
		catalog += list(entry - "path")
	var/list/check_names = list()
	for(var/check_name in panel?.get_program_checks())
		check_names += check_name
	return list(
		"armed" = armed,
		"status" = program_status,
		"input" = input_device?.name,
		"input_active" = input_active,
		"chips" = chip_list,
		"links" = link_list,
		"catalog" = catalog,
		"checks" = check_names,
		"max_chips" = SIGNALER_BOARD_MAX_CHIPS,
		"board_width" = SIGNALER_BOARD_WIDTH,
		"board_height" = SIGNALER_BOARD_HEIGHT,
		"min_frequency" = PUBLIC_LOW_FREQ,
		"max_frequency" = PUBLIC_HIGH_FREQ
	)

/obj/item/assembly/signaler/programmable/proc/program_action(action, list/params, mob/user)
	switch(action)
		if("program_arm")
			armed = !armed
			reset_board(armed ? "Armed" : "Disarmed")
			return TRUE
		if("program_press")
			var/datum/signaler_chip/button = chips["[params["id"]]"]
			if(!istype(button, /datum/signaler_chip/button))
				return FALSE
			return trigger("button", "the [button.name] chip", 0, button)
		// Moving a chip only changes the window's layout, so it is allowed while armed.
		if("chip_move")
			var/datum/signaler_chip/chip = chips["[params["id"]]"]
			return chip ? place_chip(chip, params["x"], params["y"]) : FALSE
	// Edit and rewire only while disarmed.
	if(armed)
		return FALSE
	switch(action)
		if("program_clip")
			var/color = params["wire"]
			if(!istext(color) || !panel.get_wire(color) || panel.is_attached(color))
				return FALSE
			if(color in outputs)
				outputs -= color
			else
				outputs += color
			return TRUE
		if("program_input")
			if(input_device)
				var/obj/item/assembly/input = clear_input()
				input.forceMove(drop_location())
				user.put_in_hands(input)
				return TRUE
			var/obj/item/assembly/input = user.get_active_hand()
			if(!istype(input, /obj/item/assembly/prox_sensor) && !istype(input, /obj/item/assembly/timer))
				to_chat(user, SPAN_WARNING("Hold a proximity sensor or timer to plug it in."))
				return FALSE
			if(!user.transfer_item_to(input, src))
				return FALSE
			if(!input.secured)
				input.toggle_secure()
			install_input(input)
			return TRUE
		if("program_sensor_toggle")
			if(istype(input_device, /obj/item/assembly/prox_sensor))
				var/obj/item/assembly/prox_sensor/proximity = input_device
				proximity.toggle_scan()
			else if(istype(input_device, /obj/item/assembly/timer))
				input_device.activate()
			else
				return FALSE
			return TRUE
		if("chip_add")
			return !!add_chip(params["type"], params["x"], params["y"])
		if("chip_remove")
			// The socket's only controls are on the Sensor chip, so removing it hands the sensor back
			if(istype(chips["[params["id"]]"], /datum/signaler_chip/sensor) && input_device)
				var/obj/item/assembly/input = clear_input()
				input.forceMove(drop_location())
				user?.put_in_hands(input)
			return remove_chip(params["id"])
		if("chip_set")
			var/datum/signaler_chip/chip = chips["[params["id"]]"]
			return chip ? chip.set_setting(params["key"], params["value"]) : FALSE
		if("link_add")
			return add_link(params["from"], params["out"], params["to"], params["in"])
		if("link_remove")
			return remove_link(params["from"], params["out"], params["to"], params["in"])
	return FALSE

#undef SIGNALER_BOARD_MAX_CHIPS
#undef SIGNALER_BOARD_MAX_LINKS
#undef SIGNALER_BOARD_PULSES_PER_SECOND
#undef SIGNALER_BOARD_WIDTH
#undef SIGNALER_BOARD_HEIGHT
