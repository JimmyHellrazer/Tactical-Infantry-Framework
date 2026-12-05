local TIF = TIF
TIF.Style = TIF.Style or {}
local ST = TIF.Style

ST.PROFILES = {
	tactical = {
		goalOff = {},
		evadeHp = 1,
		selfFlank = true,
		replan = 1,
		commit = 1,
		hysteresis = 1,
		shift = 1,
		tactics = { push = 1, flush = 1, flank = 1, advance = 1, stalemate = 1, withdraw = 1 },
	},
	classic = {
		goalOff = { Dodge = true },
		evadeHp = 0.8,
		selfFlank = false,
		replan = 1.6,
		commit = 2.5,
		hysteresis = 2,
		shift = 2,
		tactics = { push = 1, flush = 0.5, flank = 0.25, advance = 1, stalemate = 1, withdraw = 0.35 },
	},
}

local cv = GetConVar("tif_combat_style")

function ST.Profile()
	return ST.PROFILES[cv:GetString()] or ST.PROFILES.tactical
end

function ST.Get(key)
	local v = ST.Profile()[key]
	if v == nil then v = ST.PROFILES.tactical[key] end
	return v
end

function ST.GoalOff(name)
	return ST.Profile().goalOff[name] == true
end

function ST.Tactic(name)
	return ST.Profile().tactics[name] or 1
end
