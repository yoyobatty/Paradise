// The lobby menu. Its buttons call Topic() with the same hrefs the old HTML panel used.

/// The browser on top of the map that shows the lobby menu
#define LOBBY_BROWSER "lobby_menu"

/// Title screen pictures sent to lobby menus, by the icon they were made from
GLOBAL_LIST_EMPTY(lobby_title_assets)

/mob/new_player/ui_state(mob/user)
	return GLOB.always_state

/mob/new_player/ui_status(mob/user, datum/ui_state/state)
	if(user != src)
		return UI_CLOSE
	return ..()

/mob/new_player/ui_interact(mob/user, datum/tgui/ui = null)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		var/datum/tgui/lobby/lobby_ui = new(user, src, "LobbyMenu", GLOB.configuration.general.server_name)
		lobby_ui.open()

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
	data["title_screen"] = get_lobby_title()
	data["startup_text"] = GLOB.title_splash?.maptext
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

/// Returns the address of the title screen picture for the lobby menu, after sending it to the player.
/mob/new_player/proc/get_lobby_title()
	var/title_icon = GLOB.title_splash?.icon
	if(!title_icon || !client)
		return
	var/asset_name = GLOB.lobby_title_assets[title_icon]
	if(!asset_name)
		asset_name = "lobby_title_[length(GLOB.lobby_title_assets) + 1].png"
		SSassets.transport.register_asset(asset_name, title_icon)
		GLOB.lobby_title_assets[title_icon] = asset_name
	SSassets.transport.send_assets(client, asset_name)
	return SSassets.transport.get_asset_url(asset_name)

/// Sends the boot progress to everyone in the lobby. The lobby menu covers the title screen it is written on.
/proc/update_lobby_menus()
	for(var/mob/new_player/player as anything in GLOB.new_player_mobs)
		SStgui.update_uis(player)

/// The lobby menu covers the map, with no window around it.
/datum/tgui/lobby

/datum/tgui/lobby/request_window()
	if(!user.client)
		return
	var/datum/tgui_window/lobby_window = user.client.tgui_windows[LOBBY_BROWSER]
	if(lobby_window)
		// Another lobby menu is still opening in it
		if(lobby_window.locked)
			return
		return lobby_window
	// Covers the map at any size, and stays hidden until the page loads
	winset(user, LOBBY_BROWSER, list(
		"parent" = "paramapwindow",
		"type" = "browser",
		"pos" = "0,0",
		"size" = "640x480",
		"anchor1" = "0,0",
		"anchor2" = "100,100",
		"is-visible" = "false",
	))
	return new /datum/tgui_window(user.client, LOBBY_BROWSER)

/datum/tgui/lobby/close(can_be_suspended = TRUE)
	// Hides the lobby browser. The mob may already have lost its client here.
	if(window?.client)
		winset(window.client, LOBBY_BROWSER, "is-visible=false")
	return ..()

#undef LOBBY_BROWSER
