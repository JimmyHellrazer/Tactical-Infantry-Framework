TIF = TIF or {}
TIF.Version = "0.38.114"
TIF.Root = "tif/"

TIF.Dev = file.Exists("tif_dev/sh_init.lua", "LUA")

local FIRST = { "vendor/rtxlib/init.lua", "sh_core.lua", "core/sh_log.lua", "rig/sh_init.lua" }
local OWN_LOADER = { vendor = true, rig = true }
local REALM = { sh_ = 1, sv_ = 2, cl_ = 3 }

local function realm(path)
	return REALM[string.sub(string.match(path, "[^/]+$"), 1, 3)]
end

local function load_file(path)
	local r = realm(path) or 1

	if r == 2 then
		if SERVER then
			include(path)
		end
	elseif r == 3 then
		if SERVER then
			AddCSLuaFile(path)
		else
			include(path)
		end
	else
		if SERVER then
			AddCSLuaFile(path)
		end

		include(path)
	end
end

local function scan(dir, out)
	local files, dirs = file.Find(TIF.Root .. dir .. "*", "LUA")

	for _, f in ipairs(files) do
		if realm(f) then
			out[#out + 1] = dir .. f
		end
	end

	for _, d in ipairs(dirs) do
		if not OWN_LOADER[dir .. d] then
			scan(dir .. d .. "/", out)
		end
	end

	return out
end

local first = {}
for _, rel in ipairs(FIRST) do
	first[rel] = true
	load_file(TIF.Root .. rel)
end

local rest = {}
for _, rel in ipairs(scan("", {})) do
	if not first[rel] then
		rest[#rest + 1] = rel
	end
end

table.sort(rest, function(a, b)
	local ra, rb = realm(a), realm(b)
	if ra ~= rb then return ra < rb end

	return a < b
end)

for _, rel in ipairs(rest) do
	load_file(TIF.Root .. rel)
end

if TIF.Dev then
	if SERVER then
		AddCSLuaFile("tif_dev/sh_init.lua")
	end

	include("tif_dev/sh_init.lua")
end

MsgN("[TIF] v", TIF.Version, " loaded (", SERVER and "server" or "client", ", ", #FIRST + #rest, " files)")
