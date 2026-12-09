/// Number of heat haze variants. Tiles next to each other get different ones and don't ripple in sync.
#define LAVA_HAZE_KINDS 4
/// How many of them have versions for a pool's west and east edges
#define LAVA_HAZE_EDGE_KINDS 2
/// Number of ember variants in icons/effects/lava_embers.dmi. Half the lava tiles get none.
#define LAVA_EMBER_KINDS 12
/// How many tiles hot lava's surface layers span before they repeat, see icons/turf/floors/lava_surface.dmi
#define LAVA_SURFACE_SIZE 8
/// The two heat maps repeat every 11 and 13 tiles. Together they only repeat every 143.
#define LAVA_HEAT_A_SIZE 11
#define LAVA_HEAT_B_SIZE 13
/// Number of bubble variants. One hot lava tile in LAVA_BUBBLE_EVERY gets one.
#define LAVA_BUBBLE_KINDS 24
#define LAVA_BUBBLE_EVERY 4
/// Light range and power of lava at the edge of a pool, which lights the ground around it
#define LAVA_SHORE_LIGHT_RANGE 4
#define LAVA_SHORE_LIGHT_POWER 1.25
/// How near hot lava a player stands to see the heat at the edges of their screen, in tiles
#define LAVA_HEAT_SCREEN_RANGE 2
/// Number of hot lava tiles that near for the heat to show at full strength
#define LAVA_HEAT_SCREEN_FULL 12
/// Size of a map chunk in tiles, for checking if a player is near lava
#define LAVA_EFFECT_CHUNK 16
/// How many tiles past the edges of a player's screen the big lava layer pictures reach
#define LAVA_LAYERS_MARGIN 2

/**
 * Lava turf, burns things that are on it.
 * Currently a subtype of floor so that footsteps work on it.
 * Perhaps we could move it down to /turf/simulated/lava someday, as I dont think footsteps over lava are very important.
 */
/turf/simulated/floor/lava
	name = "lava"
	desc = "Extremely hot liquefied rock, exceptionally dangerous to anything without proper protection. It's very viscous and will slow down anything going through it."
	icon = 'icons/turf/floors/lava.dmi'
	icon_state = "lava-255"
	base_icon_state = "lava"
	gender = PLURAL //"That's some lava."
	baseturf = /turf/simulated/floor/lava //lava all the way down
	slowdown = 2
	light_range = 2
	light_power = 0.75
	light_color = LIGHT_COLOR_MOLTEN_LAVA
	footstep = FOOTSTEP_LAVA
	barefootstep = FOOTSTEP_LAVA
	clawfootstep = FOOTSTEP_LAVA
	heavyfootstep = FOOTSTEP_LAVA
	smoothing_flags = SMOOTH_BITMASK | SMOOTH_BORDER
	smoothing_groups = list(SMOOTH_GROUP_TURF, SMOOTH_GROUP_FLOOR_LAVA)
	canSmoothWith = list(SMOOTH_GROUP_FLOOR_LAVA)
	intact = FALSE
	floor_tile = null
	real_layer = PLATING_LAYER
	rust_resistance = RUST_RESISTANCE_ABSOLUTE
	/// Does this lava get the heat haze, embers and bright shore light? Plasma doesn't.
	var/hot_looks = TRUE
	/// Glow overlays for the current sprite, see update_lava_glow()
	var/list/lava_glow_overlays

/turf/simulated/floor/lava/Initialize(mapload)
	if(hot_looks)
		// Under the floor plane, with its layers over it
		plane = LAVA_PLANE
		// Before the parent so its first light is already the right one
		if(is_lava_shore())
			light_range = LAVA_SHORE_LIGHT_RANGE
			light_power = LAVA_SHORE_LIGHT_POWER
	. = ..()
	// Under the edge overlays update_lava_glow() adds
	if(hot_looks)
		add_overlay(get_lava_surface(x, y))
	update_lava_glow()
	add_lava_effect_tile(src)
	if(!hot_looks)
		return
	// Half the tiles get sparks. The roll's lowest bit says which, the rest picks the kind.
	var/ember_roll = lava_hash(x, y, 1)
	if(!(ember_roll % 2))
		add_overlay(get_lava_embers(round(ember_roll / 2) % LAVA_EMBER_KINDS))
	if(!mapload)
		update_lava_lights_around(src)

/turf/simulated/floor/lava/Destroy()
	remove_lava_effect_tile(src)
	return ..()

