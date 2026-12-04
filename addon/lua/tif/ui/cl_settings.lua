local CATEGORY = "TacticalInfantry"
local CATEGORY_EXP = "TacticalInfantryExperimental"

hook.Add("AddToolMenuCategories", "tif_menu_category", function()
	spawnmenu.AddToolCategory("Options", CATEGORY, "Tactical Infantry")
	spawnmenu.AddToolCategory("Options", CATEGORY_EXP, "Tactical Infantry (Experimental)")
end)

local function add_reset_button(form, convars, onReset)
	local button = form:Button("Reset")
	button.DoClick = function()
		for i = 1, #convars do
			local name = convars[i]
			local cv = GetConVar(name)
			if cv then
				TIF.SetConVar(name, cv:GetDefault())
			end
		end

		if onReset then
			onReset()
		end
	end

	return button
end

local function apply_tip(ctrl, tip)
	if tip and IsValid(ctrl) and ctrl.SetTooltip then
		ctrl:SetTooltip(tip)
	end

	return ctrl
end

local function Section(panel, title, expanded, build)
	local form = vgui.Create("DForm", panel)
	form:SetName(title)
	form:SetExpanded(expanded)
	panel:AddItem(form)

	local convars = {}
	local resets = {}
	local ui = { form = form }

	function ui.Check(label, convar, tip)
		convars[#convars + 1] = convar
		return apply_tip(TIF.BridgeConVarPanel(form:CheckBox(label, convar)), tip)
	end

	function ui.Slider(label, convar, lo, hi, decimals, tip)
		convars[#convars + 1] = convar
		return apply_tip(TIF.BridgeConVarPanel(form:NumSlider(label, convar, lo, hi, decimals)), tip)
	end

	function ui.Choice(label, convar, choices, tip)
		convars[#convars + 1] = convar
		local box = TIF.BridgeConVarPanel(form:ComboBox(label, convar))

		for i = 1, #choices do
			local item = choices[i]
			if istable(item) then
				box:AddChoice(item[1], item[2])
			else
				box:AddChoice(item)
			end
		end

		return apply_tip(box, tip)
	end

	function ui.FactionChoice(label, convar, tip)
		convars[#convars + 1] = convar
		local box = TIF.BridgeConVarPanel(form:ComboBox(label, convar))
		local added = {}
		local order = TIF and TIF.PlayerSideOrder or {}

		for i = 1, #order do
			local id = order[i]
			box:AddChoice(id)
			added[id] = true
		end

		for id, def in SortedPairs(TIF and TIF.Factions or {}) do
			if istable(def) and not def.hidden and not added[id] then
				box:AddChoice(id)
				added[id] = true
			end
		end

		return apply_tip(box, tip)
	end

	function ui.Key(label, convar, tip)
		convars[#convars + 1] = convar

		local row = vgui.Create("DPanel", form)
		row:SetTall(24)
		row:SetPaintBackground(false)

		local text = vgui.Create("DLabel", row)
		text:SetText(label)
		text:SetDark(true)
		text:Dock(LEFT)
		text:SetWide(150)

		local binder = vgui.Create("DBinder", row)
		binder:Dock(FILL)

		local function current()
			local cv = GetConVar(convar)
			local name = cv and string.lower(string.Trim(cv:GetString())) or ""
			local code = name ~= "" and input.GetKeyCode(name) or 0
			return code > 0 and code or 0
		end

		binder:SetValue(current())

		function binder:OnChange(code)
			local name = code and code > 0 and input.GetKeyName(code)
			RunConsoleCommand(convar, name and string.lower(name) or "")
		end

		function binder:DoRightClick()
			self:SetValue(0)
		end

		resets[#resets + 1] = function()
			if IsValid(binder) then
				binder:SetValue(0)
			end
		end

		form:AddItem(row)
		apply_tip(row, tip)
		return binder
	end

	function ui.Button(label, command, tip)
		local btn = form:Button(label)
		if command then
			btn.DoClick = function() LocalPlayer():ConCommand(command) end
		end

		return apply_tip(btn, tip)
	end

	function ui.OnReset(fn)
		resets[#resets + 1] = fn
	end

	build(ui)

	if #convars > 0 or #resets > 0 then
		add_reset_button(form, convars, #resets > 0 and function()
			for i = 1, #resets do
				resets[i]()
			end
		end or nil)
	end

	return form
end

local function ActionsPanel(panel)
	panel:ClearControls()
	panel:Help("Tactical Infantry Framework " .. tostring(TIF and TIF.Version or ""))

	Section(panel, "Spawn Squad", true, function(ui)
		local facBox = ui.form:ComboBox("Faction")
		local firstFac

		for id, def in SortedPairs(TIF and TIF.Factions or {}) do
			if istable(def) and not def.hidden and (def.models or def.variants) then
				local label = def.name and (def.name .. " (" .. id .. ")") or id
				facBox:AddChoice(label, id, not firstFac)
				firstFac = firstFac or id
			end
		end

		local sizeSlider = ui.form:NumSlider("Squad size", nil, 1, 12, 0)
		sizeSlider:SetValue(6)

		ui.Button("Spawn squad at crosshair").DoClick = function()
			local _, facId = facBox:GetSelected()
			local count = math.Round(sizeSlider:GetValue())
			LocalPlayer():ConCommand("tif_spawn_squad " .. (facId or firstFac or "insurgents") .. " " .. count)
		end

		ui.Button("Spawn following squad").DoClick = function()
			local _, facId = facBox:GetSelected()
			local count = math.Round(sizeSlider:GetValue())
			LocalPlayer():ConCommand("tif_spawn_squad " .. (facId or firstFac or "usmc") .. " " .. count .. " follow")
		end

		ui.OnReset(function()
			sizeSlider:SetValue(6)
			if firstFac then
				facBox:ChooseOptionID(1)
			end
		end)
	end)

	Section(panel, "Map & Cleanup", true, function(ui)
		ui.Button("Garrison map base", "tif_base_garrison")
		ui.Button("Remove all soldiers", "tif_clear")
		ui.Button("Remove all bases", "tif_base_clear")
	end)

	Section(panel, "Menus", true, function(ui)
		ui.Key("Squad wheel key", "tif_cl_key_squad", "Hold to open the squad wheel, release on an order. Right-click to unbind")
		ui.Key("Ping key", "tif_cl_key_ping", "Tap to mark what is under your crosshair, hold for the ping wheel. Right-click to unbind")
		ui.Check("Show squad and order markers", "tif_cl_squad_markers", "An icon above soldiers you lead and a marker where you sent them")
		ui.Button("Squad order menu", "tif_menu")
		ui.Button("Faction editor", "tif_factions")
	end)
end

local function server_general(ui)
	ui.Check("Freeze all soldiers", "tif_ai_disabled")
	ui.Check("Ignore players", "ai_ignoreplayers")
	ui.FactionChoice("Players' side", "tif_player_faction")
	ui.Choice("Difficulty", "tif_difficulty", { { "Recruit", "1" }, { "Regular", "2" }, { "Veteran", "3" }, { "Elite", "4" } },
		"Aim, reaction time, spotting, how fast they rethink, how often squads flank and flush, and dodging")
	ui.Choice("Combat style", "tif_combat_style", { { "Classic", "classic" }, { "Tactical", "tactical" } },
		"Classic: hold cover, peek and shoot, steady pushes. Tactical: dodging, breaking line of sight, frequent flanks and flushes")
	ui.Choice("Allied difficulty", "tif_difficulty_allies", { { "Same as enemies", "0" }, { "Recruit", "1" }, { "Regular", "2" }, { "Veteran", "3" }, { "Elite", "4" } })
	ui.Slider("Friendly kills before allies turn on you", "tif_teamkill_limit", 0, 10, 0, "0 turns this off. Lasts until the player dies")
	ui.Slider("Friendly kill forgotten after (seconds)", "tif_teamkill_forgive", 10, 1800, 0)
	ui.Check("HL2 & addon NPC relations", "tif_hl2_npcs")
	ui.Check("Crowd steering & unstacking", "tif_crowd")
	ui.Check("Indoor CQB pacing", "tif_indoor_cqb")
	ui.Check("Professional animations", "tif_professional")
	ui.Check("Avoid blank bodygroups", "tif_no_blank_bodygroups",
		"Skips empty submodels when randomizing NPCs (applies to new spawns)")
end

local function server_damage(ui)
	ui.Slider("Damage multiplier (all)", "tif_damage_scale", 0.1, 3, 2)
	ui.Slider("Friendly damage multiplier", "tif_damage_friendly", 0, 3, 2)
	ui.Slider("Enemy damage multiplier", "tif_damage_enemy", 0, 3, 2)
	ui.Slider("Accuracy multiplier", "tif_accuracy_scale", 0.25, 3, 2)
	ui.Slider("Health multiplier", "tif_health_scale", 0.25, 4, 2, "Applies to newly spawned soldiers")
	ui.Slider("Headshot multiplier", "tif_headshot_mult", 1, 5, 1)
	ui.Slider("Blast damage taken", "tif_blast_scale", 0.25, 3, 2)
	ui.Check("Fall damage", "tif_fall_damage")
	ui.Slider("Fall damage multiplier", "tif_fall_damage_mult", 0.25, 3, 2)
end

local function ServerPanel(panel)
	panel:ClearControls()
	panel:Help("Host or admin only")

	Section(panel, "General & Factions", true, server_general)

	Section(panel, "Damage & Health", false, server_damage)

	Section(panel, "Senses & Reactions", false, function(ui)
		ui.Choice("Perception profile", "tif_perception", { "long", "standard" }, "DTW always uses standard")
		ui.Slider("View distance", "tif_view_scale", 0.25, 2, 2)
		ui.Slider("Spotting speed", "tif_detect_scale", 0.25, 3, 2)
		ui.Slider("Reaction time", "tif_reaction_scale", 0, 3, 2, "Lower values react faster")
		ui.Slider("Gunshot hearing range", "tif_gunfire_radius", 500, 8000, 0)
	end)

	Section(panel, "Combat & Ordnance", false, function(ui)
		ui.Check("Throw grenades", "tif_grenades")
		ui.Slider("Grenades per soldier", "tif_grenade_count", 0, 6, 0)
		ui.Slider("Grenade damage", "tif_grenade_damage", 25, 300, 0)
		ui.Slider("Grenade blast radius", "tif_grenade_radius", 100, 500, 0)
		ui.Slider("Rockets per AT gunner", "tif_rpg_rockets", 0, 6, 0)
		ui.Slider("AT lone-target chance", "tif_rpg_lone_chance", 0, 1, 2)
		ui.Slider("Rocket damage", "tif_rocket_damage", 50, 400, 0)
		ui.Slider("Rocket blast radius", "tif_rocket_radius", 100, 500, 0)
		ui.Slider("Friendly flashbang effect", "tif_flash_friendly", 0, 1, 2, "0 disables friendly flashbang stun")
		ui.Check("Human shields", "tif_shield")
		ui.Check("MW22 combat reactions", "tif_react22")
	end)

	Section(panel, "CQB & Doors", false, function(ui)
		ui.Choice("Room flashbangs", "tif_cqb_flash", {
			{ "Off", "0" },
			{ "Allies of players", "1" },
			{ "All factions", "2" },
		})
		ui.Slider("Room flash chance", "tif_cqb_flash_chance", 0, 1, 2)
		ui.Check("Kicked doors come off hinges", "tif_cqb_door_off")
		ui.Check("Door opening animations", "tif_door_anims")
		ui.Check("Bump closed doors open", "tif_door_bump_open")
	end)

	Section(panel, "Morale & Casualties", false, function(ui)
		ui.Check("Morale (shaken & broken)", "tif_morale")
		ui.Check("Wounded soldiers go down", "tif_downed")
		ui.Slider("Downed chance on lethal hit", "tif_downed_chance", 0, 1, 2)
		ui.Slider("Bleedout time (s)", "tif_bleedout", 10, 120, 0)
		ui.Check("Long wounded deaths", "tif_long_deaths")
		ui.Check("Blast knockdowns", "tif_knockdowns")
	end)

	Section(panel, "Squads, Vehicles & Safety", false, function(ui)
		ui.Slider("Squad radio range", "tif_radio_range", 0, 10000, 0, "0 disables squad-to-squad radio")
		ui.Check("Voice callouts", "tif_voice")
		ui.Choice("Weapon flashlights", "tif_flashlights", {
			{ "Off", "0" },
			{ "Always on", "1" },
			{ "Dark spots only", "2" },
		}, "Dark spots are read from the map's baked lighting")
		ui.Slider("Flashlight darkness threshold", "tif_flashlight_dark", 0.25, 4, 2, "Higher switches lights on in brighter places")
		ui.Slider("Glide seat drop", "tif_mw_seat_drop", 10, 60, 0)
		ui.Check("Unseen soldiers warp to seats", "tif_board_unseen")
		ui.Check("Unseen followers rejoin leader", "tif_follow_teleport")
		ui.Check("Rescue soldiers under map", "tif_rescue")
		ui.Check("Remove other NPCs under map", "tif_rescue_all")
		ui.Slider("Corpse lifetime (s)", "tif_corpse_time", 0, 300, 0, "0 keeps corpses until cleanup")
	end)

	Section(panel, "Server Performance", false, function(ui)
		ui.Slider("AI think budget (ms/tick)", "tif_think_budget_ms", 0.5, 10, 1)
		ui.Slider("Sight trace budget", "tif_trace_budget", 10, 200, 0)
		ui.Slider("Path compute budget", "tif_path_budget", 1, 15, 0)
		ui.Slider("Cover trace budget", "tif_cover_trace_budget", 30, 400, 0)
		ui.Slider("Cover search budget", "tif_cover_search_budget", 1, 10, 0)
		ui.Check("Precompute cover Octree", "tif_cover_precompute")
		ui.Check("Precache models on map start", "tif_precache")
	end)
end

local function ClientPanel(panel)
	panel:ClearControls()

	Section(panel, "Animation & IK", true, function(ui)
		ui.Check("Out-of-view animation LOD", "tif_anim_lod")
		ui.Slider("Out-of-view updates per second", "tif_anim_lod_rate", 2, 30, 0, "How often soldiers you can't see animate")
		ui.Check("Distant soldiers animate at a lower rate", "tif_anim_lod_far", "60/30/20 updates per second past 800/2000/4000 units")
		ui.Check("Foot IK on slopes & steps", "tif_foot_ik")
		ui.Slider("Foot IK range", "tif_foot_ik_range", 300, 4000, 0)
		ui.Slider("Max foot IK per frame", "tif_foot_ik_max", 0, 32, 0)
		ui.Check("Left-hand weapon IK", "tif_hand_ik")
		ui.Check("Runners lean into turns", "tif_turn_lean")
		ui.Check("Eye tracking", "tif_eyes")
		ui.Slider("Recoil kick strength", "tif_recoil_scale", 0, 2, 2)
		ui.Check("Draw faction models", "tif_cl_retarget")
		ui.Check("Fast bone copy", "tif_fast_bones", "Reuses bone matrices to reduce client garbage")
	end)

	Section(panel, "Visuals & Effects", false, function(ui)
		ui.Check("Dropped reload magazines", "tif_mag_drop")
		ui.Slider("Max real flashlights", "tif_flashlight_max", 0, 16, 0)
		ui.Slider("Flashlight draw distance", "tif_flashlight_dist", 500, 6000, 0)
	end)

	Section(panel, "Audio", false, function(ui)
		ui.Check("Movement & foley sounds", "tif_foley")
		ui.Slider("Foley volume", "tif_foley_volume", 0, 2, 2)
	end)

	Section(panel, "Debug", false, function(ui)
		ui.Button("Profile for 10 seconds", "tif_profile 10", "Times hooks, TIF functions, soldiers and net on client and server. Reports go to data/tif/profile_client.txt and profile_server.txt")
		ui.Check("Live timing overlay", "tif_prof_hud")
		ui.Check("Show cover Octree", "tif_debug_octree")
		ui.Slider("Octree view radius", "tif_debug_octree_radius", 400, 4000, 0)
		if TIF and TIF.Dev then
			ui.Check("Debug overlay & console log", "tif_debug")
			ui.Check("Show cover points", "tif_debug_cover")
			ui.Check("Show movement paths", "tif_debug_paths")
		end
	end)
end

local function faction_choices()
	local out = {}
	for label, id in SortedPairs(TIF and TIF.FactionComboValues and TIF.FactionComboValues() or { ["Auto (hostile to you)"] = "auto" }) do
		out[#out + 1] = { label, id }
	end

	return out
end

local REWARD_TRIGGERS = { { "Every N waves", "every" }, { "Specific wave", "exact" } }

local REWARD_KINDS = {
	{ "Health", "health" }, { "Health (%)", "health_pct" }, { "Armor", "armor" }, { "Armor (%)", "armor_pct" },
	{ "Ammo", "ammo" }, { "Give weapon or item", "give" }, { "Spawn entity", "entity" }, { "Console command", "command" },
}

local REWARD_FIELDS = {
	health = { amount = { 1, 500, 25 } },
	health_pct = { amount = { 1, 100, 50 } },
	armor = { amount = { 1, 500, 25 } },
	armor_pct = { amount = { 1, 100, 50 } },
	ammo = { target = "Ammo type (blank: clips for held guns)", amount = { 1, 200, 2 } },
	give = { target = "weapon_tifmw_m4_sof_a", amount = { 1, 20, 1 } },
	entity = { target = "item_healthkit", amount = { 1, 20, 1 } },
	command = { target = "say Wave {wave} cleared" },
}

local HL2_ITEMS = {
	"weapon_crowbar", "weapon_pistol", "weapon_357", "weapon_smg1", "weapon_ar2", "weapon_shotgun", "weapon_crossbow",
	"weapon_frag", "weapon_rpg", "item_healthkit", "item_healthvial", "item_battery", "item_ammo_pistol", "item_ammo_357",
	"item_ammo_smg1", "item_ammo_smg1_grenade", "item_ammo_ar2", "item_ammo_ar2_altfire", "item_box_buckshot",
	"item_ammo_crossbow", "item_rpg_round",
}

local function reward_when(item)
	if item.mode == "exact" then return "Wave " .. item.wave end
	if item.wave <= 1 then return "Every wave" end

	return "Every " .. item.wave .. " waves"
end

local function reward_text(item)
	local k, n, t = item.kind, item.amount, item.target
	if k == "health" then return "Health +" .. n end
	if k == "health_pct" then return "Health +" .. n .. "%" end
	if k == "armor" then return "Armor +" .. n end
	if k == "armor_pct" then return "Armor +" .. n .. "%" end
	if k == "ammo" then return t ~= "" and ("Ammo " .. t .. " +" .. n) or ("Ammo +" .. n .. (n == 1 and " clip" or " clips")) end
	if k == "give" then return "Give " .. t .. (n > 1 and (" x" .. n) or "") end
	if k == "entity" then return "Spawn " .. t .. (n > 1 and (" x" .. n) or "") end
	if k == "command" then return "Command: " .. t end

	return k
end

local function reward_targets(kind, text)
	local query = string.lower(string.Trim(text or ""))
	local out, seen = {}, {}

	local function push(name)
		if #out >= 16 or seen[name] then return end
		if query == "" or string.find(string.lower(name), query, 1, true) then
			seen[name] = true
			out[#out + 1] = name
		end
	end

	if kind == "ammo" then
		for _, name in pairs(game.GetAmmoTypes() or {}) do
			push(name)
		end
	elseif kind == "give" or kind == "entity" then
		for _, name in ipairs(HL2_ITEMS) do
			push(name)
		end

		for _, wep in ipairs(weapons.GetList()) do
			if wep.ClassName then
				push(wep.ClassName)
			end
		end

		if kind == "entity" then
			for name in pairs(scripted_ents.GetList()) do
				push(name)
			end
		end
	else
		return nil
	end

	table.sort(out)
	return out
end

local function reward_controls(form)
	local RW = TIF and TIF.Rewards
	if not RW then return end

	local list = vgui.Create("DListView", form)
	list:SetTall(130)
	list:SetMultiSelect(false)
	list:AddColumn("When"):SetFixedWidth(100)
	list:AddColumn("Reward")
	form:AddItem(list)

	local function refresh()
		if not IsValid(list) then
			hook.Remove("TIF_RewardsUpdated", "tif_settings_rewards")
			return
		end

		list:Clear()
		for i, item in ipairs(RW.List or {}) do
			list:AddLine(reward_when(item), reward_text(item)).tifIndex = i
		end
	end

	refresh()
	hook.Add("TIF_RewardsUpdated", "tif_settings_rewards", refresh)
	RW.Request()

	local trigger = form:ComboBox("Trigger")
	for _, c in ipairs(REWARD_TRIGGERS) do
		trigger:AddChoice(c[1], c[2], c[2] == "every")
	end

	local wave = form:NumSlider("Wave", nil, 1, 100, 0)
	wave:SetValue(1)

	local kindBox = form:ComboBox("Reward")
	for _, c in ipairs(REWARD_KINDS) do
		kindBox:AddChoice(c[1], c[2], c[2] == "health")
	end

	local target = form:TextEntry("Item or command")
	local amount = form:NumSlider("Amount", nil, 1, 500, 0)
	local kind = "health"

	local function sync(k)
		kind = k
		local f = REWARD_FIELDS[k] or {}
		target:SetEnabled(f.target ~= nil)
		target:SetPlaceholderText(f.target or "")
		amount:SetEnabled(f.amount ~= nil)

		if f.amount then
			amount:SetMinMax(f.amount[1], f.amount[2])
			amount:SetValue(f.amount[3])
		else
			amount:SetValue(1)
		end
	end

	kindBox.OnSelect = function(_, _, _, data)
		sync(data)
	end

	target.GetAutoComplete = function(_, text)
		return reward_targets(kind, text)
	end

	sync("health")

	form:Button("Add reward").DoClick = function()
		local _, mode = trigger:GetSelected()
		local text = string.Trim(target:GetValue() or "")
		local f = REWARD_FIELDS[kind] or {}
		if f.target and kind ~= "ammo" and text == "" then return end

		RW.Add({
			mode = mode or "every",
			wave = math.max(1, math.Round(wave:GetValue())),
			kind = kind,
			target = f.target and text or "",
			amount = math.max(1, math.Round(amount:GetValue())),
		})
	end

	form:Button("Remove selected").DoClick = function()
		local _, line = list:GetSelectedLine()
		if IsValid(line) and line.tifIndex then
			RW.Remove(line.tifIndex)
		end
	end

	form:Button("Clear rewards").DoClick = function()
		RW.Clear()
	end
end

local function DirectorsPanel(panel)
	panel:ClearControls()
	panel:Help("Defaults for newly placed directors. Changes also apply to the ones already placed.")

	Section(panel, "Soldier Director", true, function(ui)
		ui.Choice("Faction", "tif_dir_faction", faction_choices())
		ui.Check("Only spawn where players can reach", "tif_dir_reachable", "Skips navmesh the players can't walk to, like clipped-off areas outside the map. Also applies to Survival")
		ui.Slider("Soldiers alive at once", "tif_dir_max_alive", 1, 80, 0)
		ui.Slider("Ambient squads", "tif_dir_ambient", 0, 10, 0)
		ui.Slider("Squads per assault", "tif_dir_assault", 0, 6, 0)
		ui.Slider("Min squad size", "tif_dir_squad_min", 1, 12, 0)
		ui.Slider("Max squad size", "tif_dir_squad_max", 1, 12, 0)
		ui.Slider("Min assault interval (s)", "tif_dir_assault_min", 15, 900, 0)
		ui.Slider("Max assault interval (s)", "tif_dir_assault_max", 15, 900, 0)
		ui.Slider("Min spawn distance", "tif_dir_spawn_min", 300, 6000, 0)
		ui.Slider("Max spawn distance", "tif_dir_spawn_max", 600, 10000, 0)
		ui.Slider("Peak intensity", "tif_dir_peak", 20, 400, 0)
		ui.Slider("Relax intensity", "tif_dir_relax", 0, 200, 0)
		ui.Slider("Relax time (s)", "tif_dir_relax_time", 0, 600, 0)
	end)

	Section(panel, "Soldier Survival", false, function(ui)
		ui.Choice("Faction", "tif_surv_faction", faction_choices())
		ui.Check("One faction per wave (random hostile)", "tif_surv_one_faction")
		ui.Check("Only spawn where players can reach", "tif_dir_reachable", "Skips navmesh the players can't walk to. Shared with the Soldier Director")
		ui.Check("Onslaught instead of waves", "tif_surv_onslaught")
		ui.Check("Escalating stages", "tif_surv_stages")
		ui.Slider("First wave size", "tif_surv_start", 1, 60, 0)
		ui.Slider("Wave growth (%)", "tif_surv_growth", 0, 100, 0)
		ui.Slider("Break between waves (s)", "tif_surv_break", 0, 300, 0)
		ui.Slider("Soldiers alive at once", "tif_surv_max_alive", 1, 80, 0)
		ui.Slider("Min squad size", "tif_surv_squad_min", 1, 12, 0)
		ui.Slider("Max squad size", "tif_surv_squad_max", 1, 12, 0)
		ui.Slider("Min spawn distance", "tif_surv_spawn_min", 300, 6000, 0)
		ui.Slider("Max spawn distance", "tif_surv_spawn_max", 600, 10000, 0)
		ui.Check("Show HUD", "tif_surv_hud")
		ui.Check("Wave rewards", "tif_surv_rewards")
	end)

	local rewards = Section(panel, "Wave Rewards", false, function() end)
	rewards:Help("Given to every living player when a survival wave is cleared, or in onslaught when the heat level goes up (heat counts as the wave)")
	reward_controls(rewards)
end

local function FactionsPanel(panel)
	panel:ClearControls()

	Section(panel, "Faction Editor", true, function(ui)
		ui.Button("Open faction editor").DoClick = function()
			if TIF and TIF.FactionEditor and TIF.FactionEditor.Open then
				TIF.FactionEditor.Open()
			else
				LocalPlayer():ConCommand("tif_factions")
			end
		end
	end)
end

local function ExperimentalPanel(panel)
	panel:ClearControls()
	panel:Help("Experimental features")

	Section(panel, "GOAP AI", true, function(ui)
		ui.Check("GOAP combat AI", "tif_exp_goap", "On by default. Turn off to use the legacy combat brain")
		ui.Check("Squad tactics", "tif_exp_goap_squad")
		ui.Check("Avoid killzones", "tif_exp_goap_killzones")
		ui.Check("Read enemy state", "tif_exp_goap_player_read")
	end)

	Section(panel, "Cover Octree", false, function(ui)
		ui.Check("Precompute cover Octree", "tif_cover_precompute")
		ui.Check("Show cover Octree", "tif_debug_octree")
		ui.Slider("Octree view radius", "tif_debug_octree_radius", 400, 4000, 0)
		ui.Button("Rebake cover Octree", "tif_cover_rebake")
	end)

	Section(panel, "Diagnostics", false, function(ui)
		ui.Check("Show GOAP plans", "tif_exp_goap_debug")
		ui.Check("Log GOAP decisions", "tif_exp_goap_log")
	end)
end

hook.Add("PopulateToolMenu", "tif_settings", function()
	spawnmenu.AddToolMenuOption("Options", CATEGORY, "tif_actions", "Actions", "", "", ActionsPanel)
	spawnmenu.AddToolMenuOption("Options", CATEGORY, "tif_server", "Server", "", "", ServerPanel)
	spawnmenu.AddToolMenuOption("Options", CATEGORY, "tif_directors", "Directors", "", "", DirectorsPanel)
	spawnmenu.AddToolMenuOption("Options", CATEGORY, "tif_client", "Client", "", "", ClientPanel)
	spawnmenu.AddToolMenuOption("Options", CATEGORY, "tif_factions_tab", "Factions", "", "", FactionsPanel)
	spawnmenu.AddToolMenuOption("Options", CATEGORY_EXP, "tif_exp_ai", "GOAP AI", "", "", ExperimentalPanel)
end)
