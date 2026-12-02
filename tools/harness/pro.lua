local pass, fail = 0, 0
local function check(c, what) if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end end
FCVAR_ARCHIVE, FCVAR_NOTIFY = 1, 2
local on = "1"
function CreateConVar() return { GetBool = function() return on ~= "0" end } end
TIF = {
	Factions = {
		usmc = { name = "US Marines" },
		russians = { name = "Russians", proChance = 0.5 },
		insurgents = { name = "Insurgents", style = "guerrilla" },
		rebels = { name = "Rebels", style = "guerrilla" },
		pmc = { name = "PMC", pro = false },
	},
	FactionCanon = function(id) return id == "militia" and "insurgents" or id end,
}
assert(loadfile(ROOT .. "tif/tactics/sv_pro.lua"))()
local P = TIF.Pro

local function soldier(fac, arch)
	local s = { fac = fac, tifArchId = arch or "rifleman", tifArch = {}, nw = {} }
	function s:GetTIFFaction() return self.fac end
	function s:SetNW2Bool(k, v) self.nw[k] = v end
	return s
end

check(P.Roll(soldier("usmc", "leader")) == true, "a Marine squad leader is always professional")
check(P.Roll(soldier("insurgents", "leader")) == false and P.Roll(soldier("militia", "leader")) == false, "never insurgents, leaders included")
check(P.Roll(soldier("rebels", "leader")) == false, "never a guerrilla-style faction")
check(P.Roll(soldier("pmc", "leader")) == false, "a faction can opt out (pro = false)")
local g = soldier("usmc", "leader")
g.tifGuerrilla = true
check(not P.Roll(g), "never a guerrilla soldier")
local b = soldier("usmc", "rifleman")
b.tifArch = { bomber = true }
check(not P.Roll(b), "never a bomber")

math.randomseed(7)
local n, N = 0, 4000
for _ = 1, N do if P.Roll(soldier("usmc")) then n = n + 1 end end
check(n > N * 0.08 and n < N * 0.16, "riflemen: slightly rare (" .. string.format("%.1f%%", n / N * 100) .. ", about 12%)")
local r = 0
for _ = 1, N do if P.Roll(soldier("russians")) then r = r + 1 end end
check(r > N * 0.44 and r < N * 0.56, "a faction can set its own share (proChance)")

local s = soldier("usmc")
P.Set(s, true)
check(s.tifPro and s.nw.tif_pro == true and s.tifMoraleScale == P.MORALE, "set: flagged, networked, steadier morale")
local s2 = soldier("usmc")
s2.tifMoraleScale = 0.4
P.Set(s2, true)
check(s2.tifMoraleScale == 0.4, "a morale scale set by something else (survival) is kept")
local l = soldier("usmc")
P.Lead(l)
check(l.tifPro, "a soldier who becomes squad leader turns professional")
local il = soldier("insurgents")
P.Lead(il)
check(not il.tifPro, "not an insurgent squad leader")

on = "0"
check(P.Roll(soldier("usmc", "leader")) == false, "tif_professional 0: off")
local l2 = soldier("usmc")
P.Lead(l2)
check(not l2.tifPro, "and no promotions")
on = "1"

local soldierSrc = io.open(ROOT .. "entities/tif_soldier.lua"):read("*a")
check(soldierSrc:find("self.tifPro = TIF.Pro and TIF.Pro.Roll(self) or false", 1, true) ~= nil, "rolled at spawn")
local sq = io.open(ROOT .. "tif/squad/sv_squad.lua"):read("*a")
check(sq:find("TIF.Pro.Lead(leader)", 1, true) ~= nil, "every new squad leader is offered it")
local save = io.open(ROOT .. "tif/core/sv_save.lua"):read("*a")
check(save:find("pro = ent.tifPro == true or nil", 1, true) and save:find("ent.tifPro = rec.pro == true", 1, true), "kept in saves")
local cov = io.open(ROOT .. "tif/tactics/sv_cover_mw.lua"):read("*a")
check(cov:find("supp > (npc.tifPro and MW.PRO_BLIND_SUPP or 0.55)", 1, true) and cov:find("MW.PRO_BLIND_SUPP = 0.8", 1, true), "inverse guerrilla: they only blind fire when badly pinned")
print(string.format("passed %d, failed %d", pass, fail))