/turf/simulated/floor/lava/ChangeTurf(path, defer_change = FALSE, keep_icon = TRUE, ignore_air = FALSE, copy_existing_baseturf = TRUE)
	. = ..()
	// The lava around may be at the shore now
	if(.)
		update_lava_lights_around(.)

/turf/simulated/floor/lava/set_smoothed_icon_state(new_junction)
	. = ..()
	update_lava_glow()

/// Swaps in the emissive and bloom overlays for the current sprite. Only its molten parts glow.
/turf/simulated/floor/lava/proc/update_lava_glow()
	if(lava_glow_overlays)
		cut_overlay(lava_glow_overlays)
	// Hot lava lights itself by its heat, see the lava self glow plane master
	lava_glow_overlays = list(get_lava_glow(icon, icon_state, hot_looks ? LAVA_AREA_PLANE : EMISSIVE_PLANE), get_lava_glow(icon, icon_state, LAVA_GLOW_PLANE))
	if(hot_looks && !isnull(smoothing_junction) && smoothing_junction != 255)
		lava_glow_overlays += get_lava_edge(smoothing_junction)
	if(hot_looks)
		// No spill onto the ground beside a pool's west or east edge
		var/side = ""
		if(!isnull(smoothing_junction))
			side = "[(smoothing_junction & WEST) ? "" : "w"][(smoothing_junction & EAST) ? "" : "e"]"
		var/kind = lava_hash(x, y, 3) % (side ? LAVA_HAZE_EDGE_KINDS : LAVA_HAZE_KINDS)
		lava_glow_overlays += get_lava_heat_haze(kind, side)
	add_overlay(lava_glow_overlays)

/// Is this lava at the edge of its pool, next to something that isn't lava?
/turf/simulated/floor/lava/proc/is_lava_shore()
	for(var/turf/T as anything in RANGE_TURFS(1, src))
		if(!istype(T, /turf/simulated/floor/lava))
			return TRUE
	return FALSE

/// Gives hot lava the bright light at the shore and the normal one inside the pool
/turf/simulated/floor/lava/proc/update_lava_light()
	if(!hot_looks || !initialized)
		return
	var/shore = is_lava_shore()
	var/want_range = shore ? LAVA_SHORE_LIGHT_RANGE : initial(light_range)
	if(light_range != want_range)
		set_light(want_range, shore ? LAVA_SHORE_LIGHT_POWER : initial(light_power))

/// Updates the light of the lava on and around `centre` after it turned into lava or stopped being lava
/proc/update_lava_lights_around(turf/centre)
	for(var/turf/simulated/floor/lava/L in RANGE_TURFS(1, centre))
		L.update_lava_light()

/turf/simulated/floor/lava/ex_act()
	return

/turf/simulated/floor/lava/acid_act(acidpwr, acid_volume)
	return

/turf/simulated/floor/lava/Entered(atom/movable/AM)
	..()
	if(burn_stuff(AM))
		START_PROCESSING(SSprocessing, src)

/turf/simulated/floor/lava/hitby(atom/movable/AM, skipcatch, hitpush, blocked, datum/thrownthing/throwingdatum)
	if(burn_stuff(AM))
		START_PROCESSING(SSprocessing, src)

/turf/simulated/floor/lava/process()
	if(!burn_stuff())
		STOP_PROCESSING(SSprocessing, src)

/turf/simulated/floor/lava/singularity_act()
	return

/turf/simulated/floor/lava/singularity_pull(S, current_size)
	return

/turf/simulated/floor/plating/lava/make_plating()
	return

/turf/simulated/floor/plating/lava/remove_plating()
	return

/turf/simulated/floor/plating/lava/get_smooth_underlay_icon(mutable_appearance/underlay_appearance, turf/asking_turf, adjacency_dir)
	underlay_appearance.icon = 'icons/turf/floors.dmi'
	underlay_appearance.icon_state = "basalt"
	return TRUE

/turf/simulated/floor/lava/is_safe()
	if(find_safeties() && ..())
		return TRUE
	return FALSE

/turf/simulated/floor/lava/CanPathfindPass(to_dir, datum/can_pass_info/pass_info)
	if(!pass_info.is_living)
		return TRUE

	return pass_info.is_flying || pass_info.is_megafauna || (locate(/obj/structure/bridge_walkway) in src)

