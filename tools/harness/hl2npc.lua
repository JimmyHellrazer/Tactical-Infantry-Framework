isfunction = isfunction or function(f) return type(f) == "function" end
timer = timer or { Create = function() end, Simple = function() end, Remove = function() end }
-- Offline (0.38.15): HL2 / addon NPCs get a side (core/sh_factions.lua) and NPC <-> soldier relationships (compat/sv_hl2npc.lua).
local pass, fail = 0, 0
local function check(c, what) if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end end
SERVER, CLIENT = true, false
FCVAR_ARCHIVE, FCVAR_REPLICATED = 1, 2
bit = { bor = function(a, b) return a + b end }
local cv = { tif_player_faction = "pmc", tif_hl2_npcs = "1" }
function CreateConVar(name, def) cv[name] = cv[name] or def return {
	GetString = function() return cv[name] end, GetBool = function() return cv[name] ~= "0" end } end
function GetConVar(name) return cv[name] and { GetBool = function() return cv[name] == "1" end } or nil end
local cbs = {}
cvars = { AddChangeCallback = function(n, fn) cbs[n] = fn end }
CLASS_PLAYER, CLASS_PLAYER_ALLY, CLASS_PLAYER_ALLY_VITAL, CLASS_ANTLION, CLASS_BARNACLE, CLASS_BULLSEYE = 1, 2, 3, 4, 5, 6
CLASS_CITIZEN_PASSIVE, CLASS_CITIZEN_REBEL, CLASS_COMBINE, CLASS_COMBINE_GUNSHIP, CLASS_CONSCRIPT, CLASS_HEADCRAB = 7, 8, 9, 10, 11, 12
CLASS_MANHACK, CLASS_METROPOLICE, CLASS_MILITARY, CLASS_SCANNER, CLASS_STALKER, CLASS_VORTIGAUNT, CLASS_ZOMBIE = 13, 14, 15, 16, 17, 18, 19
CLASS_PROTOSNIPER, CLASS_MISSILE, CLASS_FLARE, CLASS_EARTH_FAUNA, CLASS_HACKED_ROLLERMINE, CLASS_COMBINE_HUNTER = 20, 21, 22, 23, 24, 25
D_ER, D_HT, D_FR, D_LI, D_NU = 0, 1, 2, 3, 4
FL_NOTARGET, MOVETYPE_NOCLIP, NPC_STATE_DEAD = 1, 8, 7
local NOW = 100
function istable(x) return type(x) == "table" end
function CurTime() return NOW end
function IsValid(x) return x ~= nil and x ~= false and not (type(x) == "table" and x.removed) end
local plyDisp = {}
local ply = { IsPlayer = function() return true end, IsNPC = function() return false end, GetNW2String = function(_, _, d) return d end,
	Alive = function() return true end, GetMoveType = function() return 0 end, IsFlagSet = function() return false end }
player = { GetAll = function() return { ply } end }
TIF = { Factions = { pmc = { side = "ally" }, militia = { side = "enemy" } } }
assert(loadfile(ROOT .. "tif/core/sh_factions.lua"))()

local function npc(class, cls, o)
	o = o or {}
	local e = { class = class, cls = cls, hp = o.hp or 50, rel = {} }
	function e:IsNPC() return true end
	function e:IsPlayer() return false end
	function e:GetClass() return self.class end
	function e:Classify() return self.cls end
	function e:Health() return self.hp end
	function e:IsFlagSet() return false end
	function e:GetNPCState() return 3 end
	function e:GetNW2String(_, d) return o.tag or d end
	function e:Disposition(p) return o.disp or D_NU end
	function e:AddEntityRelationship(t, d) self.rel[t] = d end
	return e
end
local function soldier(f)
	return { TIFSoldier = true, GetTIFFaction = function() return f end, IsPlayer = function() return false end,
		IsNPC = function() return false end, Health = function() return 100 end,
		AddFlags = function() end, RemoveFlags = function() end }
end

