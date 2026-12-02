AddCSLuaFile()
AddCSLuaFile("tif_gunbake/sh_roster.lua")
AddCSLuaFile("tif_gunbake/cl_export.lua")
include("tif_gunbake/sh_roster.lua")
if SERVER then
	include("tif_gunbake/sv_run.lua")
else
	include("tif_gunbake/cl_export.lua")
end
