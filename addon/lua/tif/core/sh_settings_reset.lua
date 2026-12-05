local TIF = TIF
TIF.SettingsReset = TIF.SettingsReset or {}
local SR = TIF.SettingsReset

SR.VERSION = 1
SR.KEEP = { tif_player_faction = true, tif_cl_key_squad = true, tif_cl_key_ping = true }
SR.KEEP_PREFIX = { "tif_cl_key_", "tif_debug_", "tif_logfile" }

local stamp = SERVER and TIF.ConVar("tif_settings_stamp", "0", FCVAR_ARCHIVE, "Settings version this server was last reset for")
	or TIF.ClientConVar("tif_cl_settings_stamp", "0", true, false, "Settings version this client was last reset for")
local stampName = SERVER and "tif_settings_stamp" or "tif_cl_settings_stamp"

local function kept(name)
	if SR.KEEP[name] or name == stampName then return true end

	for _, prefix in ipairs(SR.KEEP_PREFIX) do
		if string.sub(name, 1, #prefix) == prefix then return true end
	end

	return false
end

function SR.Run()
	local changed = 0
	for name, info in pairs(TIF.ConVars) do
		local cv = info.client == CLIENT and not kept(name) and GetConVar(name)
		if cv and cv:GetString() ~= cv:GetDefault() then
			RunConsoleCommand(name, cv:GetDefault())
			changed = changed + 1
		end
	end

	RunConsoleCommand(stampName, tostring(SR.VERSION))
	return changed
end

local function check()
	if stamp:GetInt() >= SR.VERSION then return end

	local changed = SR.Run()
	if changed == 0 then return end

	TIF.Log("this update reset ", changed, SERVER and " server" or " client", " settings to their defaults (keys, players' side and custom factions are kept)")
	if CLIENT then
		chat.AddText(Color(120, 200, 255), "[TIF] ", color_white, "This update reset ", tostring(changed),
			" of your Tactical Infantry settings to their defaults. Keys and custom factions were kept.")
	end
end

hook.Add("InitPostEntity", "tif_settings_reset", function()
	timer.Simple(CLIENT and 5 or 0, check)
end)
