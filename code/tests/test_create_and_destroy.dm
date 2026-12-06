/// Makes one of every movable atom, deletes it, and waits for the garbage collector to check that it's really gone.
/// Anything still around after its qdel() gets hard deleted in a real round, and every hard delete freezes the server.
/datum/game_test/room_test/create_and_destroy
	run_last = TRUE

/datum/game_test/room_test/create_and_destroy/Run()
	var/turf/spawn_turf = available_turfs[round(length(available_turfs) / 2)]
	var/list/turf_types = list()
	for(var/turf/T as anything in available_turfs)
		turf_types[T] = T.type
	var/list/skipped_types = get_skipped_types()
	var/old_delay_end = SSticker.delay_end
	// Some of these can end the round, and the tests still have to finish
	SSticker.delay_end = TRUE

	for(var/path in typesof(/atom/movable))
		if(skipped_types[path])
			continue
		var/atom/movable/check_desc = path
		if(initial(check_desc.desc) == ABSTRACT_TYPE_DESC)
			continue
		var/runtimes_before = GLOB.total_runtimes
		var/started_at = world.time
		spawn_and_delete(path, spawn_turf)
		clear_room(turf_types)
		// If it slept, other code ran in the meantime and the runtimes might not be its own
		if(world.time == started_at && GLOB.total_runtimes != runtimes_before)
			TEST_FAIL("[path] caused [GLOB.total_runtimes - runtimes_before] runtimes when made and deleted")
		CHECK_TICK

	// No players are connected here. Only our own code can hold a reference, and ten seconds is plenty.
	SSgarbage.collection_timeout[GC_QUEUE_CHECK] = 10 SECONDS
	// Failures are counted before the hard delete queue. Hold off the slow hard deletes until we're done.
	SSgarbage.collection_timeout[GC_QUEUE_HARDDELETE] = 1 HOURS
	var/finished = wait_for_garbage()
	SSgarbage.collection_timeout[GC_QUEUE_CHECK] = GC_CHECK_QUEUE
	SSgarbage.collection_timeout[GC_QUEUE_HARDDELETE] = GC_DEL_QUEUE
	SSticker.delay_end = old_delay_end
	if(!finished)
		return

	var/list/known_failures = get_known_failures()
	for(var/path in SSgarbage.items)
		if(known_failures[path])
			continue
		var/datum/qdel_item/item = SSgarbage.items[path]
		if(item.failures)
			TEST_FAIL("[path] was still around after its qdel() [item.failures] of [item.qdels] times")
		if(item.hard_deletes > item.failures)
			TEST_FAIL("[path] was hard deleted [item.hard_deletes - item.failures] of [item.qdels] times")

/// Makes one of the type on the turf, then deletes it
/datum/game_test/room_test/create_and_destroy/proc/spawn_and_delete(path, turf/spawn_turf)
	var/atom/movable/thing = new path(spawn_turf)
	if(!QDELETED(thing))
		qdel(thing, TRUE)

/// Deletes anything left in the room and puts back any floor that was changed
/datum/game_test/room_test/create_and_destroy/proc/clear_room(list/turf_types)
	for(var/turf/T as anything in turf_types)
		for(var/atom/movable/leftover in T)
			if(istype(leftover, /obj/effect/landmark/game_test))
				continue
			if(QDELETED(leftover))
				// Its Destroy() broke before it left the floor. Move it away before it trips up the next type.
				leftover.moveToNullspace()
			else
				qdel(leftover, TRUE)
		if(T.type != turf_types[T])
			T.ChangeTurf(turf_types[T])

/// Waits until the garbage collector has checked everything we queued, one queue after the other.
/// Returns FALSE if it gave up.
/datum/game_test/room_test/create_and_destroy/proc/wait_for_garbage()
	for(var/level in GC_QUEUE_FILTER to GC_QUEUE_CHECK)
		var/queued_before = world.time
		var/give_up_at = REALTIMEOFDAY + SSgarbage.collection_timeout[level] + 2 MINUTES
		while(queue_has_older(level, queued_before))
			if(REALTIMEOFDAY > give_up_at)
				TEST_FAIL("The garbage collector took too long to check queue [level]")
				return FALSE
			sleep(1 SECONDS)
	return TRUE

/// Returns TRUE if the garbage queue still has something queued at or before the given time
/datum/game_test/room_test/create_and_destroy/proc/queue_has_older(level, time)
	var/list/queue = SSgarbage.queues[level]
	for(var/i in 1 to length(queue))
		var/list/entry = queue[i]
		if(length(entry) < GC_QUEUE_ITEM_INDEX_COUNT)
			continue
		// The queue is sorted by time. The first full entry is the oldest one.
		return entry[GC_QUEUE_ITEM_QUEUE_TIME] <= time
	return FALSE

