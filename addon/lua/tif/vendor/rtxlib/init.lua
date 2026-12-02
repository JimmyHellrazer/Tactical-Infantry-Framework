local VERSION = 12

local FILES = { "math", "ease", "spring", "curve", "random", "ds", "signal", "trove", "spatial", "geom", "quat", "matrix", "bone", "anim", "ik", "net", "buf", "mdl", "task", "bench", "layout", "goap" }
local MODULES = { "math", "ease", "spring", "curve", "random", "ds", "signal", "trove", "spatial", "geom", "quat", "bone", "anim", "ik", "net", "buf", "mdl", "task", "bench", "layout", "goap" }

if SERVER then
    for _, name in ipairs(FILES) do AddCSLuaFile(name .. ".lua") end
end

if rtxlib and (rtxlib.VERSION or 0) >= VERSION then return end

rtxlib = { VERSION = VERSION }
for _, name in ipairs(MODULES) do rtxlib[name] = {} end

for _, name in ipairs(FILES) do include(name .. ".lua") end
