language.Add("tif_soldier", "Soldier")
language.Add("tif_civilian", "Civilian")

local TIF_CLASSES = { ["#tif_soldier"] = true, ["#tif_civilian"] = true }
local MAX_AGE = 2
local pending = {}

net.Receive("tif_death_names", function()
	pending[#pending + 1] = { victim = net.ReadString(), attacker = net.ReadString(), t = RealTime() }
end)

local function take()
	while pending[1] and RealTime() - pending[1].t > MAX_AGE do
		table.remove(pending, 1)
	end

	return table.remove(pending, 1)
end

local function wrap()
	local gm = GAMEMODE
	if not gm or gm.TIFDeathNames or not gm.AddDeathNotice then return end

	gm.TIFDeathNames = true
	local original = gm.AddDeathNotice

	gm.AddDeathNotice = function(self, attacker, attackerTeam, inflictor, victim, victimTeam, ...)
		if TIF_CLASSES[victim] or TIF_CLASSES[attacker] then
			local names = take()

			if names then
				if TIF_CLASSES[victim] and names.victim ~= "" then victim = names.victim end
				if TIF_CLASSES[attacker] and names.attacker ~= "" then attacker = names.attacker end
			end
		end

		return original(self, attacker, attackerTeam, inflictor, victim, victimTeam, ...)
	end
end

hook.Add("InitPostEntity", "tif_death_names", wrap)
wrap()
