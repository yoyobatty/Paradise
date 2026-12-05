//Defines for atom layers and planes
//KEEP THESE IN A NICE ACSCENDING ORDER, PLEASE

#define CLICKCATCHER_PLANE -99

#define GRAVITY_PULSE_PLANE -96 //Needs to be behind space, otherwise it blocks space, lol
#define GRAVITY_PULSE_RENDER_TARGET "*GRAVPULSE_RENDER_TARGET"

#define PLANE_SPACE -95
#define PLANE_SPACE_PARALLAX -90

/// Hidden plane with how much hot lava lights itself, added to the emissive plane
#define LAVA_SELF_GLOW_PLANE -28
#define LAVA_SELF_GLOW_RENDER_TARGET "*LAVA_SELF_GLOW_RENDER_TARGET"
/// Hidden plane with the lava part of every hot lava tile. Keeps the glow's halo off the lava itself.
#define LAVA_AREA_PLANE -27
#define LAVA_AREA_RENDER_TARGET "*LAVA_AREA_RENDER_TARGET"
/// Hidden planes with the two maps that make hot lava flow, see the plane master proc start_lava_flow()
#define LAVA_FLOW_B_PLANE -26
#define LAVA_FLOW_B_RENDER_TARGET "*LAVA_FLOW_B_RENDER_TARGET"
#define LAVA_FLOW_A_PLANE -25
#define LAVA_FLOW_A_RENDER_TARGET "*LAVA_FLOW_A_RENDER_TARGET"
/// Furthest hot lava's molten layers move as they flow, in pixels, and how long one wave takes to pass
#define LAVA_FLOW_SIZE 5
#define LAVA_FLOW_PERIOD (7 SECONDS)
/// The same for its two heat layers. They slide over each other, which makes hot and cool patches come and go.
#define LAVA_HEAT_FLOW_SIZE 16
#define LAVA_HEAT_FLOW_PERIOD (9 SECONDS)
#define LAVA_HEAT_B_FLOW_SIZE 28
#define LAVA_HEAT_B_FLOW_PERIOD (21 SECONDS)
/// The same for its two layers of bright veins, which slide through each other
#define LAVA_CAUSTIC_FLOW_SIZE 4
#define LAVA_CAUSTIC_FLOW_PERIOD (9 SECONDS)
#define LAVA_CAUSTIC_B_FLOW_SIZE 6
#define LAVA_CAUSTIC_B_FLOW_PERIOD (13 SECONDS)
/// Hidden plane with sparks rising off lava, drawn over the lighting
#define LAVA_EMBER_PLANE -24
#define LAVA_EMBER_RENDER_TARGET "*LAVA_EMBER_RENDER_TARGET"
/// Hidden plane with lava's molten pixels, blurred into a glow and drawn over the lighting
#define LAVA_GLOW_PLANE -23
#define LAVA_GLOW_RENDER_TARGET "*LAVA_GLOW_RENDER_TARGET"
/// Alpha range of lava's wide glow as it pulses (0-255)
#define LAVA_GLOW_WIDE_LOW 120
#define LAVA_GLOW_WIDE_HIGH 190

/// Hidden plane with the mask the trails near the lava show through
#define LAVA_TRAIL_ORDER_PLANE -22
#define LAVA_TRAIL_ORDER_RENDER_TARGET "*LAVA_TRAIL_ORDER_RENDER_TARGET"
/// Hidden planes with hot lava's two heat layers and the masks made from them
#define LAVA_HEAT_B_PLANE -21
#define LAVA_HEAT_B_RENDER_TARGET "*LAVA_HEAT_B_RENDER_TARGET"
#define LAVA_HEAT_PLANE -20
#define LAVA_HEAT_RENDER_TARGET "*LAVA_HEAT_RENDER_TARGET"
#define LAVA_HOT_MASK_PLANE -19
#define LAVA_HOT_MASK_RENDER_TARGET "*LAVA_HOT_MASK_RENDER_TARGET"
#define LAVA_RED_MASK_PLANE -18
#define LAVA_RED_MASK_RENDER_TARGET "*LAVA_RED_MASK_RENDER_TARGET"
#define LAVA_CRUST_MASK_PLANE -17
#define LAVA_CRUST_MASK_RENDER_TARGET "*LAVA_CRUST_MASK_RENDER_TARGET"
#define LAVA_NEAR_MASK_PLANE -16
#define LAVA_NEAR_MASK_RENDER_TARGET "*LAVA_NEAR_MASK_RENDER_TARGET"
/// Hot lava's layers, from the molten lava up to the cooling at the shore, all under the floor plane
#define LAVA_PLANE -15
#define LAVA_RED_PLANE -14
#define LAVA_CAUSTIC_A_PLANE -13
#define LAVA_CAUSTIC_B_PLANE -12
#define LAVA_HOT_PLANE -11
#define LAVA_CRUST_PLANE -10
#define LAVA_ROCK_GLOW_PLANE -9
#define LAVA_TRAIL_PLANE -8
#define LAVA_COOLING_PLANE -7