local combine = npc("npc_combine_s", CLASS_COMBINE)
local cop = npc("npc_metropolice", CLASS_METROPOLICE)
local rebel = npc("npc_citizen", CLASS_PLAYER_ALLY)
local vort = npc("npc_vortigaunt", CLASS_VORTIGAUNT)
local zombie = npc("npc_zombie", CLASS_ZOMBIE)
local antlion = npc("npc_antlion", CLASS_ANTLION)
local passive = npc("npc_citizen", CLASS_CITIZEN_PASSIVE)
local bull = npc("npc_bullseye", CLASS_BULLSEYE)
local vjHater = npc("npc_vj_thing", 0, { disp = D_HT })
local vjFriend = npc("npc_vj_pal", 0, { disp = D_LI })
local tagged = npc("npc_whatever", CLASS_COMBINE, { tag = "militia" })
check(TIF.FactionOf(combine) == "hl2_combine" and TIF.FactionOf(cop) == "hl2_combine", "Combine / metrocops: hl2_combine")
check(TIF.FactionOf(rebel) == "pmc" and TIF.FactionOf(vort) == "pmc", "rebels / vortigaunts: the players' faction")
check(TIF.FactionOf(zombie) == "hl2_monster" and TIF.FactionOf(antlion) == "hl2_monster", "zombies / antlions: hl2_monster")
check(TIF.FactionOf(passive) == nil and TIF.FactionOf(bull) == nil, "passive citizens / bullseyes: no side")
check(TIF.FactionOf(vjHater) == "hl2_hostile" and TIF.FactionOf(vjFriend) == "pmc", "unknown class: by how it feels about players")
check(TIF.FactionOf(tagged) == "militia", "an NW2 tif_faction tag wins")
local pmc, mil = soldier("pmc"), soldier("militia")
check(TIF.Relation(pmc, combine) == TIF.REL_HOSTILE and TIF.Relation(mil, combine) == TIF.REL_HOSTILE, "Combine: hostile to TIF factions")
check(TIF.Relation(pmc, rebel) == TIF.REL_ALLY and TIF.Relation(mil, rebel) == TIF.REL_HOSTILE, "rebels: with the PMC, against the militia")
check(TIF.Relation(pmc, zombie) == TIF.REL_HOSTILE and TIF.Relation(mil, zombie) == TIF.REL_HOSTILE, "zombies: everyone's enemy")
check(TIF.Relation(mil, tagged) == TIF.REL_ALLY, "a militia-tagged NPC is the militia's ally")
check(TIF.IsLiveCombatant(combine) and TIF.IsLiveCombatant(zombie) and not TIF.IsLiveCombatant(passive), "combatants: sided NPCs only")
local dead = npc("npc_combine_s", CLASS_COMBINE, { hp = 0 })
check(not TIF.IsLiveCombatant(dead), "a dead NPC isn't")
-- the players' faction changes: rebels follow (cache cleared by TIF.NPCRefresh)
cv.tif_player_faction = "militia"
check(TIF.FactionOf(rebel) == "militia", "rebels follow tif_player_faction")
cv.tif_player_faction = "pmc"

-- sync: NPC -> soldier relationships
local function bot(class, o)
	o = o or {}
	local e = { class = class, hp = o.hp or 100 }
	function e:IsNPC() return false end
	function e:IsNextBot() return true end
	function e:IsPlayer() return false end
	function e:GetClass() return self.class end
	function e:Health() return self.hp end
	function e:IsFlagSet() return false end
	function e:GetNW2String(k, d) if k == "tif_faction" and o.tag then return o.tag end return d end
	return e
end
-- 2026-11-25: horde_zombies' hz_zombie (a NextBot tagged tif_faction = hl2_monster)
local hz = bot("hz_zombie", { tag = "hl2_monster" })
local civBot = bot("tif_civilian")
civBot.TIFCivilian = true
local plainBot = bot("some_nextbot")
check(TIF.FactionOf(hz) == "hl2_monster", "horde zombie: its tif_faction tag (hl2_monster)")
check(TIF.Relation(pmc, hz) == TIF.REL_HOSTILE and TIF.Relation(mil, hz) == TIF.REL_HOSTILE, "horde zombies: hostile to every TIF faction")
check(TIF.IsLiveCombatant(hz), "a live horde zombie is a combatant")
hz.hz_dead = true
check(not TIF.IsLiveCombatant(hz), "... not while its death plays (hz_dead)")
hz.hz_dead = nil
check(TIF.FactionOf(civBot) == nil and not TIF.IsLiveCombatant(civBot), "TIF civilians: no side")
check(TIF.FactionOf(plainBot) == nil and not TIF.IsLiveCombatant(plainBot), "an untagged NextBot: no side")