/turf/simulated/floor/lava/proc/burn_stuff(AM)
	. = FALSE

	if(find_safeties())
		return FALSE

	var/thing_to_check = src
	if(AM)
		thing_to_check = list(AM)
	for(var/atom/thing in thing_to_check)
		if(HAS_TRAIT(thing, TRAIT_FLYING))
			continue	//YOU'RE FLYING OVER IT

		if(isobj(thing))
			var/obj/O = thing
			if(!O.simulated)
				continue
			if((O.resistance_flags & (LAVA_PROOF|INDESTRUCTIBLE)) || O.throwing)
				continue
			. = TRUE
			if((O.resistance_flags & (ON_FIRE)))
				continue
			if(!(O.resistance_flags & FLAMMABLE))
				O.resistance_flags |= FLAMMABLE //Even fireproof things burn up in lava
			if(O.resistance_flags & FIRE_PROOF)
				O.resistance_flags &= ~FIRE_PROOF
			if(O.armor.getRating(FIRE) > 50) //obj with 100% fire armor still get slowly burned away.
				O.armor = O.armor.setRating(fire_value = 50)
			O.fire_act(10000, 1000)

		else if(isliving(thing))
			. = TRUE
			var/mob/living/L = thing
			var/buckle_check = L.buckling
			if(!buckle_check)
				buckle_check = L.buckled
			if(isobj(buckle_check))
				var/obj/O = buckle_check
				if(O.resistance_flags & LAVA_PROOF)
					continue
			else if(isliving(buckle_check))
				var/mob/living/live = buckle_check
				if("lava" in live.weather_immunities)
					continue

			if("lava" in L.weather_immunities)
				continue

			L.adjustFireLoss(20)
			if(L) //mobs turning into object corpses could get deleted here.
				L.adjust_fire_stacks(20)
				L.IgniteMob()

/// Lava isn't a good foundation to build on.
/turf/simulated/floor/lava/item_interaction(mob/living/user, obj/item/used, list/modifiers)
	if(istype(used, /obj/item/stack/rods/lava))
		var/obj/item/stack/rods/lava/R = used
		var/obj/structure/lattice/lava/H = locate(/obj/structure/lattice/lava, src)
		if(H)
			to_chat(user, SPAN_WARNING("There is already a lattice here!"))
			return ITEM_INTERACT_COMPLETE
		if(R.use(1))
			to_chat(user, SPAN_WARNING("You construct a lattice."))
			playsound(src, 'sound/weapons/genhit.ogg', 50, TRUE)
			new /obj/structure/lattice/lava(locate(x, y, z))
			return ITEM_INTERACT_COMPLETE
		else
			to_chat(user, SPAN_WARNING("You need one rod to build a heatproof lattice."))
			return ITEM_INTERACT_COMPLETE

	if(istype(used, /obj/item/stack/tile/plasteel))
		var/obj/structure/lattice/L = locate(/obj/structure/lattice/lava, src)
		if(!L)
			to_chat(user, SPAN_WARNING("The plating is going to need some support! Place metal rods first."))
			return ITEM_INTERACT_COMPLETE
		var/obj/item/stack/tile/plasteel/S = used
		if(S.use(1))
			qdel(L)
			playsound(src, 'sound/weapons/genhit.ogg', 50, 1)
			to_chat(user, SPAN_NOTICE("You build a floor."))
			ChangeTurf(/turf/simulated/floor/plating, keep_icon = FALSE)
			return ITEM_INTERACT_COMPLETE
		else
			to_chat(user, SPAN_WARNING("You need one floor tile to build a floor!"))
			return ITEM_INTERACT_COMPLETE

/turf/simulated/floor/lava/screwdriver_act()
	return

/turf/simulated/floor/lava/welder_act()
	return

/turf/simulated/floor/lava/break_tile()
	return

/turf/simulated/floor/lava/burn_tile()
	return

/turf/simulated/floor/lava/can_cross_safely(atom/movable/crossing)
	if(isliving(crossing))
		var/mob/living/crosser = crossing
		return (locate(/obj/structure/bridge_walkway) in src) || HAS_TRAIT(crossing, TRAIT_FLYING) || ("lava" in crosser.weather_immunities)
	return locate(/obj/structure/bridge_walkway) in src || HAS_TRAIT(crossing, TRAIT_FLYING)