#define FLOOR_PLANE -6
#define FLOOR_OVERLAY_PLANE -5

#define FLOOR_LIGHTING_LAMPS_GLARE -4
#define FLOOR_LIGHTING_LAMPS_SELFGLOW -3
#define FLOOR_LIGHTING_LAMPS_PLANE -2
#define FLOOR_LIGHTING_LAMPS_RENDER_TARGET "*FLOOR_LIGHTING_LAMPS_RENDER_TARGET"
#define ABOVE_GAME_PLANE -1.5
#define GAME_PLANE -1
/// Render target of the game world plane. Lava's bloom reads it to skip mobs and objects. No * so it still draws.
#define GAME_PLANE_RENDER_TARGET "GAME_PLANE_RENDER_TARGET"
#define BLACKNESS_PLANE 0 //To keep from conflicts with SEE_BLACKNESS internals

#define AREA_PLANE 1

#define SPACE_LAYER 1.5
#define GRASS_UNDER_LAYER 1.6
/// Which layer turfs appear on by default in the map editor. Should be unique!
#define MAP_EDITOR_TURF_LAYER 1.6999
#define PLATING_LAYER 1.7
#define LATTICE_LAYER 1.701
#define DISPOSAL_PIPE_LAYER 1.71
#define GAS_PIPE_HIDDEN_LAYER 1.72
#define WIRE_LAYER 1.73
#define WIRE_TERMINAL_LAYER 1.75
#define ABOVE_PLATING_LAYER 1.76 // generic for /obj/hide
#define TRAY_SCAN_LAYER_OFFSET 0.5 // place images above TURF_LAYER
//#define TURF_LAYER 2 //For easy recordkeeping; this is a byond define
#define ABOVE_TRANSPARENT_TURF_LAYER 2.01 // put wire terminals here if T.transparent_floor
#define MID_TURF_LAYER 2.02
#define HIGH_TURF_LAYER 2.03
#define TURF_PLATING_DECAL_LAYER 2.031
#define TURF_DECAL_LAYER 2.039 //Makes turf decals appear in DM how they will look inworld.
#define ABOVE_OPEN_TURF_LAYER 2.04
#define CLOSED_TURF_LAYER 2.05
#define BULLET_HOLE_LAYER 2.06
#define ABOVE_NORMAL_TURF_LAYER 2.08
#define ABOVE_ICYOVERLAY_LAYER 2.11
#define GAS_SCRUBBER_OFFSET -0.001
#define GAS_PIPE_VISIBLE_LAYER 2.47
#define GAS_PIPE_SCRUB_OFFSET 0.001
#define GAS_PIPE_SUPPLY_OFFSET 0.002
#define GAS_FILTER_OFFSET 0.003
#define GAS_PUMP_OFFSET 0.004
#define HOLOPAD_LAYER 2.491
#define CONVEYOR_LAYER 2.495
#define LOW_OBJ_LAYER 2.5
#define LOW_SIGIL_LAYER 2.52
#define SIGIL_LAYER 2.54
#define HIGH_SIGIL_LAYER 2.56

