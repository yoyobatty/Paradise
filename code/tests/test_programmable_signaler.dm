/datum/game_test/room_test/programmable_signaler
	var/obj/machinery/door/airlock/door
	var/datum/wires/panel
	var/obj/item/assembly/signaler/programmable/board
	var/lights_wire
	var/speed_wire

/// Puts an airlock on `spot` with a board mounted in its panel and clipped to the bolt-light and speed wires
/datum/game_test/room_test/programmable_signaler/proc/setup_door(turf/spot)
	door = allocate(/obj/machinery/door/airlock, spot)
	panel = door.wires
	board = allocate(/obj/item/assembly/signaler/programmable, door)
	TEST_ASSERT(panel.mount_programmable_signaler(board), "Could not mount the board")
	for(var/color in panel.colors)
		switch(panel.get_wire(color))
			if(WIRE_BOLT_LIGHT)
				lights_wire = color
			if(WIRE_SPEED)
				speed_wire = color
	TEST_ASSERT(lights_wire && speed_wire, "Expected speed and bolt-light wires on the airlock")
	board.outputs = list(lights_wire, speed_wire)

/// Adds a Pulse Wire chip set to `color`
/datum/game_test/room_test/programmable_signaler/proc/add_pulse(color)
	var/datum/signaler_chip/chip = board.add_chip("pulse_wire", 0, 0)
	TEST_ASSERT(chip, "Could not add a Pulse Wire chip")
	TEST_ASSERT(chip.set_setting("color", color), "Could not set the Pulse Wire chip's wire")
	return chip

/datum/game_test/room_test/programmable_signaler/Run()
	setup_door(get_step(bottom_left, NORTHEAST))

	// Sensor -> Pulse bolt lights -> Delay 1 s -> Pulse speed
	var/datum/signaler_chip/sensor = board.add_chip("sensor", 0, 0)
	var/datum/signaler_chip/pulse_lights = add_pulse(lights_wire)
	var/datum/signaler_chip/delay = board.add_chip("delay", 0, 0)
	var/datum/signaler_chip/pulse_speed = add_pulse(speed_wire)
	TEST_ASSERT(sensor && delay, "Could not add the sensor and delay chips")
	TEST_ASSERT_NOT(board.add_chip("sensor", 0, 0), "A second sensor chip was allowed")
	TEST_ASSERT_NOT(pulse_speed.set_setting("color", "invalid"), "An unclipped wire was accepted")
	TEST_ASSERT(delay.set_setting("delay", 10), "Could not set a one-second delay")
	TEST_ASSERT(board.add_link(sensor.id, "out", pulse_lights.id, "in"), "Could not link the sensor")
	TEST_ASSERT(board.add_link(pulse_lights.id, "out", delay.id, "in"), "Could not link the first pulse to the delay")
	TEST_ASSERT(board.add_link(delay.id, "out", pulse_speed.id, "in"), "Could not link the delay to the second pulse")
	TEST_ASSERT_NOT(board.add_link(sensor.id, "out", delay.id, "reset"), "A link to a missing pin was accepted")
	TEST_ASSERT_NOT(board.add_link(sensor.id, "out", pulse_lights.id, "in"), "A duplicate link was accepted")

	var/obj/item/probe = allocate(/obj/item/screwdriver, get_step(get_step(door, NORTH), NORTH))
	var/obj/item/assembly/prox_sensor/proximity = allocate(/obj/item/assembly/prox_sensor, board)
	proximity.toggle_secure()
	board.install_input(proximity)
	proximity.toggle_scan()
	board.program_action("program_arm", list(), null)
	TEST_ASSERT(board.armed, "The board did not arm")
	TEST_ASSERT_NOT(board.program_action("chip_add", list("type" = "delay", "x" = 0, "y" = 0), null), "An armed board accepted a new chip")
	var/initial_lights = door.lights
	var/initial_speed = door.normalspeed
	// connect_range drops the sensor's own tile when its range grows, so the probe arrives beside the door
	probe.forceMove(get_step(door, NORTH))
	// The sensor starts the board through INVOKE_ASYNC.
	sleep(2)
	TEST_ASSERT_NOTEQUAL(door.lights, initial_lights, "The first pulse should already have reached the door")
	TEST_ASSERT_EQUAL(door.normalspeed, initial_speed, "The delayed pulse arrived early")
	sleep(1.2 SECONDS)
	TEST_ASSERT_NOTEQUAL(door.normalspeed, initial_speed, "The delayed pulse never arrived")

	panel.cut_color(lights_wire)
	TEST_ASSERT(board.trigger("sensor", "test"), "Could not fire the sensor chip")
	TEST_ASSERT_EQUAL(board.program_status, "The [lights_wire] wire is cut", "The board did not report the cut wire")
	panel.cut_color(lights_wire)

	var/current_speed = door.normalspeed
	TEST_ASSERT(board.trigger("sensor", "test"), "Could not fire the sensor chip for the unmount check")
	TEST_ASSERT_EQUAL(panel.detach_programmable_signaler(), board, "The board was not unmounted")
	sleep(1.2 SECONDS)
	TEST_ASSERT_EQUAL(door.normalspeed, current_speed, "A delayed pulse survived unmounting")
	TEST_ASSERT_NULL(board.panel, "The board kept a reference to the old panel")

