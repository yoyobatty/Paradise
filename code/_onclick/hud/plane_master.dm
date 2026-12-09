/atom/movable/screen/plane_master
	screen_loc = "CENTER"
	icon_state = "blank"
	appearance_flags = PLANE_MASTER|NO_CLIENT_COLOR
	blend_mode = BLEND_OVERLAY
	var/show_alpha = 255
	var/hide_alpha = 0
	/// Is this plane master only used for lava's bloom?
	var/lava_effect = FALSE
	/// Is lava's bloom off right now? Starts off, see /datum/lava_effects_watcher
	var/lava_effects_off = TRUE
	/// How far this plane flows with hot lava's two flow maps, in pixels, see start_lava_flow()
	var/lava_flow_size = 0
	/// Has the player turned distortion effects off? Then no heat haze or warps, and lava doesn't flow
	var/distortion_off = FALSE
	/// How long one wave of this plane's flow takes to pass
	var/lava_flow_period = LAVA_FLOW_PERIOD
	/// Does this plane use the two flow maps the other way round? Its waves then differ from the other planes'.
	var/lava_flow_swapped = FALSE
	/// Render target of the mask a hot lava layer shows through
	var/lava_mask_target
	/// Render target of a second mask it shows through as well
	var/lava_second_mask_target
	/// Does the layer show only where its mask is empty?
	var/lava_mask_inverse = FALSE
	/// Colour matrix that turns hot lava's heat map into a layer's mask. Heat is read from red, the mask goes to alpha.
	var/list/lava_threshold

/atom/movable/screen/plane_master/Initialize(mapload)
	. = ..()
	if(lava_mask_target)
		add_filter("splat", 3, alpha_mask_filter(render_source = lava_mask_target, flags = lava_mask_inverse ? MASK_INVERSE : null))
	if(lava_second_mask_target)
		add_filter("splat_second", 4, alpha_mask_filter(render_source = lava_second_mask_target))
	if(lava_threshold)
		add_filter("heat", 1, layering_filter(render_source = LAVA_HEAT_RENDER_TARGET))
		add_filter("heat_b", 2, layering_filter(render_source = LAVA_HEAT_B_RENDER_TARGET, blend_mode = BLEND_ADD))
		add_filter("threshold", 3, color_matrix_filter(lava_threshold))

/atom/movable/screen/plane_master/proc/Show(override)
	alpha = override || show_alpha

/atom/movable/screen/plane_master/proc/Hide(override)
	alpha = override || hide_alpha

//Why do plane masters need a backdrop sometimes? Read http://www.byond.com/forum/?post=2141928
//Trust me, you need one. Period. If you don't think you do, you're doing something extremely wrong.
/atom/movable/screen/plane_master/proc/backdrop(mob/mymob)
	distortion_off = !!(mymob?.client?.prefs?.toggles3 & PREFTOGGLE_3_DISABLE_DISTORTION)
	if(distortion_off)
		remove_filter(list("displace", "lava_flow_a", "lava_flow_b"))
		return
	if(lava_flow_size)
		start_lava_flow()
	// Hidden lava planes are only maps and masks. Bending them with the heat haze would waste a full screen pass.
	if(lava_effect && copytext(render_target, 1, 2) == "*")
		return
	addtimer(CALLBACK(src, TYPE_PROC_REF(/atom, add_filter), "displace", 1, displacement_map_filter(render_source = GRAVITY_PULSE_RENDER_TARGET, size = 10)), 2 SECONDS)//Why a timer vs just apply on initialize / async? I don't know. It just can't be, neither works correctly. Don't lower below 2 seconds unless you can see effects through walls with no issue.

/atom/movable/screen/plane_master/floor
	name = "floor plane master"
	plane = FLOOR_PLANE
	appearance_flags = PLANE_MASTER

/atom/movable/screen/plane_master/game_world
	name = "game world plane master"
	plane = GAME_PLANE
	appearance_flags = PLANE_MASTER