local hooks, timers = {}, {}
hook = { Add = function(ev, id, fn) hooks[ev] = fn end }
timer = { Simple = function(_, fn) fn() end, Create = function(n, _, _, fn) timers[n] = fn end }
ents = { GetAll = function() return { combine, rebel, zombie, passive, bull, hz, civBot } end }
TIF.Soldiers = { pmc, mil }
TIF.NPCs = {}
assert(loadfile(ROOT .. "tif/compat/sv_hl2npc.lua"))()
check(#TIF.NPCs == 5, "tracked: the NPCs and the horde zombie, not the bullseye or civilian (" .. #TIF.NPCs .. ")")
local okSync = pcall(timers.tif_hl2npc_sync)
check(okSync, "sync skips the NextBots (no NPC relationships on them)")
check(combine.rel[pmc] == D_HT and combine.rel[mil] == D_HT, "Combine hate both soldiers")
check(rebel.rel[pmc] == D_LI and rebel.rel[mil] == D_HT, "rebels like the PMC, hate the militia")
check(zombie.rel[pmc] == D_HT, "zombies hate soldiers")
check(next(passive.rel) == nil, "passive citizens untouched")
local calls = 0
local add0 = combine.AddEntityRelationship
combine.AddEntityRelationship = function(s, t, d) calls = calls + 1 add0(s, t, d) end
timers.tif_hl2npc_sync()
check(calls == 0, "set once per pair, not every second")
-- switched off: neutral again, and not combatants
cv.tif_hl2_npcs = "0"
check(pcall(cbs.tif_hl2_npcs, nil, "1", "0"), "switching off: no error on the NextBots")
check(combine.rel[pmc] == D_NU, "tif_hl2_npcs 0: NPCs back to neutral")
check(not TIF.IsLiveCombatant(combine), "tif_hl2_npcs 0: not combatants")
cv.tif_hl2_npcs = "1"
-- perception scans them
local src = io.open(ROOT .. "tif/npc/sv_perception.lua"):read("*a")
check(src:find("local e = npcs[i] if IsValid(e) then consider(e)", 1, true) ~= nil, "perception considers NPCs")
-- 2026-11-25: old faction ids as aliases (militia -> insurgents, pmc -> usmc)
do
	TIF.Factions.insurgents = { side = "enemy" } if TIF.ClearRelationCache then TIF.ClearRelationCache() end
	TIF.Factions.usmc = { side = "ally" } if TIF.ClearRelationCache then TIF.ClearRelationCache() end
	TIF.Factions.chechen = { side = "enemy", allies = { militia = true } }   -- a content pack naming the old id
	if TIF.ClearRelationCache then TIF.ClearRelationCache() end
	TIF.Factions.contractors = { side = "ally", allies = { pmc = true } } if TIF.ClearRelationCache then TIF.ClearRelationCache() end
	TIF.FactionAlias = { militia = "insurgents", pmc = "usmc" }
	local R = TIF.FactionRelation
	check(R("militia", "insurgents") == TIF.REL_ALLY and R("pmc", "usmc") == TIF.REL_ALLY, "an alias is its faction")
	check(R("chechen", "insurgents") == TIF.REL_ALLY and R("insurgents", "chechen") == TIF.REL_ALLY, "allied with militia = allied with the insurgents, both ways")
	check(R("contractors", "usmc") == TIF.REL_ALLY, "allied with pmc = allied with the marines")
	check(R("insurgents", "usmc") == TIF.REL_HOSTILE and R("militia", "pmc") == TIF.REL_HOSTILE, "insurgents vs marines: hostile (old ids too)")
	check(R("chechen", "usmc") == TIF.REL_HOSTILE, "others stay hostile")
	TIF.FactionAlias = nil
end
do
	TIF.FactionAlias = nil
	if TIF.ClearRelationCache then TIF.ClearRelationCache() end
	local function vj(classes, o)
		local e = npc("npc_vj_x", 0, o)
		e.IsVJBaseSNPC = true
		e.VJ_NPC_Class = classes
		return e
	end
	check(TIF.FactionOf(vj({ "CLASS_PLAYER_ALLY" })) == "pmc", "VJ player ally: the players' faction")
	check(TIF.FactionOf(vj({ "CLASS_COMBINE" })) == "hl2_combine", "VJ Combine: hl2_combine")
	check(TIF.FactionOf(vj({ "CLASS_ZOMBIE" })) == "hl2_monster" and TIF.FactionOf(vj({ "CLASS_XEN" })) == "hl2_monster", "VJ zombie / Xen: hl2_monster")
	check(TIF.FactionOf(vj({ "CLASS_TIF_MILITIA" })) == "militia", "VJ NPC on a TIF faction's class: that faction")
	local cartel = vj({ "CLASS_CARTEL" })
	check(TIF.FactionOf(cartel) == "vj_class_cartel", "other VJ class: its own side")
	check(TIF.Relation(pmc, cartel) == TIF.REL_HOSTILE and TIF.Relation(mil, cartel) == TIF.REL_HOSTILE, "an unknown VJ faction is hostile to TIF factions")
	check(TIF.IsLiveCombatant(cartel), "and TIF soldiers fight it")
	check(TIF.FactionOf(vj({}, { disp = D_NU })) == nil, "VJ NPC with no class and no opinion yet: no side")
	local late = vj({}, { disp = D_NU })
	check(TIF.FactionOf(late) == nil, "VJ NPC that hasn't noticed the player: undecided")
	late.Disposition = function() return D_HT end
	NOW = NOW + 1
	check(TIF.FactionOf(late) == nil, "still cached for a moment")
	NOW = NOW + 3
	check(TIF.FactionOf(late) == "hl2_hostile", "re-checked: now hostile (was locked to 'no side' forever before)")
	local fr = vj({ "CLASS_CARTEL" })
	fr.PlayerFriendly = true
	check(TIF.FactionOf(fr) == "pmc", "VJ PlayerFriendly: the players' side")
	NOW = NOW + 20
	check(TIF.FactionOf(bull) == nil and TIF.FactionOf(combine) == "hl2_combine", "HL2 classes stay as they were")
end

local function drg(factions, o)
	o = o or {}
	local e = { class = "npc_drg_x", hp = o.hp or 60, IsDrGNextbot = true, ent = {} }
	function e:IsNPC() return false end
	function e:IsNextBot() return true end
	function e:IsPlayer() return false end
	function e:GetClass() return self.class end
	function e:Health() return self.hp end
	function e:IsFlagSet() return false end
	function e:GetNW2String(_, d) return d end
	function e:GetFactions() return factions end
	function e:GetRelationship(p) return o.disp or D_NU end
	function e:IsDown() return o.down or false end
	function e:IsDead() return false end
	function e:SetEntityRelationship(t, d, prio) self.ent[t] = { d, prio } end
	return e
end
do
	NOW = NOW + 30
	check(TIF.FactionOf(drg({ "FACTION_HL2_ZOMBIES" })) == "hl2_monster", "DrG zombie faction: hl2_monster")
	check(TIF.FactionOf(drg({ "FACTION_HL2_COMBINE" })) == "hl2_combine", "DrG Combine faction: hl2_combine")
	check(TIF.FactionOf(drg({ "FACTION_HL2_REBELS" })) == TIF.PlayerFaction(), "DrG rebels: the players' faction")
	check(TIF.FactionOf(drg({ "FACTION_TIF_MILITIA" })) == "militia", "DrG bot on FACTION_TIF_<X>: that TIF faction")
	check(TIF.FactionOf(drg({ "FACTION_SCP" })) == "drg_faction_scp", "other DrG faction: its own side")
	check(TIF.FactionOf(drg({ "FACTION_HL2_ANIMALS" })) == nil, "DrG animals: no side")
	check(TIF.FactionOf(drg({}, { disp = D_HT })) == "hl2_hostile", "DrG bot with no faction that hates players: hostile")
	check(TIF.FactionOf(drg({})) == nil, "DrG bot with no faction, neutral to players: no side")
	local z = drg({ "FACTION_HL2_ZOMBIES" })
	check(TIF.IsLiveCombatant(z), "DrG zombie: TIF soldiers fight it")
	check(not TIF.IsLiveCombatant(drg({ "FACTION_HL2_ZOMBIES" }, { down = true })) and not TIF.IsLiveCombatant(drg({ "FACTION_HL2_ZOMBIES" }, { hp = 0 })), "downed / dead DrG bot: not a target")
end

do
	local hooks, timers = {}, {}
	hook = { Add = function(ev, id, f) hooks[ev] = f end }
	timer = { Create = function(n, _, _, f) timers[n] = f end, Simple = function(_, f) f() end }
	FL_OBJECT = 64
	ents = { GetAll = function() return {} end }
	local function sol(f)
		local s = soldier(f)
		s.flags = 0
		function s:AddFlags(x) self.flags = bit.bor and (self.flags == x and x or self.flags + x) end
		function s:RemoveFlags(x) self.flags = 0 end
		return s
	end
	local a, b = sol("pmc"), sol("militia")
	TIF.Soldiers = { a, b }
	TIF.PlayerSides = TIF.PlayerSides or {}
	assert(loadfile(ROOT .. "tif/compat/sv_hl2npc.lua"))()
	hooks.OnEntityCreated(a)
	check(a.flags == FL_OBJECT, "new soldier: flagged so HL2 NPC vision sees him")
	local ca = a.VJ_NPC_Class
	check(ca and ca[1] == "CLASS_TIF_PMC" and ca[2] == "CLASS_PLAYER_ALLY", "player-side soldier: VJ CLASS_PLAYER_ALLY (VJ allies leave him alone)")
	hooks.OnEntityCreated(b)
	check(b.VJ_NPC_Class and b.VJ_NPC_Class[1] == "CLASS_TIF_MILITIA" and #b.VJ_NPC_Class == 1, "enemy-side soldier: only his own VJ class")
	local cmb = npc("npc_combine_s", CLASS_COMBINE)
	TIF.NPCs = { cmb }
	timers.tif_hl2npc_sync()
	check(cmb.rel[a] == D_HT and cmb.rel[b] == D_HT, "Combine told to hate both")
	b.tifSurrendered = true
	cmb.tifRelTo = nil
	timers.tif_hl2npc_sync()
	check(cmb.rel[b] == D_NU, "surrendered soldier: HL2 NPCs stop shooting him")
	check(a.HandlePerceivedRelationship == TIF.VJPerceived and a.AlliedWithPlayerAllies == true, "VJ hook set; player-side soldier allied with VJ player allies")
	local function vjn(classes)
		local e = npc("npc_vj_x", 0)
		e.IsVJBaseSNPC = true
		e.VJ_NPC_Class = classes
		return e
	end
	local reb, vcmb = vjn({ "CLASS_PLAYER_ALLY" }), vjn({ "CLASS_COMBINE" })
	check(a:HandlePerceivedRelationship(reb, 100, false) == D_LI, "VJ rebel likes the player-side soldier")
	check(a:HandlePerceivedRelationship(vcmb, 100, false) == D_HT, "VJ Combine hates the player-side soldier")
	local resets = 0
	vcmb.GetEnemy = function() return b end
	vcmb.ResetEnemy = function() resets = resets + 1 end
	check(b:HandlePerceivedRelationship(vcmb, 100, false) == D_NU and resets == 1, "surrendered soldier: VJ NPC neutral and drops him as its enemy")
	check(a:HandlePerceivedRelationship(vjn({}), 100, false) == false, "VJ NPC with no side yet: VJ decides")
	local dz, dr = drg({ "FACTION_HL2_ZOMBIES" }), drg({ "FACTION_HL2_REBELS" })
	b.tifSurrendered = nil
	TIF.NPCs = { dz, dr }
	timers.tif_hl2npc_sync()
	check(dz.ent[a][1] == D_HT and dz.ent[b][1] == D_HT and dz.ent[a][2] == TIF.DRG_PRIO, "DrG zombie told to hate both, above DrG's default priority")
	check(dr.ent[a][1] == D_LI and dr.ent[b][1] == D_HT, "DrG rebel likes the PMC, hates the militia")
	b.tifSurrendered = true
	timers.tif_hl2npc_sync()
	check(dz.ent[b][1] == D_NU, "surrendered soldier: DrG bots leave him")
	dz._DrGBaseRelationshipDefiners = { entity = { [b] = { disp = D_NU, prio = 10 } } }
	b.flags = 0
	hooks.EntityRemoved(b)
	check(b.flags == FL_OBJECT, "a soldier being removed gets the flag back, so Source drops him from its sight list")
	check(dz.tifRelTo[b] == nil and dr.tifRelTo[b] == nil and dz._DrGBaseRelationshipDefiners.entity[b] == nil
		and dz.tifRelTo[a] ~= nil, "removed soldier: dropped from every NPC's records, others kept")
	cv.tif_hl2_npcs = "0"
	cbs.tif_hl2_npcs(nil, "1", "0")
	check(a.flags == 0 and a.VJ_NPC_Class == nil and a.HandlePerceivedRelationship == nil, "tif_hl2_npcs 0: flag, VJ class and VJ hook removed")
	check(dz.ent[a][1] == D_NU and dz.ent[a][2] == 1 and dz.tifRelTo == nil, "tif_hl2_npcs 0: DrG bots back to their own relationships")
end

local soldierSrc = io.open(ROOT .. "entities/tif_soldier.lua"):read("*a")
check(soldierSrc:find("\tself:SetModel(host)\n\tself:AddFlags(FL_OBJECT)\n", 1, true) ~= nil,
	"soldiers have FL_OBJECT during their own spawn (Source registers sight objects only at spawn)")
print(string.format("passed %d, failed %d", pass, fail))