#define BELOW_OPEN_DOOR_LAYER 2.6
#define BLASTDOOR_LAYER 2.65
#define OPEN_DOOR_LAYER 2.7
#define PROJECTILE_HIT_THRESHHOLD_LAYER 2.75 //projectiles won't hit objects at or below this layer if possible
#define TABLE_LAYER 2.8
#define BELOW_OBJ_LAYER 2.9
#define LOW_ITEM_LAYER 2.95
//#define OBJ_LAYER 3 //For easy recordkeeping; this is a byond define
#define CLOSED_BLASTDOOR_LAYER 3.05
#define CLOSED_DOOR_LAYER 3.1
#define CLOSED_FIREDOOR_LAYER 3.11
#define SHUTTER_LAYER 3.12 // HERE BE DRAGONS
#define ABOVE_OBJ_LAYER 3.2
#define ABOVE_WINDOW_LAYER 3.3
#define DOOR_HELPER_LAYER 3.31 // Keep this above doors and windoors
#define SIGN_LAYER 3.4
#define NOT_HIGH_OBJ_LAYER 3.5
#define HIGH_OBJ_LAYER 3.6

#define BELOW_MOB_LAYER 3.7
#define LYING_MOB_LAYER 3.8
#define ABOVE_LYING_MOB_LAYER 3.9
//#define MOB_LAYER 4 //For easy recordkeeping; this is a byond define
#define ABOVE_MOB_LAYER 4.1
#define HITSCAN_LAYER 4.2
#define WALL_OBJ_LAYER 4.25
#define EDGED_TURF_LAYER 4.3
#define ON_EDGED_TURF_LAYER 4.35
#define LARGE_MOB_LAYER 4.4
#define ABOVE_ALL_MOB_LAYER 4.5

#define SPACEVINE_LAYER 4.8
#define SPACEVINE_MOB_LAYER 4.9
//#define FLY_LAYER 5 //For easy recordkeeping; this is a byond define
#define GASFIRE_LAYER 5.05
#define RIPPLE_LAYER 5.1

#define GHOST_LAYER 6
#define LOW_LANDMARK_LAYER 9
#define MID_LANDMARK_LAYER 9.1
#define HIGH_LANDMARK_LAYER 9.2
#define AREA_LAYER 10
#define MASSIVE_OBJ_LAYER 11
#define SMOKE_PLANE 12
#define POINT_LAYER 13

#define CHAT_LAYER 12.0001 // Do not insert layers between these two values
#define CHAT_LAYER_MAX 12.9999

/// This plane masks out lighting to create an "emissive" effect, ie for glowing lights in otherwise dark areas.
#define EMISSIVE_PLANE 13
/// The render target used by the emissive.
#define EMISSIVE_RENDER_TARGET "*EMISSIVE_PLANE"

#define POINT_PLANE 14
#define COGBAR_PLANE 15

#define LIGHTING_PLANE 16
#define LIGHTING_LAYER 16

#define LIGHTING_LAMPS_GLARE 17 // Light glare (optional setting)
#define LIGHTING_EXPOSURE_PLANE 18 // Light sources "cones"
#define LIGHTING_LAMPS_SELFGLOW 19 // Light sources glow (lamps, doors overlay, etc.)
#define LIGHTING_LAMPS_PLANE 20 // Light sources themselves (lamps, screens, etc.)

#define LIGHTING_LAMPS_RENDER_TARGET "*LIGHTING_LAMPS_RENDER_TARGET"

#define RAD_TEXT_LAYER 20.1

#define ABOVE_LIGHTING_PLANE 21
#define ABOVE_LIGHTING_LAYER 21

#define FLOOR_OPENSPACE_PLANE 22
#define OPENSPACE_LAYER 22

#define INFO_TAG_PLANE 23

#define BYOND_LIGHTING_PLANE 24
#define BYOND_LIGHTING_LAYER 24

#define CAMERA_STATIC_PLANE 24
#define CAMERA_STATIC_LAYER 24

//HUD layer defines

#define FULLSCREEN_PLANE 25
#define FLASH_LAYER 25
#define FULLSCREEN_LAYER 25.1
#define UI_DAMAGE_LAYER 25.2
#define BLIND_LAYER 25.3
#define CRIT_LAYER 25.4
#define CURSE_LAYER 25.5

#define HUD_PLANE 26
#define HUD_LAYER 26
#define ABOVE_HUD_PLANE 27
#define ABOVE_HUD_LAYER 27

#define SPLASHSCREEN_LAYER 28
#define SPLASHSCREEN_PLANE 28

#define HUD_PLANE_BUILDMODE 30

// This should always be on top. No exceptions.
#define HUD_PLANE_DEBUGVIEW 40

///Plane master controller keys
#define PLANE_MASTERS_GAME "plane_masters_game"