/atom/movable/screen/plane_master/game_world/backdrop(mob/mymob)
	. = ..() //if you delete it so help me god
	clear_filters()
	if(istype(mymob) && mymob.client && mymob.client.prefs && (mymob.client.prefs.toggles & PREFTOGGLE_AMBIENT_OCCLUSION))
		add_filter("AO", 1, drop_shadow_filter(x = 0, y = -2, size = 4, color = "#04080FAA"))

/atom/movable/screen/plane_master/lighting
	name = "lighting plane master"
	plane = LIGHTING_PLANE
	appearance_flags = PLANE_MASTER
	blend_mode = BLEND_MULTIPLY
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/atom/movable/screen/plane_master/lighting/backdrop(mob/mymob)
	. = ..()
	mymob.overlay_fullscreen("lighting_backdrop_lit", /atom/movable/screen/fullscreen/stretch/lighting_backdrop/lit)
	mymob.overlay_fullscreen("lighting_backdrop_unlit", /atom/movable/screen/fullscreen/stretch/lighting_backdrop/unlit)

/atom/movable/screen/plane_master/lighting/Initialize(mapload)
	. = ..()
	add_filter("emissives", 1, alpha_mask_filter(render_source = EMISSIVE_RENDER_TARGET, flags = MASK_INVERSE))

/atom/movable/screen/plane_master/point
	name = "point plane master"
	plane = POINT_PLANE
	appearance_flags = PLANE_MASTER //should use client color

/atom/movable/screen/plane_master/point/backdrop(mob/mymob)
	if(istype(mymob) && mymob.client && mymob.client.prefs)
		alpha = (mymob.client.prefs.toggles2 & PREFTOGGLE_2_THOUGHT_BUBBLE) ? 255 : 0

/atom/movable/screen/plane_master/cogbar
	name = "cogbar plane master"
	plane = COGBAR_PLANE
	appearance_flags = PLANE_MASTER //should use client color

/atom/movable/screen/plane_master/cogbar/backdrop(mob/mymob)
	if(istype(mymob) && mymob.client?.prefs)
		alpha = (mymob.client.prefs.toggles3 & PREFTOGGLE_3_COGBAR_ANIMATIONS) ? 255 : 0

/**
  * Things placed on this mask the lighting plane. Doesn't render directly.
  *
  * Gets masked by blocking plane. Use for things that you want blocked by
  * mobs, items, etc.
  */
/atom/movable/screen/plane_master/emissive
	name = "emissive plane master"
	plane = EMISSIVE_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = EMISSIVE_RENDER_TARGET

/atom/movable/screen/plane_master/emissive/Initialize(mapload)
	. = ..()
	add_filter("em_block_masking", 1, color_matrix_filter(GLOB.em_mask_matrix))

/atom/movable/screen/plane_master/space
	name = "space plane master"
	plane = PLANE_SPACE
	appearance_flags = PLANE_MASTER

/atom/movable/screen/plane_master/parallax
	name = "parallax plane master"
	plane = PLANE_SPACE_PARALLAX
	appearance_flags = PLANE_MASTER
	blend_mode = BLEND_MULTIPLY

/atom/movable/screen/plane_master/blackness
	name = "blackness plane master"
	plane = BLACKNESS_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	color = list(null, null, null, "#0000", "#000f")
	blend_mode = BLEND_ADD
	appearance_flags = PLANE_MASTER | NO_CLIENT_COLOR | PIXEL_SCALE

/atom/movable/screen/plane_master/gravpulse
	name = "gravpulse plane"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	plane = GRAVITY_PULSE_PLANE
	blend_mode = BLEND_ADD
	render_target = GRAVITY_PULSE_RENDER_TARGET

/atom/movable/screen/plane_master/smoke
	name = "point plane master"
	plane = SMOKE_PLANE
	appearance_flags = PLANE_MASTER

/atom/movable/screen/plane_master/lamps
	name = "lamps plane master"
	plane = LIGHTING_LAMPS_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LIGHTING_LAMPS_RENDER_TARGET

