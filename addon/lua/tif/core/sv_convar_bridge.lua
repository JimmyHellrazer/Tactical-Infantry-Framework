local TIF = TIF

util.AddNetworkString("tif_set_convar")

local function allowed(name)
	if not isstring(name) or not string.StartWith(name, "tif_") then return nil end

	local cv = GetConVar(name)
	return cv and cv:IsFlagSet(FCVAR_REPLICATED) and not cv:IsFlagSet(FCVAR_PROTECTED) and cv or nil
end

net.Receive("tif_set_convar", function(_, ply)
	local name = net.ReadString()
	local value = net.ReadString()

	if not TIF.CanUseDev(ply) then
		if IsValid(ply) then
			ply:ChatPrint("[TIF] Only superadmins can change server settings")
		end

		return
	end

	if #name > 64 or #value > 128 or not allowed(name) then return end

	RunConsoleCommand(name, value)
end)
