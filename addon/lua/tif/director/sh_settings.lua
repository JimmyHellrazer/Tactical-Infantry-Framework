TIF.DirectorSettings = TIF.DirectorSettings or {}
local DS = TIF.DirectorSettings

local FLAGS = bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED)

DS.Specs = {
	tif_director = {
		{ "Faction", "tif_dir_faction", "auto", "string", help = "Soldier Director faction (auto, random or a faction id)" },
		{ "MaxAlive", "tif_dir_max_alive", 24, "int", 1, 80, help = "Soldier Director soldiers alive at once" },
		{ "AmbientSquads", "tif_dir_ambient", 3, "int", 0, 10, help = "Soldier Director ambient squads" },
		{ "AssaultSquads", "tif_dir_assault", 2, "int", 0, 6, help = "Soldier Director squads per assault" },
		{ "SquadMin", "tif_dir_squad_min", 4, "int", 1, 12, help = "Soldier Director min squad size" },
		{ "SquadMax", "tif_dir_squad_max", 6, "int", 1, 12, help = "Soldier Director max squad size" },
		{ "AssaultMin", "tif_dir_assault_min", 60, "int", 15, 900, help = "Soldier Director min assault interval (s)" },
		{ "AssaultMax", "tif_dir_assault_max", 120, "int", 15, 900, help = "Soldier Director max assault interval (s)" },
		{ "SpawnMin", "tif_dir_spawn_min", 1200, "int", 300, 6000, help = "Soldier Director min spawn distance" },
		{ "SpawnMax", "tif_dir_spawn_max", 3500, "int", 600, 10000, help = "Soldier Director max spawn distance" },
		{ "PeakIntensity", "tif_dir_peak", 120, "int", 20, 400, help = "Soldier Director peak intensity" },
		{ "RelaxIntensity", "tif_dir_relax", 25, "int", 0, 200, help = "Soldier Director relax intensity" },
		{ "RelaxTime", "tif_dir_relax_time", 40, "int", 0, 600, help = "Soldier Director relax time (s)" },
	},
	tif_survival = {
		{ "Faction", "tif_surv_faction", "auto", "string", help = "Soldier Survival faction (auto, random or a faction id)" },
		{ "OneFaction", "tif_surv_one_faction", true, "bool", help = "Soldier Survival: one random faction per wave" },
		{ "Onslaught", "tif_surv_onslaught", false, "bool", help = "Soldier Survival onslaught instead of waves" },
		{ "Stages", "tif_surv_stages", true, "bool", help = "Soldier Survival escalating stages" },
		{ "ShowHUD", "tif_surv_hud", true, "bool", help = "Soldier Survival HUD" },
		{ "StartSize", "tif_surv_start", 6, "int", 1, 60, help = "Soldier Survival first wave size" },
		{ "Growth", "tif_surv_growth", 25, "int", 0, 100, help = "Soldier Survival wave growth (%)" },
		{ "MaxAlive", "tif_surv_max_alive", 24, "int", 1, 80, help = "Soldier Survival soldiers alive at once" },
		{ "SquadMin", "tif_surv_squad_min", 3, "int", 1, 12, help = "Soldier Survival min squad size" },
		{ "SquadMax", "tif_surv_squad_max", 5, "int", 1, 12, help = "Soldier Survival max squad size" },
		{ "BreakTime", "tif_surv_break", 25, "int", 0, 300, help = "Soldier Survival break between waves (s)" },
		{ "SpawnMin", "tif_surv_spawn_min", 1000, "int", 300, 6000, help = "Soldier Survival min spawn distance" },
		{ "SpawnMax", "tif_surv_spawn_max", 3000, "int", 600, 10000, help = "Soldier Survival max spawn distance" },
	},
}

DS.ConVars = DS.ConVars or {}

for _, spec in pairs(DS.Specs) do
	for _, s in ipairs(spec) do
		local def = s[3]
		local str = s[4] == "bool" and (def and "1" or "0") or tostring(def)
		DS.ConVars[s[2]] = CreateConVar(s[2], str, FLAGS, s.help, s[5], s[6])
	end
end

CreateConVar("tif_surv_rewards", "1", FLAGS, "Soldier Survival wave rewards")
CreateConVar("tif_dir_reachable", "1", FLAGS, "Directors only spawn soldiers in navmesh areas the players can walk to (and back from)")

local function value_of(s, raw)
	if s[4] == "bool" then return tobool(raw) end
	if s[4] == "int" then return math.Clamp(math.floor(tonumber(raw) or s[3]), s[5], s[6]) end

	raw = string.Trim(tostring(raw or ""))
	return raw ~= "" and raw or s[3]
end

local function set(ent, s, raw)
	local fn = ent["Set" .. s[1]]
	if fn then
		fn(ent, value_of(s, raw))
	end
end

function DS.Apply(ent)
	local spec = DS.Specs[ent:GetClass()]
	if not spec then return end

	for _, s in ipairs(spec) do
		local cv = DS.ConVars[s[2]]
		if cv then
			set(ent, s, cv:GetString())
		end
	end
end

if SERVER then
	for class, spec in pairs(DS.Specs) do
		for _, s in ipairs(spec) do
			cvars.AddChangeCallback(s[2], function(_, _, new)
				for _, ent in ipairs(ents.FindByClass(class)) do
					if IsValid(ent) and not ent.tifAuto then
						set(ent, s, new)
					end
				end
			end, "tif_director_settings")
		end
	end
end
