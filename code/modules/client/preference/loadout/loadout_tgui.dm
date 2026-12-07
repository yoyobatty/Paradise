GLOBAL_LIST_EMPTY(gear_tgui_info)
/// Have the colored gear pictures been added to gear_tgui_info yet?
GLOBAL_VAR_INIT(gear_tgui_images_made, FALSE)

/// Adds a picture to every gear entry whose item gets its color in game. Runs once, when the loadout is first opened.
/proc/make_gear_tgui_images()
	GLOB.gear_tgui_images_made = TRUE
	for(var/category in GLOB.gear_tgui_info)
		var/list/category_gear = GLOB.gear_tgui_info[category]
		for(var/gear_type in category_gear)
			var/datum/gear/gear = GLOB.gear_datums[text2path(gear_type)]
			var/icon/picture = get_colored_gear_icon(gear?.path)
			if(picture)
				category_gear[gear_type]["image"] = icon2base64(picture)

/// Returns the item's sprite with its color painted on, or null if the plain sprite already looks right.
/proc/get_colored_gear_icon(obj/item/item_type)
	if(!ispath(item_type, /obj/item))
		return null
	// Colored jumpsuits swap to a recolored copy of the white sprite when they spawn.
	if(ispath(item_type, /obj/item/clothing/under/color))
		var/obj/item/clothing/under/color/jumpsuit = item_type
		var/palette_key = jumpsuit::icon_palette_key
		if(palette_key)
			var/dye_key = ispath(jumpsuit, /obj/item/clothing/under/color/jumpskirt) ? DYE_REGISTRY_JUMPSKIRT : DYE_REGISTRY_UNDER
			var/datum/asset/icon_cache/clothing/icon_cache = get_asset_datum(/datum/asset/icon_cache/clothing)
			var/icon/sheet = icon_cache.sprite_sheets[dye_key]?[palette_key]?["Obj"]
			if(sheet)
				return icon(sheet, jumpsuit::icon_state, SOUTH, 1)
	var/paint = item_type::color
	if(!istext(paint) || paint == COLOR_WHITE)
		return null
	var/icon/picture = icon(item_type::icon, item_type::icon_state, SOUTH, 1)
	picture.Blend(paint, ICON_MULTIPLY)
	return picture

/datum/ui_module/loadout
	name = "Loadout"

/datum/ui_module/loadout/ui_state(mob/user)
	return GLOB.always_state

/datum/ui_module/loadout/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "Loadout", name)
		ui.set_autoupdate(FALSE)
		ui.open()

/datum/ui_module/loadout/ui_data(mob/user)
	var/list/data = list()
	data["gear_slots"] = user?.client?.prefs.build_loadout()
	data["selected_gears"] = user?.client?.prefs?.active_character?.loadout_gear
	return data

/datum/ui_module/loadout/ui_static_data(mob/user)
	if(!GLOB.gear_tgui_images_made)
		make_gear_tgui_images()
	var/list/data = list()
	data["gears"] = GLOB.gear_tgui_info
	data["max_gear_slots"] = user?.client?.prefs?.max_gear_slots
	data["user_tier"] = user?.client?.donator_level
	return data

/datum/ui_module/loadout/ui_act(action, list/params)
	if(..())
		return
	. = TRUE

	var/mob/user = usr
	var/datum/character_save/active_character = user.client.prefs.active_character
	switch(action)
		if("toggle_gear")
			var/datum/gear/gear = GLOB.gear_datums[text2path(params["gear"])]
			if(gear && ("[gear]" in active_character.loadout_gear))
				active_character.loadout_gear -= "[gear]"
				return TRUE

			if(gear.donator_tier && user.client.donator_level < gear.donator_tier)
				to_chat(user, SPAN_WARNING("That gear is only available at a higher donation tier than you are on."))
				return FALSE

			user.client.prefs.build_loadout(gear)
			return TRUE

		if("set_tweak")
			if(!(params["gear"] in active_character.loadout_gear))
				return FALSE

			var/datum/gear/gear = GLOB.gear_datums[text2path(params["gear"])]
			var/datum/gear_tweak/tweak = locate(text2path(params["tweak"])) in gear.gear_tweaks
			active_character.set_tweak_metadata(gear, tweak, tweak.get_metadata(user, active_character.get_tweak_metadata(gear, tweak)))
			return TRUE

		if("clear_loadout")
			active_character.loadout_gear.Cut()
			return TRUE
