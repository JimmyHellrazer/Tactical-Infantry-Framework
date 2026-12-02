local FILES = {
	"sv_debug.lua", "cl_debug.lua", "cl_stick.lua",
	"sv_commands.lua",
	"sv_bench.lua", "cl_bench.lua",
	"cl_base.lua", "cl_cqb.lua",
	"sv_vehicle_commands.lua", "cl_vehicle.lua",
	"sv_heli.lua", "sv_deaths.lua", "sv_voice_test.lua",
	"sv_mw_view.lua",
}

for _, f in ipairs(FILES) do
	local path = "tif_dev/" .. f
	local prefix = string.sub(f, 1, 3)
	if prefix == "sv_" then
		if SERVER then include(path) end
	elseif prefix == "cl_" then
		if SERVER then AddCSLuaFile(path) else include(path) end
	else
		if SERVER then AddCSLuaFile(path) end
		include(path)
	end
end

MsgN("[TIF] dev tools loaded (", SERVER and "server" or "client", ")")
