/turf/simulated/floor/vault
	name = "stone floor"
	desc = "Smooth flooring carved from solid rock. It looks sturdy."
	icon_state = "rockvault"

/turf/simulated/floor/vault/lavaland_air
	oxygen = LAVALAND_OXYGEN
	nitrogen = LAVALAND_NITROGEN
	temperature = LAVALAND_TEMPERATURE
	atmos_mode = ATMOS_MODE_EXPOSED_TO_ENVIRONMENT
	atmos_environment = ENVIRONMENT_LAVALAND
	baseturf = /turf/simulated/floor/chasm/straight_down/lava_land_surface

/turf/simulated/wall/vault
	icon = 'icons/turf/walls.dmi'
	icon_state = "rockvault"
	smoothing_flags = NONE

/turf/simulated/floor/bluegrid
	icon_state = "bcircuit"

/turf/simulated/floor/bluegrid/telecomms
	nitrogen = 100
	oxygen = 0
	temperature = 80

/turf/simulated/floor/bluegrid/telecomms/server
	name = "server base"

/turf/simulated/floor/greengrid
	icon_state = "gcircuit"

/turf/simulated/floor/greengrid/airless
	name = "airless floor"
	oxygen = 0
	nitrogen = 0
	temperature = TCMB

/turf/simulated/floor/greengrid/airless/Initialize(mapload)
	. = ..()
	name = "floor"

/turf/simulated/floor/redgrid
	icon_state = "rcircuit"

/turf/simulated/floor/beach
	name = "beach"
	desc = "The sandy seaside, waves crashing, the sun shining... It's a true paradise."
	icon = 'icons/misc/beach.dmi'
	// Pool water draws no edge against sand and coastline, the shore is already drawn there
	smoothing_groups = list(SMOOTH_GROUP_BEACH)
	footstep = FOOTSTEP_SAND
	barefootstep = FOOTSTEP_SAND
	clawfootstep = FOOTSTEP_SAND

/turf/simulated/floor/desert_sand
	name = "sand"
	desc = "I don't like sand... It's coarse, and rough, and irritating... And it gets everywhere."
	icon = 'icons/misc/beach.dmi'
	icon_state = "desert"
	footstep = FOOTSTEP_SAND
	barefootstep = FOOTSTEP_SAND
	clawfootstep = FOOTSTEP_SAND

/turf/simulated/floor/beach/pry_tile(obj/item/C, mob/user, silent = FALSE)
	return

/turf/simulated/floor/beach/sand
	name = "sand"
	icon_state = "sand"
	baseturf = /turf/simulated/floor/beach/sand

/turf/simulated/floor/beach/coastline
	name = "coastline"
	icon = 'icons/misc/beach2.dmi'
	icon_state = "sandwater"
	baseturf = /turf/simulated/floor/beach/coastline
	footstep = FOOTSTEP_WATER
	barefootstep = FOOTSTEP_WATER
	clawfootstep = FOOTSTEP_WATER
	heavyfootstep = FOOTSTEP_WATER

/turf/simulated/floor/beach/coastline_t
	name = "coastline"
	desc = "Tide's high tonight. Charge your batons."
	icon_state = "sandwater_t"
	/// The shore's look: "t" for the sand the waves wash up, "b" for the shallows next to it, see setup_shore_wash()
	var/shore_part = "t"
	baseturf = /turf/simulated/floor/beach/coastline_t
	footstep = FOOTSTEP_WATER
	barefootstep = FOOTSTEP_WATER
	clawfootstep = FOOTSTEP_WATER
	heavyfootstep = FOOTSTEP_WATER

/turf/simulated/floor/beach/coastline_b
	name = "coastline"
	icon_state = "sandwater_b"
	/// The shore's look, see /turf/simulated/floor/beach/coastline_t
	var/shore_part = "b"
	baseturf = /turf/simulated/floor/beach/coastline_b
	footstep = FOOTSTEP_WATER
	barefootstep = FOOTSTEP_WATER
	clawfootstep = FOOTSTEP_WATER
	heavyfootstep = FOOTSTEP_WATER

/turf/simulated/floor/beach/coastline_t/Initialize(mapload)
	. = ..()
	setup_shore_wash(shore_part)

/turf/simulated/floor/beach/coastline_t/Destroy()
	remove_water_effect_tile(src)
	return ..()

