#define SIGNALER_DELAY_QUEUE 5

/// A chip on a programmable signaler's board: pulses come in on its input pins and go out of its output pins
/datum/signaler_chip
	/// Key the board's window uses for this kind of chip
	var/chip_type
	var/name = "chip"
	var/desc = ""
	/// Palette group in the board's window: "Trigger", "Logic" or "Output"
	var/category = "Logic"
	var/list/inputs = list("in")
	var/list/outputs = list("out")
	/// Most chips of this kind one board can hold, 0 for no limit
	var/max_per_board = 0
	/// Number the board's links use for this chip
	var/id
	/// Where the chip sits on the board's window, in pixels
	var/x = 0
	var/y = 0
	var/obj/item/assembly/signaler/programmable/board

/datum/signaler_chip/Destroy()
	reset_state()
	board = null
	return ..()

/// Called when a pulse arrives on input pin `pin`
/datum/signaler_chip/proc/receive(pin, relay_depth)
	return

/// Sends a pulse out of output pin `pin` along every link from it
/datum/signaler_chip/proc/fire(pin, relay_depth)
	board.fire_pin(src, pin, relay_depth)

/// Changes one setting from the board's window; TRUE if the value was accepted
/datum/signaler_chip/proc/set_setting(key, value)
	return FALSE

/// Puts counters, toggles, gates and waiting pulses back to their start when the board is armed or disarmed
/datum/signaler_chip/proc/reset_state()
	return

/// This chip's settings and state for the board's window
/datum/signaler_chip/proc/chip_data()
	return list()

/datum/signaler_chip/sensor
	chip_type = "sensor"
	name = "Sensor"
	desc = "Pulses when the proximity sensor or timer in the socket goes off."
	category = "Trigger"
	inputs = list()
	max_per_board = 1

/datum/signaler_chip/radio_in
	chip_type = "radio_in"
	name = "Radio In"
	desc = "Pulses when a signal arrives on its frequency and code."
	category = "Trigger"
	inputs = list()
	max_per_board = 1

/datum/signaler_chip/radio_in/set_setting(key, value)
	value = text2num("[value]")
	if(!isnum(value))
		return FALSE
	switch(key)
		if("frequency")
			board.frequency = sanitize_frequency(round(value))
			return TRUE
		if("code")
			board.code = clamp(round(value), 1, 100)
			return TRUE
	return FALSE

/datum/signaler_chip/radio_in/chip_data()
	return list("frequency" = board.frequency, "code" = board.code)

/datum/signaler_chip/button
	chip_type = "button"
	name = "Button"
	desc = "Pulses when pressed in this window while the board is armed."
	category = "Trigger"
	inputs = list()

/datum/signaler_chip/delay
	chip_type = "delay"
	name = "Delay"
	desc = "Passes each pulse on after a wait. Holds up to five pulses at once."
	/// Wait in deciseconds
	var/delay = 1 SECONDS
	/// Timer IDs of the pulses still waiting, oldest first
	var/list/timers = list()

/datum/signaler_chip/delay/receive(pin, relay_depth)
	if(length(timers) >= SIGNALER_DELAY_QUEUE)
		board.set_status("[name] is full, a pulse was dropped")
		return
	timers += addtimer(CALLBACK(src, PROC_REF(release), relay_depth), delay, TIMER_STOPPABLE)

/// Lets the oldest waiting pulse out
/datum/signaler_chip/delay/proc/release(relay_depth)
	if(length(timers))
		timers.Cut(1, 2)
	if(board?.armed)
		fire("out", relay_depth)

/datum/signaler_chip/delay/reset_state()
	for(var/timer_id in timers)
		deltimer(timer_id)
	timers.Cut()

/datum/signaler_chip/delay/set_setting(key, value)
	value = text2num("[value]")
	if(key != "delay" || !isnum(value) || value < 1 || value > 300)
		return FALSE
	delay = round(value)
	return TRUE

/datum/signaler_chip/delay/chip_data()
	return list("delay" = delay, "waiting" = length(timers))

/datum/signaler_chip/toggle
	chip_type = "toggle"
	name = "Toggle"
	desc = "Sends pulses out of A and B in turn, starting with A."
	outputs = list("A", "B")
	var/next_b = FALSE

/datum/signaler_chip/toggle/receive(pin, relay_depth)
	var/pin_out = next_b ? "B" : "A"
	next_b = !next_b
	fire(pin_out, relay_depth)

/datum/signaler_chip/toggle/reset_state()
	next_b = FALSE

/datum/signaler_chip/toggle/chip_data()
	return list("next" = next_b ? "B" : "A")

/datum/signaler_chip/counter
	chip_type = "counter"
	name = "Counter"
	desc = "Pulses once every so many pulses in. A pulse on reset starts the count again."
	inputs = list("in", "reset")
	/// Pulses in for each pulse out
	var/count = 3
	/// Pulses counted so far
	var/seen = 0