/turf/simulated/floor/lava/lava_land_surface
	oxygen = LAVALAND_OXYGEN
	nitrogen = LAVALAND_NITROGEN
	temperature = LAVALAND_TEMPERATURE
	atmos_mode = ATMOS_MODE_EXPOSED_TO_ENVIRONMENT
	atmos_environment = ENVIRONMENT_LAVALAND
	baseturf = /turf/simulated/floor/chasm/straight_down/lava_land_surface

/turf/simulated/floor/lava/lava_land_surface/plasma
	name = "liquid plasma"
	desc = "A flowing stream of chilled liquid plasma. You probably shouldn't get in."
	icon = 'icons/turf/floors/liquidplasma.dmi'
	icon_state = "liquidplasma-255"
	base_icon_state = "liquidplasma"
	baseturf = /turf/simulated/floor/lava/lava_land_surface/plasma
	hot_looks = FALSE

	light_range = 3
	light_color = LIGHT_COLOR_PINK

/turf/simulated/floor/lava/lava_land_surface/plasma/examine(mob/user)
	. = ..()
	. += SPAN_NOTICE("Some <b>liquid plasma<b> could probably be scooped up with a <b>container</b>.")

/turf/simulated/floor/lava/lava_land_surface/plasma/item_interaction(mob/living/user, obj/item/used, list/modifiers)
	if(!used.is_open_container())
		return ..()
	if(!used.reagents.add_reagent("plasma", 10))
		to_chat(user, SPAN_WARNING("[used] is full."))
		return ITEM_INTERACT_COMPLETE

	to_chat(user, SPAN_NOTICE("You scoop out some plasma from the [src] using [used]."))
	return ITEM_INTERACT_COMPLETE

/turf/simulated/floor/lava/lava_land_surface/plasma/burn_stuff(AM)
	. = FALSE
	if(find_safeties())
		return FALSE

	var/thing_to_check = src
	if(AM)
		thing_to_check = list(AM)
	for(var/atom/thing in thing_to_check)
		if(HAS_TRAIT(thing, TRAIT_FLYING))
			continue	//YOU'RE FLYING OVER IT

		if(isobj(thing))
			var/obj/O = thing
			if(!O.simulated)
				continue
			if((O.resistance_flags & (LAVA_PROOF|INDESTRUCTIBLE)) || O.throwing)
				continue
			. = TRUE
			if(O.resistance_flags & ON_FIRE)
				continue
			if(!(O.resistance_flags & FLAMMABLE))
				O.resistance_flags |= FLAMMABLE //Even fireproof things burn up in lava
			if(O.resistance_flags & FIRE_PROOF)
				O.resistance_flags &= ~FIRE_PROOF
			if(O.armor.getRating(FIRE) > 50) //obj with 100% fire armor still get slowly burned away.
				O.armor = O.armor.setRating(fire_value = 50)
			O.fire_act(10000, 1000)

		if(!isliving(thing))
			continue
		. = TRUE
		var/mob/living/burn_living = thing
		if(HAS_TRAIT(burn_living, TRAIT_FLYING))
			continue	//YOU'RE FLYING OVER IT
		var/buckle_check = burn_living.buckling
		if(!buckle_check)
			buckle_check = burn_living.buckled
		if(isobj(buckle_check))
			var/obj/O = buckle_check
			if(O.resistance_flags & LAVA_PROOF)
				continue
		else if(isliving(buckle_check))
			var/mob/living/live = buckle_check
			if("lava" in live.weather_immunities)
				continue
		if("lava" in burn_living.weather_immunities)
			continue
		burn_living.adjustFireLoss(2)
		if(QDELETED(burn_living))
			return
		burn_living.adjust_fire_stacks(20) //dipping into a stream of plasma would probably make you more flammable than usual
		burn_living.IgniteMob()
		burn_living.adjust_bodytemperature(-rand(50, 65)) //its cold, man
		if(!ishuman(burn_living) || prob(65))
			return
		var/mob/living/carbon/human/burn_human = burn_living
		var/datum/species/burn_species = burn_human.dna.species
		if(istype(burn_species, /datum/species/plasmaman) || istype(burn_species, /datum/species/machine)) //ignore plasmamen/robotic species.
			return

		burn_human.adjustToxLoss(15) //Cold mutagen is bad for you, more at 11.
		burn_human.adjustFireLoss(15)