/turf/simulated/floor/beach/coastline_b/Initialize(mapload)
	. = ..()
	setup_shore_wash(shore_part)

/turf/simulated/floor/beach/coastline_b/Destroy()
	remove_water_effect_tile(src)
	return ..()

/// TODO - Refactor water so they share the same parent type - Or alternatively component something like that
/turf/simulated/floor/beach/water
	name = "water"
	icon_state = "water"
	plane = WATER_EDGE_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	var/obj/machinery/poolcontroller/linkedcontroller = null
	baseturf = /turf/simulated/floor/beach/water
	footstep = FOOTSTEP_WATER
	barefootstep = FOOTSTEP_WATER
	clawfootstep = FOOTSTEP_WATER
	heavyfootstep = FOOTSTEP_WATER
	canSmoothWith = list(SMOOTH_GROUP_BEACH)
	/// Pool colours: "pool" for "water" turfs, "deep" for "seadeep", null for others, which keep their sprite
	var/water_look
	/// The pool's edge for mappers: "coping", "deck", "rock" or "sand". Each has its own pool floor
	var/edge_style = "coping"
	/// Which of the edge style's three versions this tile draws, so a long edge doesn't repeat
	var/edge_variant = 1
	/// The surface, reflection mask and near edge for the current edges, swapped when they change
	var/list/pool_edge_overlays
	/// The darkening for how far the tile is from dry land, swapped when land nearby changes
	var/mutable_appearance/pool_depth_underlay
	/// The light on the pool floor, swapped when the depth changes
	var/list/pool_caustics
	/// The waves of the pool this tile is part of
	var/datum/pool_waves/waves
	/// Is this water a sea, joined to a coastline? Then it has a sand floor and sea colours, see is_sea_water()
	var/sea = FALSE
	/// The depth's colours over the surface, swapped when the depth changes
	var/mutable_appearance/sea_depth_tint
	/// The pool's tiles calmed for the water's depth, swapped when the depth changes
	var/mutable_appearance/pool_calm

/turf/simulated/floor/beach/water/Initialize(mapload)
	// Set before the parent call, so the turf is queued to pick its edges
	switch(icon_state)
		if("water")
			water_look = "pool"
		if("seadeep")
			water_look = "deep"
	if(water_look && is_sea_water())
		sea = TRUE
		edge_style = "sand"
	if(water_look)
		if(!(edge_style in GLOB.pool_edge_floors))
			edge_style = initial(edge_style)
		edge_variant = pick_edge_variant()
		smoothing_flags = SMOOTH_BITMASK
		icon = 'icons/turf/floors/pool_water.dmi'
		base_icon_state = "[edge_style][edge_variant]"
		icon_state = "[base_icon_state]-255"
	. = ..()
	RegisterSignal(src, COMSIG_ATOM_INITIALIZED_ON, PROC_REF(InitializedOn))
	add_water_effect_tile(src)
	if(!water_look)
		var/image/overlay_image = image('icons/misc/beach.dmi', icon_state = "water5", layer = ABOVE_MOB_LAYER)
		overlay_image.plane = GAME_PLANE
		overlays += overlay_image
		make_reflective()
		return
	setup_pool_look()
	make_reflective(FALSE, FALSE)
	join_pool_waves()
	// Water made after the map loaded makes the water round it redo its edges and depth
	if(!mapload)
		resmooth_pool_around()
		// And puts anyone or anything already here in it
		for(var/mob/living/wader in src)
			make_waist_deep(wader)
		for(var/obj/item/sinking in src)
			sink_item(sinking)

/turf/simulated/floor/beach/water/Destroy()
	remove_water_effect_tile(src)
	waves?.remove_tile(src)
	if(water_look)
		resmooth_pool_around()
	// Anyone or anything here is out of the water now, though it didn't move. Checked once the turf has changed
	for(var/mob/living/wader in src)
		var/datum/component/pool_submerged/submerged = wader.GetComponent(/datum/component/pool_submerged)
		if(submerged)
			addtimer(CALLBACK(submerged, TYPE_PROC_REF(/datum/component/pool_submerged, check_water)), 0)
	for(var/obj/item/sinking in src)
		var/datum/component/pool_sunk/sunk = sinking.GetComponent(/datum/component/pool_sunk)
		if(sunk)
			addtimer(CALLBACK(sunk, TYPE_PROC_REF(/datum/component/pool_sunk, check_water)), 0)
	return ..()