/atom/movable/screen/plane_master/lamps/floor
	name = "floor lamps plane master"
	plane = FLOOR_LIGHTING_LAMPS_PLANE
	render_target = FLOOR_LIGHTING_LAMPS_RENDER_TARGET

/atom/movable/screen/plane_master/exposure
	name = "exposure plane master"
	plane = LIGHTING_EXPOSURE_PLANE
	appearance_flags = parent_type::appearance_flags | PIXEL_SCALE //should use client color
	blend_mode = BLEND_ADD
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/atom/movable/screen/plane_master/exposure/backdrop(mob/mymob)
	remove_filter("blur_exposure")
	alpha = 0
	if(!istype(mymob) || !(mymob?.client?.prefs?.light & LIGHT_NEW_LIGHTING))
		return
	var/enabled = mymob?.client?.prefs?.light & LIGHT_EXPOSURE

	if(enabled)
		alpha = 255
		add_filter("blur_exposure", 1, gauss_blur_filter(size = 20)) // by refs such blur is heavy, but tests were okay and this allow us more flexibility with setup. Possible point for improvements

/atom/movable/screen/plane_master/lamps_selfglow
	name = "lamps selfglow plane master"
	plane = LIGHTING_LAMPS_SELFGLOW
	appearance_flags = PLANE_MASTER //should use client color
	blend_mode = BLEND_ADD
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	var/target_rendering = LIGHTING_LAMPS_RENDER_TARGET

/atom/movable/screen/plane_master/lamps_selfglow/floor
	name = "floor lamps selfglow plane master"
	plane = FLOOR_LIGHTING_LAMPS_SELFGLOW
	target_rendering = FLOOR_LIGHTING_LAMPS_RENDER_TARGET

/atom/movable/screen/plane_master/lamps_selfglow/backdrop(mob/mymob)
	remove_filter("add_lamps_to_selfglow")
	remove_filter("lamps_selfglow_bloom")

	if(!istype(mymob) || !(mymob?.client?.prefs?.light & LIGHT_NEW_LIGHTING))
		return
	var/level = mymob?.client?.prefs?.glowlevel

	if(isnull(level))
		return
	var/bloomsize = 0
	var/bloomoffset = 0
	switch(level)
		if(GLOW_LOW)
			bloomsize = 2
			bloomoffset = 1
		if(GLOW_MED)
			bloomsize = 3
			bloomoffset = 2
		if(GLOW_HIGH)
			bloomsize = 5
			bloomoffset = 3
		else
			return

	add_filter("add_lamps_to_selfglow", 1, layering_filter(render_source = target_rendering, blend_mode = BLEND_OVERLAY))
	add_filter("lamps_selfglow_bloom", 1, bloom_filter(threshold = "#777777", size = bloomsize, offset = bloomoffset, alpha = 80))

/atom/movable/screen/plane_master/lamps_glare
	name = "lamps glare plane master"
	plane = LIGHTING_LAMPS_GLARE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	var/target_rendering = LIGHTING_LAMPS_RENDER_TARGET

/atom/movable/screen/plane_master/lamps_glare/floor
	name = "floor lamps glare plane master"
	plane = FLOOR_LIGHTING_LAMPS_GLARE
	target_rendering = FLOOR_LIGHTING_LAMPS_RENDER_TARGET

/atom/movable/screen/plane_master/lamps_glare/backdrop(mob/mymob)
	remove_filter("add_lamps_to_glare")
	remove_filter("lamps_glare")

	if(!istype(mymob) || !(mymob?.client?.prefs?.light & LIGHT_NEW_LIGHTING))
		return

	var/enabled = mymob?.client?.prefs?.light & LIGHT_GLARE

	if(enabled)
		add_filter("add_lamps_to_glare", 1, layering_filter(render_source = target_rendering, blend_mode = BLEND_ADD))
		add_filter("lamps_glare", 1, radial_blur_filter(size = 0.035))