/turf/simulated/floor/lava/mapping_lava
	name = "Adaptive lava / chasm / plasma"
	icon_state = "mappinglava"
	base_icon_state = "mappinglava"
	baseturf = /turf/simulated/floor/lava/mapping_lava
	oxygen = LAVALAND_OXYGEN
	nitrogen = LAVALAND_NITROGEN
	temperature = LAVALAND_TEMPERATURE
	atmos_mode = ATMOS_MODE_EXPOSED_TO_ENVIRONMENT
	atmos_environment = ENVIRONMENT_LAVALAND

/turf/simulated/floor/lava/mapping_lava/normal_air
	oxygen = MOLES_O2STANDARD
	nitrogen = MOLES_N2STANDARD
	temperature = T20C
	atmos_mode = ATMOS_MODE_SEALED
	atmos_environment = null

/turf/simulated/floor/lava/plasma
	name = "liquid plasma"
	desc = "A swirling pit of liquid plasma. It bubbles ominously."
	icon = 'icons/turf/floors/liquidplasma.dmi'
	icon_state = "liquidplasma-255"
	base_icon_state = "liquidplasma"
	baseturf = /turf/simulated/floor/lava/plasma
	hot_looks = FALSE
	light_range = 3
	light_color = LIGHT_COLOR_PINK

// special turf for the asteroid core on EmeraldStation
/turf/simulated/floor/lava/plasma/fuming
	baseturf = /turf/simulated/floor/lava/plasma/fuming
	atmos_mode = ATMOS_MODE_NO_DECAY

	// Hot Ass Plasma lava
	temperature = 1000
	oxygen = 0
	nitrogen = 0
	carbon_dioxide = 1.2
	toxins = 10

/turf/simulated/floor/lava/mapping_lava/Initialize(mapload)
	. = ..()
	return INITIALIZE_HINT_LATELOAD //Lateload is needed, otherwise atmos does not setup right on the turf roundstart, leading it to be vacume. This is bad.

/turf/simulated/floor/lava/mapping_lava/LateInitialize()
	. = ..()
	if(SSmapping.lavaland_theme?.primary_turf_type)
		ChangeTurf(SSmapping.lavaland_theme.primary_turf_type, ignore_air = TRUE)

/// Returns the heat haze overlay for `kind`, shared by every lava tile
/proc/get_lava_heat_haze(kind, side = "")
	var/static/list/made = list()
	var/state = side ? "shimmer-[kind]-[side]" : "shimmer-[kind]"
	. = made[state]
	if(.)
		return
	// The gravity pulse plane already warps the screen. The haze is never seen itself, it ripples what's behind it.
	var/mutable_appearance/shimmer = mutable_appearance('icons/effects/lava_haze.dmi', state, plane = GRAVITY_PULSE_PLANE, appearance_flags = KEEP_APART | RESET_COLOR)
	shimmer.pixel_x = -16
	. = shimmer
	made[state] = .

/// Returns the glow overlay for a lava sprite on `plane`, shared by every tile with that sprite
/proc/get_lava_glow(icon, icon_state, plane)
	var/static/list/made = list()
	var/key = "[icon]|[icon_state]|[plane]"
	. = made[key]
	if(.)
		return
	var/mutable_appearance/glow = mutable_appearance(icon, icon_state, plane = plane)
	if(plane == LAVA_AREA_PLANE)
		// All of the lava is white here. Edge sprites have grey rock and red lava, and red over blue tells them apart.
		glow.color = list(0, 0, 0, 25, 0, 0, 0, 0, 0, 0, 0, -25, 0, 0, 0, 0, 1, 1, 1, 0)
	else if(plane == EMISSIVE_PLANE)
		// Alpha comes from brightness. The grey crust doesn't glow and the molten rock glows fully.
		glow.color = list(0, 0, 0, 3, 0, 0, 0, 2.4, 0, 0, 0, 0.6, 0, 0, 0, 0, 1, 1, 1, -1.44)
	else
		// The same on the lava glow plane, keeping the sprite's own colours
		glow.color = list(1, 0, 0, 3, 0, 1, 0, 2.4, 0, 0, 1, 0.6, 0, 0, 0, 0, 0, 0, 0, -1.44)
	made[key] = glow
	return glow

/// Returns a scrambled number from 0 to 8166 for map position `x`, `y`, different for each `salt`
/proc/lava_hash(x, y, salt = 0)
	// Every step stays under 2^24, the biggest whole number BYOND keeps exact
	var/h = (x * 7919 + y * 4271 + salt * 6007) % 8191
	h = (h * 1543 + y * 97 + (x * y) % 251 * 29 + salt * 131) % 8179
	h = (h * 2027 + x * 61 + salt * 389) % 8171
	return (h * 1301 + y * 53) % 8167

