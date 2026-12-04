local TIF = TIF
TIF.Difficulty = TIF.Difficulty or {}
local D = TIF.Difficulty

D.LEVELS = {
	{ name = "Recruit", accuracy = 0.6, reaction = 1.8, detect = 0.6, replan = 2.2, tactics = 0.25, dodge = 0, dodgeRange = 0.6 },
	{ name = "Regular", accuracy = 0.8, reaction = 1.35, detect = 0.8, replan = 1.5, tactics = 0.6, dodge = 0.4, dodgeRange = 0.8 },
	{ name = "Veteran", accuracy = 1, reaction = 1, detect = 1, replan = 1, tactics = 1, dodge = 1, dodgeRange = 1 },
	{ name = "Elite", accuracy = 1.2, reaction = 0.75, detect = 1.2, replan = 0.75, tactics = 1, dodge = 1, dodgeRange = 1.3 },
}
D.DEFAULT = 3
D.CACHE = 2
D.ROLL_TIME = 10

local cvEnemy = GetConVar("tif_difficulty")
local cvAllies = GetConVar("tif_difficulty_allies")

local function clamp_level(n)
	n = math.floor(tonumber(n) or D.DEFAULT)
	if n < 1 or n > #D.LEVELS then return D.DEFAULT end
	return n
end

local function compute(ent)
	local enemy = clamp_level(cvEnemy:GetInt())
	local allies = cvAllies:GetInt()
	if allies <= 0 then return enemy end

	local friendly = TIF.FactionRelation(TIF.FactionOf(ent), TIF.PlayerFaction()) == TIF.REL_ALLY
	return friendly and clamp_level(allies) or enemy
end

function D.Level(ent)
	if not IsValid(ent) then return clamp_level(cvEnemy:GetInt()) end

	local now = CurTime()
	if (ent.tifDiffAt or 0) < now then
		ent.tifDiffLevel, ent.tifDiffAt = compute(ent), now + D.CACHE
	end

	return ent.tifDiffLevel
end

function D.Of(ent)
	return D.LEVELS[D.Level(ent)]
end

function D.Get(ent, key)
	return D.Of(ent)[key] or 1
end

function D.Chance(holder, ent, key, now, window, slot)
	return D.Roll(holder, slot or key, D.Get(ent, key), now, window)
end

function D.Roll(holder, slot, p, now, window)
	if p >= 1 then return true end
	if p <= 0 then return false end

	local rolls = holder.tifDiffRolls
	if not rolls then
		rolls = {}
		holder.tifDiffRolls = rolls
	end

	local r = rolls[slot]
	if not r or r.untilT < now then
		r = r or {}
		r.ok, r.untilT = math.random() < p, now + (window or D.ROLL_TIME)
		rolls[slot] = r
	end

	return r.ok
end