/turf/simulated/floor/beach/water/Entered(atom/movable/AM, atom/OldLoc)
	. = ..()
	ripple_from(AM, OldLoc)
	make_waist_deep(AM)
	// Something thrown is only flying over until it lands, see hitby()
	if(isitem(AM) && !AM.throwing)
		sink_item(AM, splash = !isnull(OldLoc) && !is_reflective_water(OldLoc))
	if(!linkedcontroller)
		return
	if(ismob(AM))
		linkedcontroller.mobinpool += AM

// Where a thrown thing comes down
/turf/simulated/floor/beach/water/hitby(atom/movable/AM, skipcatch, hitpush, blocked, datum/thrownthing/throwingdatum)
	. = ..()
	// A throw can land twice, so skip things already sunk
	if(isitem(AM) && !AM.GetComponent(/datum/component/pool_sunk))
		sink_item(AM, splash = TRUE)

/// Things that float on a pool instead of sinking
GLOBAL_LIST_INIT(pool_floaters, typecacheof(list(/obj/item/beach_ball, /obj/item/bikehorn/rubberducky)))

/// Puts an item in the pool under the water, or afloat on it.
/// With `splash` it has just hit the water, so it splashes, sends out rings and goes under or bobs up
/turf/simulated/floor/beach/water/proc/sink_item(obj/item/sinking, splash = FALSE)
	if(!water_look || sinking.loc != src)
		return
	var/datum/component/pool_sunk/in_water = sinking.GetComponent(/datum/component/pool_sunk)
	if(!in_water)
		// A few things float
		in_water = sinking.AddComponent(/datum/component/pool_sunk, water_look, is_type_in_typecache(sinking, GLOB.pool_floaters), splash)
	if(!splash)
		return
	// Where it meets the water. Bigger things make more of a splash
	var/list/meets = in_water.meets_water_at()
	var/big = sinking.w_class >= WEIGHT_CLASS_BULKY
	stir_water(big ? 0.12 : 0.06)
	var/splash_type = big ? /obj/effect/temp_visual/water_splash : /obj/effect/temp_visual/water_splash/small
	var/ring_type = big ? /obj/effect/temp_visual/water_ripple/item/big : /obj/effect/temp_visual/water_ripple/item
	for(var/obj/effect/temp_visual/effect as anything in list(new splash_type(src), new ring_type(src)))
		effect.pixel_x += meets[1]
		effect.pixel_y += meets[2]
	make_wave_ring(!big, meets[1], meets[2])
	// A second, smaller ring follows the first
	addtimer(CALLBACK(src, TYPE_PROC_REF(/turf/simulated/floor/beach, make_wave_ring), TRUE, meets[1], meets[2]), 0.35 SECONDS)
	playsound(src, 'sound/effects/slosh.ogg', big ? 30 : 15, TRUE)

/// Makes a mob standing in a pool look waist deep in it
/turf/simulated/floor/beach/water/proc/make_waist_deep(atom/movable/wader)
	if(water_look && isliving(wader) && wader.loc == src && !HAS_TRAIT(wader, TRAIT_FLYING) && !wader.GetComponent(/datum/component/pool_submerged))
		wader.AddComponent(/datum/component/pool_submerged, water_look)

/turf/simulated/floor/beach/water/Exited(atom/movable/AM, direction)
	. = ..()
	if(!linkedcontroller)
		return
	if(ismob(AM))
		linkedcontroller.mobinpool -= AM

/turf/simulated/floor/beach/water/proc/InitializedOn(datum/source, atom/A)
	SIGNAL_HANDLER // COMSIG_ATOM_INITIALIZED_ON
	// Made in the pool rather than walking in, so Entered() isn't called
	make_waist_deep(A)
	if(isitem(A))
		sink_item(A)
	if(!linkedcontroller)
		return
	if(istype(A, /obj/effect/decal/cleanable)) // Better a typecheck than looping through thousands of turfs everyday
		linkedcontroller.decalinpool += A

/turf/simulated/floor/noslip
	name = "high-traction floor"
	desc = "Textured and rubberized flooring designed to maximize grip. You won't slip on this."
	icon_state = "noslip"
	floor_tile = /obj/item/stack/tile/noslip
	slowdown = -0.3