/// Returns a typecache of the types we don't make
/datum/game_test/room_test/create_and_destroy/proc/get_skipped_types()
	// Need a HUD or a player's client
	var/list/skipped = typecacheof(list(
		/atom/movable/plane_master_controller,
		/atom/movable/screen/alert/take_item,
		/atom/movable/screen/debugtextholder,
		/atom/movable/screen/flockdrone_part,
		/atom/movable/screen/parallax_layer,
		/atom/movable/screen/radial,
		/mob/camera/eye,
		/obj/effect/hallucination,
	))

	// Need to be handed the mob or item that made them
	skipped += typecacheof(list(
		/mob/living/simple_animal/hostile/ancient_robot_leg,
		/mob/living/simple_animal/hostile/asteroid/elite/legionnairehead/xenobiology,
		/obj/effect/abstract/bubblegum_rend_helper,
		/obj/effect/abstract/particle_holder,
		/obj/effect/beam/i_beam,
		/obj/effect/buildmode_line,
		/obj/effect/dummy/chameleon,
		/obj/effect/frosty_breath,
		/obj/effect/guardianshield,
		/obj/effect/temp_visual/beam_target,
		/obj/effect/temp_visual/dragon_swoop/bubblegum/ancient_robot,
		/obj/effect/temp_visual/goliath_flick,
		/obj/effect/temp_visual/obliteration,
		/obj/effect/temp_visual/polarized_airlock,
		/obj/item/clothing/ears/offear,
		/obj/item/organ/internal/bone_tumor,
		/obj/item/robot_module,
		/obj/item/storage/internal,
		/obj/item/unsorted_seeds,
		/obj/structure/closet/coffin/vampire,
		/obj/structure/closet/crate/surplus,
	))

	// Need things only a full station map has, like shuttles, telecomms, the walls around them or mapped links
	skipped += typecacheof(list(
		/mob/living/silicon/ai,
		/obj/docking_port,
		/obj/effect/map_effect/dynamic_airlock,
		/obj/effect/spawner/airlock,
		/obj/effect/spawner/grouped_spawner,
		/obj/effect/spawner/random/lavaland_fauna,
		/obj/effect/spawner/random/pool,
		/obj/item/wormhole_jaunter/ninja_bomb,
		/obj/machinery/computer/syndicate_depot/syndiecomms,
		/obj/machinery/mineral/processing_unit_console,
		/obj/machinery/mineral/stacking_unit_console,
		/obj/machinery/tcomms/core,
		/obj/structure/disaster_counter,
	))
	// Need their beacon codes set on the map
	skipped[/obj/machinery/navbeacon] = TRUE
	skipped[/obj/machinery/navbeacon/invisible] = TRUE

	// Base types that are never made on their own
	skipped[/obj/effect/landmark/mob_spawner] = TRUE
	skipped[/obj/effect/mapping_helpers/turfs] = TRUE
	skipped[/obj/effect/mob_spawn] = TRUE
	skipped[/obj/effect/mob_spawn/corpse] = TRUE
	skipped[/obj/item/envelope] = TRUE
	skipped[/obj/item/gun/magic] = TRUE
	skipped[/obj/item/instrument] = TRUE
	skipped[/obj/structure/musician] = TRUE
	// Only one of these exists, and it refuses to be deleted
	skipped[/mob/dview] = TRUE

	// Sleeps in New() for its whole ten seconds
	skipped[/obj/effect/timestop/wizard] = TRUE

	// Builds its walls without ChangeTurf(). The old turfs' lights get left behind and break SSlighting.
	skipped[/obj/effect/vaultspawner] = TRUE

	// Runtime when made or deleted on master. Take them off the list once they're fixed.
	skipped += typecacheof(list(
		/mob/living/simple_animal/hostile/megafauna/ancient_robot,
		/mob/living/simple_animal/hostile/megafauna/bubblegum/round_2,
		/obj/effect/immovablerod/nuclear_rod,
		/obj/effect/spawner/alien_cache/mob_capsule/megafauna,
		/obj/effect/temp_visual/rock_target,
		/obj/item/clothing/head/helmet/space/chronos,
		/obj/item/organ/internal/eyes/cybernetic/eyesofgod,
		/obj/machinery/computer/area_atmos/area,
		/obj/machinery/disposal,
		/obj/machinery/porta_turret/ruin,
		/obj/structure/disposaloutlet,
	))
	// These pick random reagents. Fruit wine runtimes if it gets picked. It expects data from the plant it was made from.
	skipped += typecacheof(list(
		/obj/item/food/egg/gland,
		/obj/item/food/grown/random,
		/obj/item/seeds/random,
		/obj/machinery/smartfridge/food/test_kitchen_c,
	))
	return skipped

