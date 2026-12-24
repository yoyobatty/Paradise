// Proximity monitor that checks to see if anything interesting enters our bounds
// Doesn't use field_turfs or edge_turfs, they're too expensive to update every step
/datum/proximity_monitor/advanced/ai_target_tracking
	edge_is_a_field = TRUE
	/// Center of the field, null if the host isn't on a turf
	var/turf/field_center
	/// The ai behavior who owns us
	var/datum/ai_behavior/find_potential_targets/owning_behavior
	/// The ai controller we're using
	var/datum/ai_controller/controller
	/// The target key we're trying to fill
	var/target_key
	/// The targeting strategy KEY we're using
	var/targeting_strategy_key
	/// The hiding location key we're using
	var/hiding_location_key

	/// The targeting strategy we're using
	var/datum/targeting_strategy/filter
	/// If we've built our field yet
	/// Prevents wasted work on the first build (since the behavior did it)
	var/first_build = TRUE

// Initially, run the check manually
// If that fails, set up a field and have it manage the behavior fully
/datum/proximity_monitor/advanced/ai_target_tracking/New(atom/_host, range, _ignore_if_not_on_turf = TRUE, datum/ai_behavior/find_potential_targets/owning_behavior, datum/ai_controller/controller, target_key, targeting_strategy_key, hiding_location_key)
	. = ..()
	src.owning_behavior = owning_behavior
	src.controller = controller
	src.target_key = target_key
	src.targeting_strategy_key = targeting_strategy_key
	src.hiding_location_key = hiding_location_key
	src.filter = GET_TARGETING_STRATEGY(controller.blackboard[targeting_strategy_key])
	RegisterSignal(controller, COMSIG_PARENT_QDELETING, PROC_REF(controller_deleted))
	RegisterSignal(controller, COMSIG_AI_CONTROLLER_PICKED_BEHAVIORS, PROC_REF(controller_think))
	RegisterSignal(controller, COMSIG_AI_CONTROLLER_POSSESSED_PAWN, PROC_REF(pawn_changed))
	RegisterSignal(controller, AI_CONTROLLER_BEHAVIOR_QUEUED(owning_behavior.type), PROC_REF(behavior_requeued))
	RegisterSignal(controller, COMSIG_AI_BLACKBOARD_KEY_SET(targeting_strategy_key), PROC_REF(targeting_datum_changed))
	RegisterSignal(controller, COMSIG_AI_BLACKBOARD_KEY_CLEARED(targeting_strategy_key), PROC_REF(targeting_datum_cleared))
	recalculate_field(full_recalc = TRUE)

/datum/proximity_monitor/advanced/ai_target_tracking/Destroy()
	. = ..()
	if(!QDELETED(controller) && owning_behavior)
		controller.modify_cooldown(owning_behavior, owning_behavior.get_cooldown(controller))
	owning_behavior = null
	controller = null
	target_key = null
	targeting_strategy_key = null
	hiding_location_key = null
	filter = null

/datum/proximity_monitor/advanced/ai_target_tracking/get_loc_connections()
	var/static/list/target_loc_connections = list(
		COMSIG_ATOM_ENTERED = PROC_REF(on_entered),
		COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON = PROC_REF(on_entered),
	)
	return target_loc_connections

/datum/proximity_monitor/advanced/ai_target_tracking/cleanup_field()
	field_center = null

/datum/proximity_monitor/advanced/ai_target_tracking/recalculate_field(full_recalc = FALSE)
	var/turf/old_center = full_recalc ? null : field_center
	field_center = (ignore_if_not_on_turf && !isturf(host.loc)) ? null : get_turf(host)
	if(!first_build && field_center && field_center != old_center)
		search_turfs(get_turfs_to_search(old_center))
	first_build = FALSE