/turf/simulated/floor/noslip/get_broken_states()
	return list("noslip-damaged1", "noslip-damaged2", "noslip-damaged3")

/turf/simulated/floor/noslip/get_burnt_states()
	return list("noslip-scorched1", "noslip-scorched2")

/turf/simulated/floor/noslip/MakeSlippery()
	return

/turf/simulated/floor/noslip/lavaland
	oxygen = LAVALAND_OXYGEN
	nitrogen = LAVALAND_NITROGEN
	temperature = LAVALAND_TEMPERATURE
	atmos_mode = ATMOS_MODE_EXPOSED_TO_ENVIRONMENT
	atmos_environment = ENVIRONMENT_LAVALAND

/turf/simulated/floor/lubed
	name = "slippery floor"
	desc = "This floor appears to be perpetually covered in a thick layer of slippery lubricant."
	icon_state = "tile_standard"

/turf/simulated/floor/lubed/Initialize(mapload)
	. = ..()
	MakeSlippery(TURF_WET_LUBE, INFINITY)

/turf/simulated/floor/lubed/pry_tile(obj/item/C, mob/user, silent = FALSE) //I want to get off Mr Honk's Wild Ride
	if(ishuman(user))
		var/mob/living/carbon/human/H = user
		to_chat(H, SPAN_WARNING("You lose your footing trying to pry off the tile!"))
		H.slip("the floor", 10 SECONDS, tilesSlipped = 4, walkSafely = 0, slipAny = 1)
	return

/turf/simulated/floor/lubed/lavaland_air
	oxygen = LAVALAND_OXYGEN
	nitrogen = LAVALAND_NITROGEN
	temperature = LAVALAND_TEMPERATURE
	atmos_mode = ATMOS_MODE_EXPOSED_TO_ENVIRONMENT
	atmos_environment = ENVIRONMENT_LAVALAND

//Clockwork floor: Slowly heals toxin damage on nearby servants.
/turf/simulated/floor/clockwork
	name = "clockwork floor"
	desc = "Tightly-pressed brass tiles. They emit minute vibration."
	baseturf = /turf/simulated/floor/clockwork
	var/dropped_brass
	var/uses_overlay = TRUE
	var/obj/effect/clockwork/overlay/floor/realappearence

/turf/simulated/floor/clockwork/Initialize(mapload)
	. = ..()
	if(uses_overlay)
		new /obj/effect/temp_visual/ratvar/floor(src)
		new /obj/effect/temp_visual/ratvar/beam(src)
		realappearence = new /obj/effect/clockwork/overlay/floor(src)
		realappearence.linked = src

/turf/simulated/floor/clockwork/Entered(atom/A, atom/OL, ignoreRest)
	. = ..()
	var/counter = 0
	for(var/obj/effect/temp_visual/ratvar/floor/floor in contents)
		if(++counter == 3)
			return

	if(!. && isliving(A))
		addtimer(CALLBACK(src, PROC_REF(spawn_visual)), 0.2 SECONDS, TIMER_DELETE_ME)

/turf/simulated/floor/clockwork/proc/spawn_visual()
	new /obj/effect/temp_visual/ratvar/floor(src)

/turf/simulated/floor/clockwork/Destroy()
	if(uses_overlay && realappearence)
		QDEL_NULL(realappearence)
	return ..()

/turf/simulated/floor/clockwork/crowbar_act(mob/user, obj/item/I)
	. = TRUE
	if(!I.tool_use_check(user, 0))
		return
	user.visible_message(SPAN_NOTICE("[user] begins slowly prying up [src]..."), SPAN_NOTICE("You begin painstakingly prying up [src]..."))
	if(!I.use_tool(src, user, 70, volume = I.tool_volume))
		return
	user.visible_message(SPAN_NOTICE("[user] pries up [src]!"), SPAN_NOTICE("You pry up [src]!"))
	make_plating()

/turf/simulated/floor/clockwork/make_plating()
	if(!dropped_brass)
		new /obj/item/stack/tile/brass(src)
		dropped_brass = TRUE
	if(baseturf == type)
		return
	return ..()

/turf/simulated/floor/clockwork/narsie_act()
	..()
	if(istype(src, /turf/simulated/floor/clockwork)) //if we haven't changed type
		var/previouscolor = color
		color = "#960000"
		animate(src, color = previouscolor, time = 8)
		addtimer(CALLBACK(src, TYPE_PROC_REF(/atom, update_atom_colour)), 8)

