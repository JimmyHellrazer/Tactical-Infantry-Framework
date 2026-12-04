local TIF = TIF
TIF.ServerConVars = TIF.ServerConVars or {}
local SC = TIF.ServerConVars

local A, N, R = FCVAR_ARCHIVE, FCVAR_NOTIFY, FCVAR_REPLICATED

local LIST = {
	{ "tif_ai_disabled", "0", 0, "1 = freeze all TIF soldier thinking" },
	{ "tif_hl2_npcs", "1", A, "TIF soldiers and HL2 / addon NPCs see and fight (or help) each other (1/0)" },
	{ "tif_crowd", "1", A, "Soldiers and civilians steer round each other and come apart when they overlap (0: off)" },
	{ "tif_indoor_cqb", "1", A + N, "Soldiers fighting indoors slow down: no sprints, aimed walks, CQB posture, room-local cover (1/0)" },
	{ "tif_professional", "1", A + N, "Squad leaders and a few soldiers of composed factions move and fight with a drilled, professional style (1/0)" },
	{ "tif_damage_scale", "1", A, "Multiplier on soldier weapon damage" },
	{ "tif_damage_friendly", "1", A, "Multiplier on damage dealt by soldiers on the players' side" },
	{ "tif_damage_enemy", "1", A, "Multiplier on damage dealt by soldiers not on the players' side" },
	{ "tif_accuracy_scale", "1", A, "Higher = more accurate soldiers (divides aim error)" },
	{ "tif_health_scale", "1", A, "Multiplier on soldier health (new soldiers)" },
	{ "tif_headshot_mult", "2.5", A, "Damage multiplier for hits to a soldier's head" },
	{ "tif_blast_scale", "1.6", A, "Multiplier on blast damage TIF soldiers take" },
	{ "tif_fall_damage", "1", A, "Soldiers land hard, stumble and take damage from falls (1/0)" },
	{ "tif_fall_damage_mult", "1", A, "Multiplier on soldiers' fall damage" },
	{ "tif_perception", "long", A, "Soldier perception profile: long (see and spot far, the default) or standard (original, shorter)" },
	{ "tif_view_scale", "1", A, "Multiplier on how far soldiers can see" },
	{ "tif_detect_scale", "1", A, "Multiplier on how quickly soldiers spot someone (higher = faster)" },
	{ "tif_reaction_scale", "1", A, "Multiplier on how long soldiers take to react to a new enemy (lower = faster)" },
	{ "tif_gunfire_radius", "3500", A, "How far unsuppressed gunfire carries (units)" },
	{ "tif_grenades", "1", A, "Soldiers throw frag grenades from cover (MW19 body)" },
	{ "tif_grenade_count", "2", A, "Frag grenades each soldier carries" },
	{ "tif_grenade_damage", "150", A, "TIF frag grenade damage at the centre" },
	{ "tif_grenade_radius", "320", A, "TIF frag grenade blast radius" },
	{ "tif_rpg_rockets", "2", A, "Rockets an AT gunner carries for a reusable launcher (disposables always 1)" },
	{ "tif_rpg_lone_chance", "0.1", A, "Chance an AT gunner fires at a single exposed soldier (per check)" },
	{ "tif_rocket_damage", "200", A, "TIF launcher rocket damage at the centre" },
	{ "tif_rocket_radius", "250", A, "TIF launcher rocket blast radius" },
	{ "tif_flash_friendly", "0.3", A, "Friendly flashbangs on the thrower's own side: share of range and duration (1 full, 0 no effect)" },
	{ "tif_shield", "1", A, "Enemy soldiers sometimes grab a civilian as a human shield (MW19 / Clean House clips, 1/0)" },
	{ "tif_react22", "1", A, "MW22 reactions: grenade dodges, pain shock, hit while unaware" },
	{ "tif_cqb_flash", "1", A, "Breachers flash rooms first: 0 off, 1 allies of players, 2 all" },
	{ "tif_cqb_flash_chance", "0.55", A, "Share of rooms breachers flash first (0-1)" },
	{ "tif_cqb_door_off", "1", A, "Room clears: kicked doors come off, opened doors stop blocking (1/0)" },
	{ "tif_door_anims", "1", A, "Soldiers open doors in their way with MW19's door animations" },
	{ "tif_door_bump_open", "1", A, "NPCs walking into a closed door open it instead of damaging it (1/0)" },
	{ "tif_morale", "1", A, "Soldiers get shaken and break (1/0)" },
	{ "tif_downed", "1", A, "Soldiers can be wounded and go down instead of dying (1/0)" },
	{ "tif_downed_chance", "0.2", A, "Chance that a killing hit downs a soldier instead (0..1)" },
	{ "tif_bleedout", "45", A, "Seconds a downed soldier lasts without treatment" },
	{ "tif_long_deaths", "1", A, "Wounded crawls / slow deaths sometimes (MW19 body)" },
	{ "tif_knockdowns", "1", A, "Blasts knock soldiers down (MW19 body: ragdoll, then a get-up)" },
	{ "tif_radio_range", "4000", A, "How far squads share sightings and call for backup (0 = off)" },
	{ "tif_voice", "1", A, "Soldier voice lines on/off" },
	{ "tif_flashlights", "2", A, "Soldier flashlights: 0 off, 1 always, 2 dark maps only" },
	{ "tif_board_unseen", "1", A, "Soldiers boarding where no player can see them go straight into their seats (1/0)" },
	{ "tif_follow_teleport", "1", A, "Followers left far behind or stuck rejoin their leader where no player can see it" },
	{ "tif_rescue", "1", A, "Rescue or remove soldiers that fell under the map (1/0)" },
	{ "tif_rescue_all", "0", A, "Also remove other NPCs / nextbots that fell under the map (1/0)" },
	{ "tif_corpse_time", "60", A, "Seconds soldier bodies and dropped guns stay (0 = until cleanup)" },
	{ "tif_think_budget_ms", "3", A, "Max milliseconds of AI thinking per server tick" },
	{ "tif_trace_budget", "60", A, "Max sight traces per server tick" },
	{ "tif_path_budget", "3", A, "Max path computations per server tick" },
	{ "tif_cover_trace_budget", "150", A, "Max cover-search traces per server tick" },
	{ "tif_cover_search_budget", "2", A, "Max cover searches started per server tick" },
	{ "tif_cover_precompute", "1", A, "Precompute map cover spots into an Octree using .ain AI nodes and navmesh (1/0)", 0, 1 },
	{ "tif_precache", "1", A, "Load soldier and gun models at map start (fewer stutters when a garrison appears)" },
}

for _, c in ipairs(LIST) do
	CreateConVar(c[1], c[2], bit.bor(c[3], R), c[4], c[5], c[6])
	SC[c[1]] = true
end