/// Returns hot lava's layers, heat maps and flow maps at map position `x`, `y`, and maybe a bubble
/proc/get_lava_surface(x, y)
	// One roll gives both the chance of a bubble and its kind. Every kind is equally likely.
	var/roll = lava_hash(x, y, 2)
	var/bubble = (roll % LAVA_BUBBLE_EVERY) ? -1 : round(roll / LAVA_BUBBLE_EVERY) % LAVA_BUBBLE_KINDS
	. = get_lava_layers("[x % LAVA_SURFACE_SIZE]-[y % LAVA_SURFACE_SIZE]") + list(
		get_lava_piece("heata-[x % LAVA_HEAT_A_SIZE]-[y % LAVA_HEAT_A_SIZE]", LAVA_HEAT_PLANE),
		get_lava_piece("heatb-[x % LAVA_HEAT_B_SIZE]-[y % LAVA_HEAT_B_SIZE]", LAVA_HEAT_B_PLANE),
	)
	if(bubble >= 0)
		. += get_lava_piece("bubble-[bubble]", FLOAT_PLANE)

/// Returns the lava_surface.dmi state `icon_state` on `plane`, made once
/proc/get_lava_piece(icon_state, plane)
	var/static/list/made = list()
	. = made[icon_state]
	if(!.)
		. = made[icon_state] = mutable_appearance('icons/turf/floors/lava_surface.dmi', icon_state, plane = plane)

/// Returns the molten layer and flow maps that repeat every LAVA_SURFACE_SIZE tiles for `piece` "x-y", made once.
/// The other layers are a few big pictures for each player, see place_lava_layers(). Those cost the client far less.
/proc/get_lava_layers(piece)
	var/static/list/made = list()
	. = made[piece]
	if(.)
		return
	. = list(
		mutable_appearance('icons/turf/floors/lava_surface.dmi', "molten-[piece]"),
		mutable_appearance('icons/turf/floors/lava_surface.dmi', "flowa-[piece]", plane = LAVA_FLOW_A_PLANE),
		mutable_appearance('icons/turf/floors/lava_surface.dmi', "flowb-[piece]", plane = LAVA_FLOW_B_PLANE),
	)
	made[piece] = .

/// Returns `cols` by `rows` big pictures of each lava layer, made once. Their planes' masks keep them on the lava.
/proc/get_lava_layer_sheet(cols, rows)
	var/static/list/made = list()
	var/key = "[cols]x[rows]"
	. = made[key]
	if(.)
		return
	var/static/list/layer_planes = list(
		"red" = LAVA_RED_PLANE,
		"causticA" = LAVA_CAUSTIC_A_PLANE,
		"causticB" = LAVA_CAUSTIC_B_PLANE,
		"hot" = LAVA_HOT_PLANE,
		"crust" = LAVA_CRUST_PLANE,
		"rockglow" = LAVA_ROCK_GLOW_PLANE,
		"trail" = LAVA_TRAIL_PLANE,
		"trailorder" = LAVA_TRAIL_ORDER_PLANE,
	)
	var/size = LAVA_SURFACE_SIZE * world.icon_size
	var/mutable_appearance/sheet = new()
	sheet.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	for(var/layer_name in layer_planes)
		for(var/column in 0 to cols - 1)
			for(var/row in 0 to rows - 1)
				var/mutable_appearance/picture = mutable_appearance('icons/turf/floors/lava_layers.dmi', layer_name, plane = layer_planes[layer_name])
				picture.pixel_x = column * size
				picture.pixel_y = row * size
				picture.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
				sheet.overlays += picture
	made[key] = sheet
	return sheet