/datum/game_test/room_test/programmable_signaler/logic/Run()
	setup_door(get_step(bottom_left, NORTHEAST))

	// Button -> Check bolted: yes -> Toggle (A pulses bolt lights, B pulses speed)
	var/datum/signaler_chip/button = board.add_chip("button", 0, 0)
	var/datum/signaler_chip/check = board.add_chip("check", 0, 0)
	var/datum/signaler_chip/toggle = board.add_chip("toggle", 0, 0)
	var/datum/signaler_chip/pulse_lights = add_pulse(lights_wire)
	var/datum/signaler_chip/pulse_speed = add_pulse(speed_wire)
	TEST_ASSERT_NOT(check.set_setting("check", "Not a reading"), "A made-up check was accepted")
	TEST_ASSERT(check.set_setting("check", "Bolted"), "Could not read the bolts")
	TEST_ASSERT(board.add_link(button.id, "out", check.id, "in"), "Could not link the button")
	TEST_ASSERT(board.add_link(check.id, "yes", toggle.id, "in"), "Could not link the check")
	TEST_ASSERT(board.add_link(toggle.id, "A", pulse_lights.id, "in"), "Could not link toggle A")
	TEST_ASSERT(board.add_link(toggle.id, "B", pulse_speed.id, "in"), "Could not link toggle B")
	board.program_action("program_arm", list(), null)

	var/initial_lights = door.lights
	var/initial_speed = door.normalspeed
	door.locked = FALSE
	TEST_ASSERT(board.program_action("program_press", list("id" = button.id), null), "Could not press the button")
	sleep(1)
	TEST_ASSERT_EQUAL(door.lights, initial_lights, "An unbolted door passed the bolted check")
	door.locked = TRUE
	board.program_action("program_press", list("id" = button.id), null)
	sleep(1)
	TEST_ASSERT_NOTEQUAL(door.lights, initial_lights, "Toggle A did not pulse the bolt lights")
	TEST_ASSERT_EQUAL(door.normalspeed, initial_speed, "Toggle pulsed both outputs")
	board.program_action("program_press", list("id" = button.id), null)
	sleep(1)
	TEST_ASSERT_NOTEQUAL(door.normalspeed, initial_speed, "Toggle B did not pulse the speed wire")
	door.locked = FALSE

	// A toggle wired into itself loops until the board cuts it off
	board.program_action("program_arm", list(), null)
	TEST_ASSERT(board.add_link(toggle.id, "A", toggle.id, "in"), "Could not loop toggle A")
	TEST_ASSERT(board.add_link(toggle.id, "B", toggle.id, "in"), "Could not loop toggle B")
	TEST_ASSERT(board.add_link(button.id, "out", toggle.id, "in"), "Could not link the button to the toggle")
	board.program_action("program_arm", list(), null)
	board.program_action("program_press", list("id" = button.id), null)
	TEST_ASSERT(findtext(board.program_status, "Overloaded"), "A looping board was not cut off, status: [board.program_status]")

/datum/game_test/room_test/programmable_signaler/radio/Run()
	setup_door(get_step(bottom_left, NORTHEAST))
	var/datum/signaler_chip/button = board.add_chip("button", 0, 0)
	var/datum/signaler_chip/radio_out = board.add_chip("radio_out", 0, 0)
	TEST_ASSERT(radio_out.set_setting("frequency", 1459), "Could not set the sending frequency")
	TEST_ASSERT(radio_out.set_setting("code", 96), "Could not set the sending code")
	TEST_ASSERT(board.add_link(button.id, "out", radio_out.id, "in"), "Could not link the button to the radio")
	board.program_action("program_arm", list(), null)
	var/obj/item/assembly/signaler/programmable/sender = board

	// A second door listens with a standard signaler on its bolt lights and a board on its speed wire
	setup_door(get_step(get_step(bottom_left, NORTHEAST), EAST))
	var/obj/item/assembly/signaler/receiver = allocate(/obj/item/assembly/signaler, get_turf(door))
	receiver.frequency = 1459
	receiver.code = 96
	receiver.receiving = TRUE
	board.outputs = list(speed_wire)
	TEST_ASSERT(panel.attach_assembly(lights_wire, receiver), "Could not attach the standard receiver")
	var/datum/signaler_chip/radio_in = board.add_chip("radio_in", 0, 0)
	TEST_ASSERT(board.receiving, "A board with a Radio In chip is not listening")
	TEST_ASSERT(radio_in.set_setting("frequency", 1459), "Could not set the listening frequency")
	TEST_ASSERT(radio_in.set_setting("code", 96), "Could not set the listening code")
	var/datum/signaler_chip/pulse_speed = add_pulse(speed_wire)
	TEST_ASSERT(board.add_link(radio_in.id, "out", pulse_speed.id, "in"), "Could not link the radio to the wire")
	board.program_action("program_arm", list(), null)

	var/initial_lights = door.lights
	var/initial_speed = door.normalspeed
	TEST_ASSERT(sender.program_action("program_press", list("id" = button.id), null), "Could not press the sending button")
	sleep(1)
	TEST_ASSERT_NOTEQUAL(door.lights, initial_lights, "The standard receiver did not hear the board")
	TEST_ASSERT_NOTEQUAL(door.normalspeed, initial_speed, "The listening board did not hear the board")
