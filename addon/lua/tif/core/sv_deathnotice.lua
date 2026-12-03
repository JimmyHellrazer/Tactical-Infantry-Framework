util.AddNetworkString("tif_death_names")

local function feed_name(ent)
	if not IsValid(ent) then return "" end

	local class = ent:GetClass()
	if class == "tif_civilian" then return "Civilian" end
	if class ~= "tif_soldier" then return "" end

	return TIF.FactionUnitName(TIF.Factions[ent:GetTIFFaction()]) or ""
end

local function send(victim, attacker)
	local v, a = feed_name(victim), feed_name(attacker)
	if v == "" and a == "" then return end

	net.Start("tif_death_names")
	net.WriteString(v)
	net.WriteString(a)
	net.Broadcast()
end

hook.Add("OnNPCKilled", "tif_death_names", function(victim, attacker)
	send(victim, attacker)
end)

hook.Add("PlayerDeath", "tif_death_names", function(ply, inflictor, attacker)
	if IsValid(attacker) and attacker:IsVehicle() and IsValid(attacker:GetDriver()) then
		attacker = attacker:GetDriver()
	end

	send(nil, attacker)
end)