/// Returns hot lava's edge for smoothing `junction`
/proc/get_lava_edge(junction)
	var/static/list/made = list()
	. = made["[junction]"]
	if(.)
		return
	var/mutable_appearance/cooling = mutable_appearance('icons/turf/floors/lava_surface.dmi', "cooling-[junction]", plane = LAVA_HEAT_PLANE)
	cooling.blend_mode = BLEND_MULTIPLY
	var/mutable_appearance/cooling_b = mutable_appearance('icons/turf/floors/lava_surface.dmi', "cooling-[junction]", plane = LAVA_HEAT_B_PLANE)
	cooling_b.blend_mode = BLEND_MULTIPLY
	. = list(
		cooling,
		cooling_b,
		mutable_appearance('icons/turf/floors/lava_surface.dmi', "cool-[junction]", plane = LAVA_COOLING_PLANE),
		mutable_appearance('icons/turf/floors/lava_surface.dmi', "rim-[junction]", plane = FLOOR_PLANE),
		mutable_appearance('icons/turf/floors/lava_surface.dmi', "calm-[junction]", plane = LAVA_FLOW_A_PLANE),
		mutable_appearance('icons/turf/floors/lava_surface.dmi', "calm-[junction]", plane = LAVA_FLOW_B_PLANE),
	)
	made["[junction]"] = .

/// Returns sparks rising off lava for `kind`, on a plane over the lighting that never catches clicks
/proc/get_lava_embers(kind)
	var/static/list/made = list()
	. = made["[kind]"]
	if(.)
		return
	. = mutable_appearance('icons/effects/lava_embers.dmi', "embers-[kind]", plane = LAVA_EMBER_PLANE, appearance_flags = KEEP_APART | RESET_COLOR)
	made["[kind]"] = .

// MARK: Bloom only near lava

/// Lava tile count per map chunk, keyed "z:x:y"
GLOBAL_LIST_EMPTY(lava_effect_chunks)
GLOBAL_DATUM(lava_effects_watcher, /datum/lava_effects_watcher)

/proc/lava_effect_chunk_key(turf/T)
	return "[T.z]:[round(T.x / LAVA_EFFECT_CHUNK)]:[round(T.y / LAVA_EFFECT_CHUNK)]"

/// Counts a new lava tile in its chunk
/proc/add_lava_effect_tile(turf/T)
	GLOB.lava_effect_chunks[lava_effect_chunk_key(T)] += 1
	if(!GLOB.lava_effects_watcher)
		GLOB.lava_effects_watcher = new

/// Takes a lava tile out of its chunk's count
/proc/remove_lava_effect_tile(turf/T)
	var/key = lava_effect_chunk_key(T)
	var/left = GLOB.lava_effect_chunks[key] - 1
	if(left > 0)
		GLOB.lava_effect_chunks[key] = left
	else
		GLOB.lava_effect_chunks -= key

/// Is there lava in `T`'s chunk or the chunks around it? Reaches a bit past the player's screen
/proc/lava_effects_near(turf/T)
	var/cx = round(T.x / LAVA_EFFECT_CHUNK)
	var/cy = round(T.y / LAVA_EFFECT_CHUNK)
	for(var/dx in -1 to 1)
		for(var/dy in -1 to 1)
			if(GLOB.lava_effect_chunks["[T.z]:[cx + dx]:[cy + dy]"])
				return TRUE
	return FALSE

/// Turns lava's bloom on only for players near lava. It costs GPU time even with no lava on screen.
/datum/lava_effects_watcher

/datum/lava_effects_watcher/New()
	START_PROCESSING(SSprocessing, src)

/datum/lava_effects_watcher/process()
	for(var/client/C as anything in GLOB.clients)
		var/mob/viewer = C.mob
		var/datum/hud/hud = viewer?.hud_used
		if(!hud)
			continue
		var/turf/T = get_turf(C.eye)
		var/near = !!(T && lava_effects_near(T))
		if(near != hud.lava_effects_on)
			hud.set_lava_effects(near)
		else if(near)
			// Catches a view that moved without a step, like a camera console's
			hud.place_lava_layers()
		// Living mobs right by hot lava get the heat at the edges of their screen. More lava makes it stronger.
		var/lava_close = (near && isliving(viewer)) ? count_lava_close(get_turf(viewer)) : 0
		if(lava_close)
			var/fresh = !viewer.screens["lava_heat"]
			var/atom/movable/screen/fullscreen/heat = viewer.overlay_fullscreen("lava_heat", /atom/movable/screen/fullscreen/stretch/lava_heat)
			if(fresh)
				heat.alpha = 0
			var/strength = round(min(lava_close / LAVA_HEAT_SCREEN_FULL, 1) * 255)
			if(heat.alpha != strength)
				animate(heat, alpha = strength, time = 1 SECONDS)
		else if(viewer.screens["lava_heat"])
			viewer.clear_fullscreen("lava_heat", 1 SECONDS)

