local TIF = TIF
TIF.Teamkill = TIF.Teamkill or {}
local TK = TIF.Teamkill
TIF.Orders = TIF.Orders or {}
local Orders = TIF.Orders

local function recent(ply, now)
	local kills = ply.tifTeamkills or {}
	local keep = TK.cvForgive:GetFloat()

	for i = #kills, 1, -1 do
		if now - kills[i] > keep then
			table.remove(kills, i)
		end
	end

	ply.tifTeamkills = kills
	return kills
end

local function nearest_ally(victim, ply)
	local best, bestD
	for _, s in ipairs(TIF.Soldiers) do
		if IsValid(s) and s ~= victim and not s.tifDead and s:GetTIFFaction() == victim:GetTIFFaction() then
			local d = s:GetPos():DistToSqr(ply:GetPos())
			if not bestD or d < bestD then
				best, bestD = s, d
			end
		end
	end

	return best
end

function TK.Turn(ply)
	if ply.tifRenegade then return end

	ply.tifRenegade = { prev = ply:GetNW2String("tif_faction", "") }
	ply:SetNW2String("tif_faction", TK.FACTION)
	TIF.ClearRelationCache()
	Orders.Tell(ply, "Too many friendly kills: your allies are hostile until you die")
	TIF.Log(ply:Nick(), " turned renegade after friendly kills")
end

function TK.Restore(ply)
	local r = ply.tifRenegade
	ply.tifTeamkills = nil
	if not r then return end

	ply.tifRenegade = nil
	ply:SetNW2String("tif_faction", r.prev)
	TIF.ClearRelationCache()
end

hook.Add("TIF_SoldierKilled", "tif_teamkill", function(victim, attacker)
	if not (IsValid(victim) and IsValid(attacker) and attacker:IsPlayer()) or attacker.tifRenegade then return end
	if TIF.Relation(victim, attacker) ~= TIF.REL_ALLY then return end

	local limit = TK.cvLimit:GetInt()
	if limit <= 0 then return end

	local now = CurTime()
	local kills = recent(attacker, now)
	kills[#kills + 1] = now

	local witness = nearest_ally(victim, attacker)
	if witness then
		TIF.Say(witness, "friendly_fire", 1)
	end

	if #kills >= limit then
		TK.Turn(attacker)
	else
		Orders.Tell(attacker, "Friendly kill " .. #kills .. "/" .. limit)
	end
end)

hook.Add("PlayerSpawn", "tif_teamkill", TK.Restore)
hook.Add("PlayerDisconnected", "tif_teamkill", TK.Restore)