/// Hidden plane with lava's molten pixels blurred into a glow, drawn by the above lighting plane master
/atom/movable/screen/plane_master/lava_glow
	name = "lava glow plane master"
	plane = LAVA_GLOW_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_GLOW_RENDER_TARGET
	lava_effect = TRUE
	alpha = 0

/atom/movable/screen/plane_master/lava_glow/Initialize(mapload)
	. = ..()
	// Tight, bright glow around the molten rock
	add_filter("bloom", 1, bloom_filter(threshold = "#000000", size = 3, offset = 2, alpha = 255))
	// Wider, fainter glow that pulses, see update_filters()
	add_filter("bloom_wide", 2, bloom_filter(threshold = "#000000", size = 10, offset = 2, alpha = LAVA_GLOW_WIDE_LOW))
	// Only glow around the lava, the lava itself is already lit from the emissive plane
	add_filter("not_over_lava", 3, alpha_mask_filter(render_source = EMISSIVE_RENDER_TARGET, flags = MASK_INVERSE))
	// Don't glow over mobs or objects in front of the lava
	add_filter("not_over_things", 4, alpha_mask_filter(render_source = GAME_PLANE_RENDER_TARGET, flags = MASK_INVERSE))
	// Hot lava's dark crust isn't emissive. This keeps the glow off it too.
	add_filter("not_over_hot_lava", 5, alpha_mask_filter(render_source = LAVA_AREA_RENDER_TARGET, flags = MASK_INVERSE))

// The wide glow's pulse stops whenever the filters are rebuilt. We start it again here.
/atom/movable/screen/plane_master/lava_glow/update_filters()
	. = ..()
	// Filters are null while the bloom is off
	if(lava_effects_off)
		return
	var/wide_glow = get_filter("bloom_wide")
	if(!wide_glow)
		return
	animate(wide_glow, alpha = LAVA_GLOW_WIDE_HIGH, time = 2.2 SECONDS, loop = -1, easing = SINE_EASING)
	animate(alpha = LAVA_GLOW_WIDE_LOW, time = 2.2 SECONDS, easing = SINE_EASING)

/atom/movable/screen/plane_master/lava_glow/set_lava_effects(on)
	. = ..()
	alpha = on ? 255 : 0

/// Hot lava itself, with its molten layer, flowing gently
/atom/movable/screen/plane_master/lava
	name = "lava plane master"
	plane = LAVA_PLANE
	appearance_flags = PLANE_MASTER
	lava_effect = TRUE
	lava_flow_size = LAVA_FLOW_SIZE

/// White-hot lava where the heat map is hottest, flowing with the molten layer under it
/atom/movable/screen/plane_master/lava_hot
	name = "white-hot lava plane master"
	plane = LAVA_HOT_PLANE
	appearance_flags = PLANE_MASTER
	lava_effect = TRUE
	lava_flow_size = LAVA_FLOW_SIZE
	lava_mask_target = LAVA_HOT_MASK_RENDER_TARGET

/// Cooler, darker lava where the heat map is cooler, flowing with the molten layer
/atom/movable/screen/plane_master/lava_red
	name = "cooling lava plane master"
	plane = LAVA_RED_PLANE
	appearance_flags = PLANE_MASTER
	lava_effect = TRUE
	lava_flow_size = LAVA_FLOW_SIZE
	lava_mask_target = LAVA_RED_MASK_RENDER_TARGET

/// Bright veins sliding over the lava, fading out where it's cooler
/atom/movable/screen/plane_master/lava_caustic_a
	name = "lava caustic plane master"
	plane = LAVA_CAUSTIC_A_PLANE
	appearance_flags = PLANE_MASTER
	blend_mode = BLEND_ADD
	lava_effect = TRUE
	lava_flow_size = LAVA_CAUSTIC_FLOW_SIZE
	lava_flow_period = LAVA_CAUSTIC_FLOW_PERIOD
	lava_mask_target = LAVA_RED_MASK_RENDER_TARGET
	lava_mask_inverse = TRUE
	// The red mask is empty off the lava. This keeps the veins from showing there.
	lava_second_mask_target = LAVA_AREA_RENDER_TARGET