/// Returns a typecache of types that already fail on master. Take a type off the list once its leak is fixed.
/datum/game_test/room_test/create_and_destroy/proc/get_known_failures()
	var/list/known = list(
		// The map loader hard deletes these on purpose
		/datum/dmm_suite/loaded_map,
		// Held by a QDEL_IN() timer for longer than our ten second check
		/obj/effect/decal/cleanable/greenglow,
		/obj/effect/forcefield,
		/obj/effect/forcefield/cosmic_field,
		/obj/effect/forcefield/cult,
		/obj/effect/forcefield/mime,
		/obj/effect/forcefield/wizard,
		/obj/effect/portal,
		/obj/effect/portal/advanced,
		/obj/effect/portal/advanced/contractor,
		/obj/effect/portal/advanced/deepstorage,
		/obj/effect/portal/advanced/exfiltration,
		/obj/effect/portal/advanced/getaway,
		/obj/effect/portal/advanced/kidnap,
		/obj/effect/portal/cult,
		/obj/effect/portal/hand_tele,
		/obj/effect/portal/jaunt_tunnel,
		/obj/effect/portal/wormhole,
		// Still referenced by something after their qdel()
		/datum/component/material_container,
		/datum/cooking/recipe_tracker,
		/datum/cooking_surface/deepfryer_basin,
		/datum/cooking_surface/grill_surface,
		/datum/cooking_surface/ice_cream_mixer,
		/datum/cooking_surface/oven,
		/datum/cooking_surface/stovetop_burner,
		/datum/looping_sound/flock_relay,
		/mob/living/basic/bot/cleanbot,
		/mob/living/basic/bot/cleanbot/autopatrol,
		/mob/living/basic/bot/cleanbot/medbay,
		/mob/living/basic/bot/firebot,
		/mob/living/basic/bot/medbot,
		/mob/living/basic/bot/medbot/autopatrol,
		/mob/living/basic/bot/medbot/derelict,
		/mob/living/basic/bot/medbot/mysterious,
		/mob/living/basic/bot/medbot/stationary,
		/mob/living/basic/bot/medbot/syndicate,
		/mob/living/basic/bot/medbot/syndicate/emagged,
		/mob/living/basic/bot/repairbot,
		/mob/living/basic/bot/secbot,
		/mob/living/basic/bot/secbot/beepsky,
		/mob/living/basic/bot/secbot/beepsky/armsky,
		/mob/living/basic/bot/secbot/beepsky/jr,
		/mob/living/basic/bot/secbot/beepsky/officer,
		/mob/living/basic/bot/secbot/beepsky/ofitser,
		/mob/living/basic/bot/secbot/buzzsky,
		/mob/living/basic/bot/secbot/buzzsky/telecomms,
		/mob/living/basic/bot/secbot/buzzsky/telecomms/doomba,
		/mob/living/basic/bot/secbot/ed209,
		/mob/living/basic/bot/secbot/ed209/syndicate,
		/mob/living/basic/bot/secbot/griefsky,
		/mob/living/basic/bot/secbot/griefsky/toy,
		/mob/living/basic/bot/secbot/honkbot,
		/mob/living/basic/bot/secbot/honkbot/nopatrol,
		/mob/living/basic/bot/secbot/pingsky,
		/mob/living/basic/demon/slaughter/cult,
		/mob/living/basic/heretic_summon/armsy,
		/mob/living/basic/heretic_summon/armsy/prime,
		/mob/living/basic/spiderling/terror_spiderling,
		/mob/living/carbon/human,
		/mob/living/carbon/human/abductor,
		/mob/living/silicon/pai,
		/obj/effect/anomalous_particulate,
		/obj/effect/cooking_container_lip,
		/obj/effect/countdown/flock,
		/obj/effect/decal/cleanable/flour/foam,
		/obj/effect/heretic_influence,
		/obj/effect/particle_effect/smoke,
		/obj/effect/particle_effect/smoke/bad,
		/obj/effect/simon_says,
		/obj/effect/simon_says_pad,
		/obj/effect/spawner/random/loot/outfit,
		/obj/effect/spawner/random/loot/outfit/cham_ties,
		/obj/effect/spawner/random/loot/outfit/clown,
		/obj/effect/spawner/random/loot/outfit/fancy,
		/obj/effect/spawner/random/loot/outfit/ian_fan,
		/obj/effect/spawner/random/loot/outfit/luchador,
		/obj/effect/spawner/random/loot/outfit/mime,
		/obj/effect/spawner/random/loot/outfit/shorts,
		/obj/effect/wind,
		/obj/item/ammo_casing/energy/wormhole,
		/obj/item/ammo_casing/energy/wormhole/orange,
		/obj/item/assembly/signaler,
		/obj/item/circuitboard/nuclear_rod_fabricator,
		/obj/item/clipboard/station_report,
		/obj/item/extinguisher/mini/nozzle/mod,
		/obj/item/food/soylentgreen,
		/obj/item/gun/energy/wormhole_projector,
		/obj/item/mod/module/monitor,
		/obj/item/nullrod/ghanta,
		/obj/item/nullrod/vajra,
		/obj/item/paicard,
		/obj/item/paper,
		/obj/item/pda/silicon/pai,
		/obj/item/radio,
		/obj/item/reagent_containers/cooking/deep_basket,
		/obj/item/reagent_containers/cooking/grill_grate,
		/obj/item/reagent_containers/cooking/icecream_bowl,
		/obj/item/reagent_containers/cooking/oven,
		/obj/item/reagent_containers/cooking/pan,
		/obj/item/reagent_containers/cooking/pot,
		/obj/item/shared_storage,
		/obj/item/shared_storage/red,
		/obj/item/shockpaddles,
		/obj/item/shockpaddles/advanced,
		/obj/item/shockpaddles/syndicate,
		/obj/item/stock_parts/cell/energy_gun,
		/obj/item/stock_parts/manipulator,
		/obj/item/stock_parts/manipulator/femto,
		/obj/item/stock_parts/matter_bin,
		/obj/item/stock_parts/matter_bin/bluespace,
		/obj/item/storage/backpack/duffel/magic_nanny_bag,
		/obj/item/storage/backpack/shared,
		/obj/item/uplink/hidden,
		/obj/machinery/atmospherics/fission_reactor,
		/obj/machinery/atmospherics/fission_reactor/mobile,
		/obj/machinery/atmospherics/fission_reactor/roundstart,
		/obj/machinery/atmospherics/pipe/simple/hidden/blue,
		/obj/machinery/atmospherics/refill_station,
		/obj/machinery/atmospherics/refill_station/nitrogen,
		/obj/machinery/atmospherics/refill_station/oxygen,
		/obj/machinery/atmospherics/refill_station/plasma,
		/obj/machinery/atmospherics/unary/tank/oxygen,
		/obj/machinery/atmospherics/unary/vent_pump/on,
		/obj/machinery/cooking/deepfryer/loaded,
		/obj/machinery/cooking/deepfryer/loaded/upgraded,
		/obj/machinery/cooking/grill/loaded,
		/obj/machinery/cooking/grill/loaded/reactor,
		/obj/machinery/cooking/grill/loaded/upgraded,
		/obj/machinery/cooking/ice_cream_mixer/loaded,
		/obj/machinery/cooking/ice_cream_mixer/loaded/upgraded,
		/obj/machinery/cooking/oven/loaded,
		/obj/machinery/cooking/oven/loaded/upgraded,
		/obj/machinery/cooking/stovetop,
		/obj/machinery/cooking/stovetop/loaded,
		/obj/machinery/cooking/stovetop/loaded/upgraded,
		/obj/machinery/mineral/ore_redemption,
		/obj/machinery/mineral/ore_redemption/golem,
		/obj/machinery/mineral/ore_redemption/labor,
		/obj/machinery/mineral/ore_redemption/upgraded,
		/obj/machinery/nuclear_rod_fabricator,
		/obj/machinery/nuclear_rod_fabricator/debug,
		/obj/machinery/nuclear_rod_fabricator/upgraded,
		/obj/machinery/phone,
		/obj/projectile/beam/wormhole,
		/obj/projectile/beam/wormhole/orange,
		/obj/projectile/moon_parade,
		/obj/structure/closet/crate/secure/loot,
		/obj/structure/flock/relay,
		/obj/structure/lock_tear,
		/obj/structure/marker_beacon/dock_marker/collision,
		/obj/structure/reagent_dispensers/fueltank,
		/obj/structure/spawner/nether/demon_incursion,
	)
	return typecacheof(known, only_root_path = TRUE)
