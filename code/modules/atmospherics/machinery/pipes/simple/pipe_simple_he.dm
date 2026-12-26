/obj/machinery/atmospherics/pipe/simple/heat_exchanging
	icon = 'icons/atmos/heat.dmi'
	icon_state = "intact"
	pipe_icon = "hepipe"
	level = 2
	layer = GAS_PIPE_VISIBLE_LAYER
	var/initialize_directions_he
	var/surface = 2

	minimum_temperature_difference = 20
	thermal_conductivity = OPEN_HEAT_TRANSFER_COEFFICIENT

	color = "#404040"
	buckle_lying = TRUE
	var/icon_temperature = T20C //stop small changes in temperature causing icon refresh
	/// Our pipenet's air, last time there was no heat to move
	var/datum/gas_mixture/idle_air
	/// idle_air's version then
	var/idle_version
	/// Our turf's air then
	var/datum/gas_mixture/bound_to_turf/idle_env
	/// idle_env's version then
	var/idle_env_version
	/// Was the pipe empty then?
	var/idle_empty = FALSE
	resistance_flags = LAVA_PROOF | FIRE_PROOF

/obj/machinery/atmospherics/pipe/simple/heat_exchanging/Destroy()
	idle_air = null
	var/turf/T = get_turf(src)
	if(T?.bound_air)
		LAZYREMOVE(T.bound_air.change_sleepers, src)
	idle_env = null
	return ..()

/obj/machinery/atmospherics/pipe/simple/heat_exchanging/post_buckle_mob(mob/living/M)
	. = ..()
	wake_atmos()

/obj/machinery/atmospherics/pipe/simple/heat_exchanging/examine(mob/user)
	. = ..()
	. += SPAN_NOTICE("This radiates heat from the pipe's gas to space, cooling it down.")

/obj/machinery/atmospherics/pipe/simple/heat_exchanging/process_atmos()
	var/datum/gas_mixture/pipe_air = parent?.air
	if(!pipe_air)
		return

	var/turf/T = loc
	if(!isturf(T))
		return

	// Nothing's changed since last time
	if(pipe_air == idle_air && pipe_air.version == idle_version && !length(buckled_mobs))
		if(idle_empty)
			return sleep_on_pipes(parent)
		if(idle_env && T.bound_air == idle_env && idle_env.good_until >= SSair.milla_frame && idle_env.version == idle_env_version)
			// MILLA only reports a change on tiles that had settled
			if(idle_env.good_until != INFINITY)
				return
			LAZYOR(idle_env.change_sleepers, src)
			return sleep_on_pipes(parent)

	idle_air = null
	idle_env = null
	idle_empty = FALSE

	var/pipe_temp = pipe_air.temperature()
	if(pipe_air.heat_capacity() <= 0)
		idle_air = pipe_air
		idle_version = pipe_air.version
		idle_empty = TRUE
	else
		var/environment_temperature
		// Space is always the same temperature, so there's no need to read its air from MILLA
		var/constant_turf = T.blocks_air || isspaceturf(T)
		if(constant_turf)
			environment_temperature = T.temperature
		else
			var/datum/gas_mixture/environment = T.get_readonly_air()
			environment_temperature = environment.temperature()

		if(abs(environment_temperature - pipe_temp) > minimum_temperature_difference)
			parent.temperature_interact(T, volume, thermal_conductivity)
			pipe_temp = pipe_air.temperature()
		else if(!constant_turf && T.bound_air && T.bound_air.good_until >= SSair.milla_frame)
			idle_air = pipe_air
			idle_version = pipe_air.version
			idle_env = T.bound_air
			idle_env_version = idle_env.version

	//Heat causes pipe to glow
	if(pipe_temp && (icon_temperature > 500 || pipe_temp > 500)) //glow starts at 500K
		if(abs(pipe_temp - icon_temperature) > 50)
			icon_temperature = pipe_temp

			var/h_r = heat2color_r(icon_temperature)
			var/h_g = heat2color_g(icon_temperature)
			var/h_b = heat2color_b(icon_temperature)

			if(icon_temperature < 2000)//scale glow until 2000K
				var/scale = (icon_temperature - 500) / 1500
				h_r = 64 + (h_r - 64) * scale
				h_g = 64 + (h_g - 64) * scale
				h_b = 64 + (h_b - 64) * scale

			animate(src, color = rgb(h_r, h_g, h_b), time = 5, easing = SINE_EASING)

	//burn any mobs buckled based on temperature
	if(length(buckled_mobs))
		var/heat_limit = 1000
		if(pipe_temp > heat_limit + 1)
			for(var/m in buckled_mobs)
				var/mob/living/buckled_mob = m
				buckled_mob.apply_damage(4 * log(pipe_temp - heat_limit), BURN, "chest")


/obj/machinery/atmospherics/pipe/simple/heat_exchanging/New()
	..()
	initialize_directions_he = initialize_directions	// The auto-detection from /pipe is good enough for a simple HE pipe
	color = "#404040"

/obj/machinery/atmospherics/pipe/simple/heat_exchanging/atmos_init(initPipe = 1)
	..(0)
	if(initPipe)
		normalize_dir()
		var/N = 2
		for(var/D in GLOB.cardinal)
			if(D & initialize_directions_he)
				N--
				for(var/obj/machinery/atmospherics/pipe/simple/heat_exchanging/target in get_step(src, D))
					if(target.initialize_directions_he & get_dir(target,src))
						if(!node1 && N == 1)
							node1 = target
							break
						if(!node2 && N == 0)
							node2 = target
							break
		update_icon()

/obj/machinery/atmospherics/pipe/simple/heat_exchanging/hidden
	level=1
	plane = FLOOR_PLANE
	layer = GAS_PIPE_HIDDEN_LAYER

/////////////////////////////////
// JUNCTION
/////////////////////////////////
/obj/machinery/atmospherics/pipe/simple/heat_exchanging/junction
	icon = 'icons/atmos/junction.dmi'
	pipe_icon = "hejunction"
	minimum_temperature_difference = 300
	thermal_conductivity = WALL_HEAT_TRANSFER_COEFFICIENT

/obj/machinery/atmospherics/pipe/simple/heat_exchanging/junction/New()
	.. ()
	switch(dir)
		if(SOUTH)
			initialize_directions = NORTH
			initialize_directions_he = SOUTH
		if(NORTH)
			initialize_directions = SOUTH
			initialize_directions_he = NORTH
		if(EAST)
			initialize_directions = WEST
			initialize_directions_he = EAST
		if(WEST)
			initialize_directions = EAST
			initialize_directions_he = WEST

/obj/machinery/atmospherics/pipe/simple/heat_exchanging/junction/atmos_init()
	..(0)
	for(var/obj/machinery/atmospherics/target in get_step(src,initialize_directions))
		if(target.initialize_directions & get_dir(target,src))
			node1 = target
			break
	for(var/obj/machinery/atmospherics/pipe/simple/heat_exchanging/target in get_step(src,initialize_directions_he))
		if(target.initialize_directions_he & get_dir(target,src))
			node2 = target
			break

	update_icon()
	return

/obj/machinery/atmospherics/pipe/simple/heat_exchanging/junction/hidden
	level=1
	plane = FLOOR_PLANE
	layer = GAS_PIPE_HIDDEN_LAYER