/// Returns how many hot lava tiles are within LAVA_HEAT_SCREEN_RANGE tiles of `T`
/proc/count_lava_close(turf/T)
	. = 0
	if(!T)
		return
	for(var/turf/simulated/floor/lava/L in RANGE_TURFS(LAVA_HEAT_SCREEN_RANGE, T))
		if(L.hot_looks)
			.++

/// Glaring orange edges on the screen of a player standing by hot lava
/atom/movable/screen/fullscreen/stretch/lava_heat
	icon = 'icons/effects/lava_heat_screen.dmi'
	icon_state = "heat"
	blend_mode = BLEND_ADD

/datum/hud/proc/set_lava_effects(on)
	lava_effects_on = on
	for(var/plane in plane_masters)
		var/atom/movable/screen/plane_master/master = plane_masters[plane]
		if(!master.lava_effect)
			continue
		master.set_lava_effects(on)
		if(on)
			mymob?.client?.screen |= master
	if(on)
		var/client/viewer = mymob?.client
		if(viewer)
			if(!viewer.lava_layers)
				viewer.lava_layers = new
			viewer.images |= viewer.lava_layers
			place_lava_layers()
	else
		remove_lava_planes()
	// How much hot lava lights itself goes into the emissive plane before its colours are made a mask
	var/atom/movable/screen/plane_master/emissive = plane_masters["[EMISSIVE_PLANE]"]
	if(emissive && on)
		emissive.add_filter("lava_self_glow", 0, layering_filter(render_source = LAVA_SELF_GLOW_RENDER_TARGET, blend_mode = BLEND_ADD))
	else
		emissive?.remove_filter("lava_self_glow")
	// Only copy the game world plane while the bloom needs it
	var/atom/movable/screen/plane_master/world_master = plane_masters["[GAME_PLANE]"]
	if(world_master)
		world_master.render_target = on ? GAME_PLANE_RENDER_TARGET : null

/// Takes lava's plane masters and big layer pictures off the player's screen
/datum/hud/proc/remove_lava_planes()
	var/client/viewer = mymob?.client
	if(!viewer)
		return
	for(var/plane in plane_masters)
		var/atom/movable/screen/plane_master/master = plane_masters[plane]
		if(master.lava_effect)
			viewer.screen -= master
	viewer.images -= viewer.lava_layers

/// Lines the big pictures of lava's layers up with the map under the player's view. Called when the view moves.
/datum/hud/proc/place_lava_layers()
	var/client/viewer = mymob?.client
	var/image/layers = viewer?.lava_layers
	if(!layers)
		return
	var/turf/here = get_turf(viewer.eye)
	if(!here)
		layers.loc = null
		return
	var/list/view_size = getviewsize(viewer.view)
	// How many tiles the pictures reach left and right of the middle of the screen, and up and down
	var/reach_x = round(view_size[1] / 2) + LAVA_LAYERS_MARGIN
	var/reach_y = round(view_size[2] / 2) + LAVA_LAYERS_MARGIN
	// The bottom left picture starts on a tile where the layers start over
	var/left = FLOOR(here.x - reach_x, LAVA_SURFACE_SIZE)
	var/bottom = FLOOR(here.y - reach_y, LAVA_SURFACE_SIZE)
	layers.appearance = get_lava_layer_sheet(CEILING(2 * reach_x / LAVA_SURFACE_SIZE, 1) + 1, CEILING(2 * reach_y / LAVA_SURFACE_SIZE, 1) + 1)
	layers.pixel_x = (left - here.x) * world.icon_size
	layers.pixel_y = (bottom - here.y) * world.icon_size
	layers.loc = here

#undef LAVA_HAZE_KINDS
#undef LAVA_HAZE_EDGE_KINDS
#undef LAVA_EMBER_KINDS
#undef LAVA_SURFACE_SIZE
#undef LAVA_HEAT_A_SIZE
#undef LAVA_HEAT_B_SIZE
#undef LAVA_BUBBLE_KINDS
#undef LAVA_BUBBLE_EVERY
#undef LAVA_SHORE_LIGHT_RANGE
#undef LAVA_SHORE_LIGHT_POWER
#undef LAVA_HEAT_SCREEN_RANGE
#undef LAVA_HEAT_SCREEN_FULL
#undef LAVA_EFFECT_CHUNK
#undef LAVA_LAYERS_MARGIN