/turf/simulated/floor/clockwork/reebe
	name = "cogplate"
	desc = "Warm brass plating. You can feel it gently vibrating, as if machinery is on the other side."
	icon_state = "reebe"
	baseturf = /turf/simulated/floor/clockwork/reebe
	uses_overlay = FALSE

/turf/simulated/floor/clockwork/lavaland_air
	oxygen = LAVALAND_OXYGEN
	nitrogen = LAVALAND_NITROGEN
	temperature = LAVALAND_TEMPERATURE
	atmos_mode = ATMOS_MODE_EXPOSED_TO_ENVIRONMENT
	atmos_environment = ENVIRONMENT_LAVALAND

/turf/simulated/floor/catwalk
	name = "catwalk"
	desc = "Flooring made of a metal grid with large holes for easier inspection of cable and pipe installations."
	icon = 'icons/turf/floors/catwalk_floor.dmi'
	icon_state = "catwalk"
	base_icon_state = "catwalk"
	floor_tile = /obj/item/stack/tile/catwalk
	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = list(SMOOTH_GROUP_CATWALK, SMOOTH_GROUP_SIMULATED_TURFS)
	canSmoothWith = list(SMOOTH_GROUP_CATWALK)
	footstep = FOOTSTEP_CATWALK
	barefootstep = FOOTSTEP_CATWALK
	clawfootstep = FOOTSTEP_CATWALK
	keep_dir = FALSE
	intact = FALSE
	transparent_floor = TRUE
	rust_resistance = RUST_RESISTANCE_BASIC

/turf/simulated/floor/catwalk/grey
	icon = 'icons/turf/floors/catwalk_floor_grey.dmi'
	floor_tile = /obj/item/stack/tile/catwalk/grey

/turf/simulated/floor/catwalk/white
	icon = 'icons/turf/floors/catwalk_floor_white.dmi'
	floor_tile = /obj/item/stack/tile/catwalk/white

/turf/simulated/floor/catwalk/black
	icon = 'icons/turf/floors/catwalk_floor_black.dmi'
	floor_tile = /obj/item/stack/tile/catwalk/black

/turf/simulated/floor/catwalk/Initialize(mapload)
	. = ..()
	var/image/I = image('icons/turf/floors/plating.dmi', src, "plating")
	I.layer = PLATING_LAYER
	underlays += I
	dir = SOUTH //dirs that are not 2/south cause smoothing jank
	icon_state = "" //Prevents default icon appearing behind the catwalk

/turf/simulated/floor/catwalk/crowbar_act(mob/user, obj/item/I)
	. = TRUE
	if(!I.use_tool(src, user, 0, volume = I.tool_volume))
		return
	pry_tile(I, user, TRUE)

/turf/simulated/floor/catwalk/can_lay_cable()
	return FALSE // Pry the catwalk up if you want to apply cables underneath

/turf/simulated/floor/catwalk/ex_act(severity)
	if(is_shielded())
		return
	switch(severity)
		if(1.0)
			ChangeTurf(baseturf)
		if(2.0)
			switch(pick(1,2;75,3))
				if(1)
					spawn(0)
						ReplaceWithLattice()
						if(prob(33)) new /obj/item/stack/rods(src)
				if(2)
					ChangeTurf(baseturf)
				if(3)
					break_tile_to_plating()
					hotspot_expose(1000,CELL_VOLUME)
					if(prob(33)) new /obj/item/stack/rods(src)
		if(3.0)
			if(prob(50))
				break_tile_to_plating()
				hotspot_expose(1000,CELL_VOLUME)

/turf/simulated/floor/backrooms_carpet
	name = "backrooms carpet"
	desc = "An old, musty carpet. It smells faintly mildewy."
	icon_state = "backrooms_carpet"
	baseturf = /turf/simulated/floor/backrooms_carpet

/turf/simulated/floor/plating/rust
// Carpet used in the backrooms hallucination
	//SDMM supports colors, this is simply for easier mapping
	//and should be removed on initialize
	color = COLOR_BROWN

/turf/simulated/floor/plating/rust/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/rust)
	color = null

/turf/simulated/floor/plating/heretic_rust
	color = COLOR_GREEN_GRAY

/turf/simulated/floor/plating/heretic_rust/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/rust/heretic)
	color = null