/// The second layer of bright veins, bigger and slower, moving the other way
/atom/movable/screen/plane_master/lava_caustic_b
	name = "lava caustic plane master"
	plane = LAVA_CAUSTIC_B_PLANE
	appearance_flags = PLANE_MASTER
	blend_mode = BLEND_ADD
	lava_effect = TRUE
	lava_flow_size = LAVA_CAUSTIC_B_FLOW_SIZE
	lava_flow_period = LAVA_CAUSTIC_B_FLOW_PERIOD
	lava_flow_swapped = TRUE
	lava_mask_target = LAVA_RED_MASK_RENDER_TARGET
	lava_mask_inverse = TRUE
	// The red mask is empty off the lava. This keeps the veins from showing there.
	lava_second_mask_target = LAVA_AREA_RENDER_TARGET

/// Bits of crust that come up where the lava is coolest and sink again
/atom/movable/screen/plane_master/lava_crust
	name = "lava crust plane master"
	plane = LAVA_CRUST_PLANE
	appearance_flags = PLANE_MASTER
	lava_effect = TRUE
	lava_mask_target = LAVA_CRUST_MASK_RENDER_TARGET

/// Hidden plane with hot lava's first heat layer, moving with the two flow maps
/atom/movable/screen/plane_master/lava_heat
	name = "lava heat plane master"
	plane = LAVA_HEAT_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_HEAT_RENDER_TARGET
	lava_effect = TRUE
	lava_flow_size = LAVA_HEAT_FLOW_SIZE
	lava_flow_period = LAVA_HEAT_FLOW_PERIOD

/// Hidden plane with hot lava's second heat layer, slower and moving the other way
/atom/movable/screen/plane_master/lava_heat_b
	name = "lava heat plane master"
	plane = LAVA_HEAT_B_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_HEAT_B_RENDER_TARGET
	lava_effect = TRUE
	lava_flow_size = LAVA_HEAT_B_FLOW_SIZE
	lava_flow_period = LAVA_HEAT_B_FLOW_PERIOD
	lava_flow_swapped = TRUE

/// Hidden plane made only of filters. Holds the white-hot layer's mask, which fades in from heat 0.657 to 0.782.
/atom/movable/screen/plane_master/lava_hot_mask
	name = "white-hot lava mask plane master"
	plane = LAVA_HOT_MASK_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_HOT_MASK_RENDER_TARGET
	lava_effect = TRUE
	lava_threshold = list(0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -5.252, 0, 0, 0, 0)

/// Hidden plane made only of filters. Holds the cooler lava's mask, which fades in from heat 0.564 down to 0.439.
/atom/movable/screen/plane_master/lava_red_mask
	name = "cooling lava mask plane master"
	plane = LAVA_RED_MASK_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_RED_MASK_RENDER_TARGET
	lava_effect = TRUE
	lava_threshold = list(0, 0, 0, -8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4.51, 0, 0, 0, 0)

/// Hidden plane made only of filters. Holds the crust's mask, which fades in from heat 0.423 down to 0.351.
/atom/movable/screen/plane_master/lava_crust_mask
	name = "lava crust mask plane master"
	plane = LAVA_CRUST_MASK_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_CRUST_MASK_RENDER_TARGET
	lava_effect = TRUE
	lava_threshold = list(0, 0, 0, -14, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5.918, 0, 0, 0, 0)

/// Hidden plane made only of filters. Holds how near the crust is to its edge with the lava, 1 at the edge down to 0.
/atom/movable/screen/plane_master/lava_near_mask
	name = "lava edge mask plane master"
	plane = LAVA_NEAR_MASK_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_NEAR_MASK_RENDER_TARGET
	lava_effect = TRUE
	lava_threshold = list(0, 0, 0, 8.333, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -2.325, 0, 0, 0, 0)

