// The lobby menu. Its buttons call Topic() with the same hrefs the old HTML panel used.

/mob/new_player
	/// The character's front sprite as base64, shown on the lobby pass
	var/lobby_portrait
	/// The job the character has set to high
	var/datum/job/lobby_job
	/// The high job settings lobby_job was looked up from
	var/lobby_job_key

/mob/new_player/ui_state(mob/user)
	return GLOB.always_state

/mob/new_player/ui_status(mob/user, datum/ui_state/state)
	if(user != src)
		return UI_CLOSE
	return ..()

/mob/new_player/ui_interact(mob/user, datum/tgui/ui = null)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "LobbyMenu", GLOB.configuration.general.server_name)
		ui.open()

/mob/new_player/ui_assets(mob/user)
	return list(get_asset_datum(/datum/asset/simple/lobby))

/// Remakes the lobby portrait from the character's preview sprite.
/mob/new_player/proc/update_lobby_portrait()
	var/datum/character_save/character = client?.prefs?.active_character
	if(!character)
		return
	if(!character.preview_icon_front && SSatoms.initialized)
		character.update_preview_icon()
	lobby_portrait = character.preview_icon_front ? icon2base64(character.preview_icon_front) : null

/// Sends the new portrait to the lobby menu after the character changes.
/mob/new_player/proc/refresh_lobby_character()
	update_lobby_portrait()
	var/datum/tgui/ui = SStgui.get_open_ui(src, src)
	if(!ui)
		return
	var/list/data = ui_data(src)
	data["portrait"] = get_lobby_portrait()
	ui.send_update(data)

/// Returns the portrait to show, or null for a random character slot.
/mob/new_player/proc/get_lobby_portrait()
	if(client.prefs.toggles2 & PREFTOGGLE_2_RANDOMSLOT)
		return null
	return lobby_portrait

/// Returns the job the character has set to high, or null. Only looks it up again when the high jobs change.
/mob/new_player/proc/get_lobby_job(datum/character_save/character)
	var/job_key = "\ref[character] [character.job_support_high] [character.job_medsci_high] [character.job_engsec_high]"
	if(job_key != lobby_job_key && length(SSjobs.occupations))
		lobby_job_key = job_key
		lobby_job = null
		for(var/datum/job/job as anything in SSjobs.occupations)
			if(character.GetJobDepartment(job, 1) & job.flag)
				lobby_job = job
				break
	return lobby_job ? character.GetPlayerAltTitle(lobby_job) : null

/mob/new_player/ui_static_data(mob/user)
	var/list/data = list()
	data["portrait"] = get_lobby_portrait()
	data["has_tos"] = !!GLOB.join_tos
	#ifdef SERVERREGIONS
	data["has_region"] = !!length(GLOB.configuration.system.region_map)
	#endif
	return data

/mob/new_player/ui_data(mob/user)
	var/list/data = list()
	var/datum/character_save/character = client.prefs.active_character
	if(client.prefs.toggles2 & PREFTOGGLE_2_RANDOMSLOT)
		data["name"] = "Random Character Slot"
	else
		data["name"] = character.real_name
		data["job"] = get_lobby_job(character)
	data["round_id"] = GLOB.round_id
	data["station"] = station_name()
	data["ready"] = ready
	data["has_antags"] = !!length(client.prefs.be_special)
	data["skip_antag"] = client.persistent.skip_antag
	switch(SSticker.current_state)
		if(GAME_STATE_STARTUP)
			data["round_state"] = "startup"
		if(GAME_STATE_PREGAME)
			data["round_state"] = "pregame"
		if(GAME_STATE_SETTING_UP)
			data["round_state"] = "setting_up"
		if(GAME_STATE_PLAYING)
			data["round_state"] = "playing"
		else
			data["round_state"] = "finished"

	if(SSticker.current_state <= GAME_STATE_PREGAME)
		if(SSticker.current_state == GAME_STATE_PREGAME && SSticker.ticker_going)
			data["time_left"] = round(max(0, SSticker.round_start_time - world.time) / 10)
		data["delayed"] = SSticker.current_state == GAME_STATE_PREGAME && !SSticker.ticker_going
		data["players"] = length(GLOB.new_player_mobs)
		// Only admins see how many are ready, same as the status tab
		if(client.holder)
			var/players_ready = 0
			for(var/mob/new_player/player in GLOB.new_player_mobs)
				if(player.ready)
					players_ready++
			data["players_ready"] = players_ready
		return data

	data["round_time"] = round(ROUND_TIME / 10)
	data["crew"] = length(GLOB.data_core.general)
	data["alert"] = SSsecurity_level.get_current_level_as_text()
	if(SSshuttle.emergency?.mode >= SHUTTLE_ESCAPE)
		data["evac"] = "Evacuated"
	else if(SSshuttle.emergency?.mode >= SHUTTLE_CALL)
		data["evac"] = "Evacuating"
	return data

/mob/new_player/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(..())
		return
	switch(action)
		if("setup")
			Topic(null, list("show_preferences" = "1"))
		if("ready")
			if(!ready)
				Topic(null, list("ready" = "1"))
		if("unready")
			if(ready)
				Topic(null, list("ready" = "2"))
		if("skip_antag")
			Topic(null, list("skip_antag" = "1"))
		if("observe")
			Topic(null, list("observe" = "1"))
		if("join")
			Topic(null, list("late_join" = "1"))
		if("manifest")
			Topic(null, list("manifest" = "1"))
		if("tos")
			Topic(null, list("tos" = "1"))
		#ifdef SERVERREGIONS
		if("region")
			Topic(null, list("setregion" = "1"))
		#endif
		else
			return
	return !QDELETED(src)