/datum/signaler_chip/counter/receive(pin, relay_depth)
	if(pin == "reset")
		seen = 0
		return
	if(++seen < count)
		return
	seen = 0
	fire("out", relay_depth)

/datum/signaler_chip/counter/reset_state()
	seen = 0

/datum/signaler_chip/counter/set_setting(key, value)
	value = text2num("[value]")
	if(key != "count" || !isnum(value) || value < 2 || value > 20)
		return FALSE
	count = round(value)
	seen = 0
	return TRUE

/datum/signaler_chip/counter/chip_data()
	return list("count" = count, "seen" = seen)

/datum/signaler_chip/random
	chip_type = "random"
	name = "Random"
	desc = "Sends each pulse out of A or B at random."
	outputs = list("A", "B")

/datum/signaler_chip/random/receive(pin, relay_depth)
	fire(prob(50) ? "A" : "B", relay_depth)

/datum/signaler_chip/gate
	chip_type = "gate"
	name = "Gate"
	desc = "Passes pulses on only while open. Pulses on open and close set it."
	inputs = list("in", "open", "close")
	/// Whether it opens when the board is armed
	var/starts_open = FALSE
	var/open = FALSE

/datum/signaler_chip/gate/receive(pin, relay_depth)
	switch(pin)
		if("open")
			open = TRUE
		if("close")
			open = FALSE
		if("in")
			if(open)
				fire("out", relay_depth)

/datum/signaler_chip/gate/reset_state()
	open = starts_open

/datum/signaler_chip/gate/set_setting(key, value)
	if(key != "starts_open")
		return FALSE
	starts_open = !!value
	open = starts_open
	return TRUE

/datum/signaler_chip/gate/chip_data()
	return list("starts_open" = starts_open, "open" = open)

/datum/signaler_chip/check
	chip_type = "check"
	name = "Check"
	desc = "Reads one of the machine's lights or states and sends the pulse out of yes or no."
	outputs = list("yes", "no")
	/// Name of the machine reading, from the wire panel's get_program_checks()
	var/check

/datum/signaler_chip/check/receive(pin, relay_depth)
	var/list/checks = board.panel.get_program_checks()
	if(!(check in checks))
		board.set_status("[name] has nothing to read on this machine")
		return
	fire(checks[check] ? "yes" : "no", relay_depth)

/datum/signaler_chip/check/set_setting(key, value)
	var/list/checks = board.panel?.get_program_checks()
	if(key != "check" || !istext(value) || !length(checks) || !(value in checks))
		return FALSE
	check = value
	return TRUE

/datum/signaler_chip/check/chip_data()
	return list("check" = check)

/datum/signaler_chip/pulse_wire
	chip_type = "pulse_wire"
	name = "Pulse Wire"
	desc = "Pulses one of the wires clipped to the board, then passes the pulse on."
	category = "Output"
	/// Colour of the clipped wire it pulses
	var/color

/datum/signaler_chip/pulse_wire/receive(pin, relay_depth)
	var/datum/wires/panel = board.panel
	if(!color || !(color in board.outputs) || !panel.get_wire(color))
		board.set_status("[name] has no clipped wire")
		return
	if(panel.is_color_cut(color))
		board.set_status("The [color] wire is cut")
		return
	board.investigate_log("pulsed the [color] wire on [panel.holder] (UID [panel.holder.UID()])", "signalers")
	// Pulsing a door's wire can sleep while it moves: the rest of the board goes on without waiting
	INVOKE_ASYNC(panel, TYPE_PROC_REF(/datum/wires, pulse_color), color)
	fire("out", relay_depth)

/datum/signaler_chip/pulse_wire/set_setting(key, value)
	if(key != "color" || !istext(value) || !(value in board.outputs))
		return FALSE
	color = value
	return TRUE

/datum/signaler_chip/pulse_wire/chip_data()
	return list("color" = color)

/datum/signaler_chip/radio_out
	chip_type = "radio_out"
	name = "Radio Out"
	desc = "Sends a signal on its frequency and code, then passes the pulse on."
	category = "Output"
	var/frequency = RSD_FREQ
	var/code = 30

/datum/signaler_chip/radio_out/receive(pin, relay_depth)
	if(relay_depth >= SIGNALER_PROGRAM_RADIO_DEPTH)
		board.set_status("Radio relay limit reached")
		return
	board.signal(frequency, code, relay_depth + 1)
	fire("out", relay_depth)

/datum/signaler_chip/radio_out/set_setting(key, value)
	value = text2num("[value]")
	if(!isnum(value))
		return FALSE
	switch(key)
		if("frequency")
			frequency = sanitize_frequency(round(value))
			return TRUE
		if("code")
			code = clamp(round(value), 1, 100)
			return TRUE
	return FALSE

/datum/signaler_chip/radio_out/chip_data()
	return list("frequency" = frequency, "code" = code)

#undef SIGNALER_DELAY_QUEUE