/// Hidden plane made only of filters. Holds how much hot lava lights itself, in grey for the emissive plane.
/// None for crust, a third for cooler lava, two thirds for molten lava and full for white-hot.
/atom/movable/screen/plane_master/lava_self_glow
	name = "lava self glow plane master"
	plane = LAVA_SELF_GLOW_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_SELF_GLOW_RENDER_TARGET
	lava_effect = TRUE
	lava_threshold = list(3.125, 3.125, 3.125, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, -1.25, -1.25, -1.25, 0)

/atom/movable/screen/plane_master/lava_self_glow/Initialize(mapload)
	. = ..()
	// A mob or object on the lava isn't lit by it
	add_filter("not_over_things", 4, alpha_mask_filter(render_source = GAME_PLANE_RENDER_TARGET, flags = MASK_INVERSE))

/// Hidden plane with the lava part of every hot lava tile. Keeps the glow's halo off the lava itself.
/atom/movable/screen/plane_master/lava_area
	name = "lava area plane master"
	plane = LAVA_AREA_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_AREA_RENDER_TARGET
	lava_effect = TRUE

/// A subtle orange glow added on the crust near the lava, strongest at the crust's edge
/atom/movable/screen/plane_master/lava_rock_glow
	name = "lava rock glow plane master"
	plane = LAVA_ROCK_GLOW_PLANE
	appearance_flags = PLANE_MASTER
	blend_mode = BLEND_ADD
	lava_effect = TRUE
	lava_mask_target = LAVA_CRUST_MASK_RENDER_TARGET
	lava_second_mask_target = LAVA_NEAR_MASK_RENDER_TARGET

/// Cracks, film and specks that lava leaves on the crust near it
/atom/movable/screen/plane_master/lava_trail
	name = "lava trail plane master"
	plane = LAVA_TRAIL_PLANE
	appearance_flags = PLANE_MASTER
	lava_effect = TRUE
	lava_mask_target = LAVA_CRUST_MASK_RENDER_TARGET
	lava_second_mask_target = LAVA_TRAIL_ORDER_RENDER_TARGET

/atom/movable/screen/plane_master/lava_trail/Initialize(mapload)
	. = ..()
	add_filter("glow", 6, bloom_filter(threshold = "#000000", size = 1, offset = 1, alpha = 120))

/// Hidden plane with the order the trail pixels cool in, nearest the lava last
/atom/movable/screen/plane_master/lava_trail_order
	name = "lava trail order plane master"
	plane = LAVA_TRAIL_ORDER_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_TRAIL_ORDER_RENDER_TARGET
	lava_effect = TRUE
	lava_mask_target = LAVA_NEAR_MASK_RENDER_TARGET

/atom/movable/screen/plane_master/lava_trail_order/Initialize(mapload)
	. = ..()
	// Only the alpha matters here, it's a mask
	add_filter("cooled", 5, color_matrix_filter(list(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 40, 1, 1, 1, -8)))

/// Lava cooling towards the shore, multiplied over all its layers. It darkens from orange to near black at the rock.
/atom/movable/screen/plane_master/lava_cooling
	name = "lava cooling plane master"
	plane = LAVA_COOLING_PLANE
	appearance_flags = PLANE_MASTER
	blend_mode = BLEND_MULTIPLY
	lava_effect = TRUE

/// Hidden plane with hot lava's first flow map, read by start_lava_flow()
/atom/movable/screen/plane_master/lava_flow_a
	name = "lava flow plane master"
	plane = LAVA_FLOW_A_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_FLOW_A_RENDER_TARGET
	lava_effect = TRUE

/// Hidden plane with hot lava's second flow map, a quarter wave on from the first
/atom/movable/screen/plane_master/lava_flow_b
	name = "lava flow plane master"
	plane = LAVA_FLOW_B_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_FLOW_B_RENDER_TARGET
	lava_effect = TRUE