/// Returns the turfs that are new or swapped between edge and inside after moving from old_center
/datum/proximity_monitor/advanced/ai_target_tracking/proc/get_turfs_to_search(turf/old_center)
	if(isnull(old_center) || old_center.z != field_center.z)
		return RANGE_TURFS(current_range, field_center)

	var/inner_range = current_range - 1
	if(get_dist(old_center, field_center) == 1)
		return range_turfs_outside(field_center, current_range, old_center, current_range) \
			+ range_turfs_outside(field_center, inner_range, old_center, inner_range) \
			+ range_turfs_outside(old_center, inner_range, field_center, inner_range)

	var/list/inner_turfs = RANGE_TURFS(inner_range, field_center)
	var/list/old_inner_turfs = RANGE_TURFS(inner_range, old_center)
	var/list/edge = RANGE_TURFS(current_range, field_center) - inner_turfs
	var/list/old_edge = RANGE_TURFS(current_range, old_center) - old_inner_turfs
	return (inner_turfs - old_inner_turfs) + (edge - old_edge)

/// Looks for targets on the given turfs
/datum/proximity_monitor/advanced/ai_target_tracking/proc/search_turfs(list/turf/to_search)
	var/list/interesting_types = GLOB.target_interested_atoms
	for(var/turf/searching as anything in to_search)
		for(var/atom/movable/thing as anything in searching)
			if(!interesting_types[thing.type])
				continue
			if(QDELETED(src)) // Deleted if the last turf had a target
				return
			owning_behavior.new_turf_found(searching, controller, filter)
			break

// No parent call, HasProximity() isn't needed here
/datum/proximity_monitor/advanced/ai_target_tracking/on_entered(turf/source, atom/movable/entered, turf/old_loc)
	if(!GLOB.target_interested_atoms[entered.type])
		return

	if(!owning_behavior.atom_allowed(entered, filter, controller.pawn))
		return

	owning_behavior.new_atoms_found(list(entered), controller, target_key, filter, hiding_location_key)

/// React to controller planning
/datum/proximity_monitor/advanced/ai_target_tracking/proc/controller_deleted(datum/source)
	SIGNAL_HANDLER
	qdel(src)

/// React to the pawn goin byebye
/datum/proximity_monitor/advanced/ai_target_tracking/proc/pawn_changed(datum/source)
	SIGNAL_HANDLER
	qdel(src)

/// React to controller planning
/datum/proximity_monitor/advanced/ai_target_tracking/proc/controller_think(datum/ai_controller/source, list/datum/ai_behavior/old_behaviors, list/datum/ai_behavior/new_behaviors)
	SIGNAL_HANDLER
	// If our parent was forgotten, nuke ourselves
	if(!new_behaviors[owning_behavior])
		qdel(src)

/datum/proximity_monitor/advanced/ai_target_tracking/proc/behavior_requeued(datum/source, list/new_arguments)
	SIGNAL_HANDLER
	check_new_args(arglist(new_arguments))

/// Ensure our args and locals are up to date
/datum/proximity_monitor/advanced/ai_target_tracking/proc/check_new_args(target_key, targeting_strategy_key, hiding_location_key)
	var/update_filter = FALSE
	if(src.target_key != target_key)
		src.target_key = target_key
	if(src.targeting_strategy_key != targeting_strategy_key)
		src.targeting_strategy_key = targeting_strategy_key
		update_filter = TRUE
	if(src.hiding_location_key != hiding_location_key)
		src.hiding_location_key = hiding_location_key
	if(update_filter)
		targeting_datum_changed(null)

/datum/proximity_monitor/advanced/ai_target_tracking/proc/targeting_datum_changed(datum/source)
	SIGNAL_HANDLER
	filter = controller.blackboard[targeting_strategy_key]
	// Filter changed, need to do a full reparse
	// Fucking 9 * 9 out here I stg
	if(field_center)
		search_turfs(RANGE_TURFS(current_range, field_center))

/datum/proximity_monitor/advanced/ai_target_tracking/proc/targeting_datum_cleared(datum/source)
	SIGNAL_HANDLER
	// Go fuckin home bros
	qdel(src)