/// Hidden plane with glowing sparks off the lava, drawn above the lighting so they're never dimmed
/atom/movable/screen/plane_master/lava_embers
	name = "lava embers plane master"
	plane = LAVA_EMBER_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = LAVA_EMBER_RENDER_TARGET
	lava_effect = TRUE
	alpha = 0

/atom/movable/screen/plane_master/lava_embers/Initialize(mapload)
	. = ..()
	add_filter("glow", 1, bloom_filter(threshold = "#000000", size = 2, offset = 1, alpha = 200))
	// Drawn behind mobs and objects
	add_filter("not_over_things", 2, alpha_mask_filter(render_source = GAME_PLANE_RENDER_TARGET, flags = MASK_INVERSE))

/atom/movable/screen/plane_master/lava_embers/set_lava_effects(on)
	. = ..()
	alpha = on ? 255 : 0

/// Adds lava's bloom over the lighting. It's a full screen pass and only on screen near lava.
/atom/movable/screen/plane_master/above_lighting
	name = "above lighting plane master"
	plane = ABOVE_LIGHTING_PLANE
	// Without NO_CLIENT_COLOR things on this plane still take the client's colour like before
	appearance_flags = PLANE_MASTER
	lava_effect = TRUE

/atom/movable/screen/plane_master/above_lighting/Initialize(mapload)
	. = ..()
	add_filter("lava_bloom", 1, layering_filter(render_source = LAVA_GLOW_RENDER_TARGET, blend_mode = BLEND_ADD))
	add_filter("lava_embers", 2, layering_filter(render_source = LAVA_EMBER_RENDER_TARGET))

// Keep the filters off while lava's bloom is off, even when backdrop() adds one
/atom/movable/screen/plane_master/update_filters()
	if(lava_effect && lava_effects_off)
		filters = null
		return
	. = ..()
	if(lava_flow_size && !distortion_off)
		start_lava_flow()

/// Starts this plane flowing
/atom/movable/screen/plane_master/proc/start_lava_flow()
	var/first = lava_flow_swapped ? LAVA_FLOW_B_RENDER_TARGET : LAVA_FLOW_A_RENDER_TARGET
	var/second = lava_flow_swapped ? LAVA_FLOW_A_RENDER_TARGET : LAVA_FLOW_B_RENDER_TARGET
	if(!filter_data?["lava_flow_a"])
		// First time on, add both before building the filters. That calls this again.
		LAZYINITLIST(filter_data)
		filter_data["lava_flow_a"] = list("type" = "displace", "render_source" = first, "size" = lava_flow_size, "priority" = 0)
		filter_data["lava_flow_b"] = list("type" = "displace", "render_source" = second, "size" = 0, "priority" = 0)
		update_filters()
		return
	// We find them by render source. get_filter() could hand back another of the plane's filters.
	var/flow_a
	var/flow_b
	for(var/dm_filter/flow as anything in filters)
		if(flow.render_source == first)
			flow_a = flow
		else if(flow.render_source == second)
			flow_b = flow
	if(!flow_a || !flow_b)
		return
	var/quarter = lava_flow_period / 4
	animate(flow_a, size = 0, time = quarter, loop = -1, easing = SINE_EASING | EASE_IN)
	animate(size = -lava_flow_size, time = quarter, easing = SINE_EASING | EASE_OUT)
	animate(size = 0, time = quarter, easing = SINE_EASING | EASE_IN)
	animate(size = lava_flow_size, time = quarter, easing = SINE_EASING | EASE_OUT)
	animate(flow_b, size = lava_flow_size, time = quarter, loop = -1, easing = SINE_EASING | EASE_OUT)
	animate(size = 0, time = quarter, easing = SINE_EASING | EASE_IN)
	animate(size = -lava_flow_size, time = quarter, easing = SINE_EASING | EASE_OUT)
	animate(size = 0, time = quarter, easing = SINE_EASING | EASE_IN)

/// Turns lava's bloom on or off for this plane master
/atom/movable/screen/plane_master/proc/set_lava_effects(on)
	lava_effects_off = !on
	update_filters()
