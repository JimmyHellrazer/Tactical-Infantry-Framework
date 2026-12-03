import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
GUNS_JSON = os.path.join(HERE, "guns.json")
GUNS_LUA = os.path.join(HERE, "..", "..", "addon", "lua", "tif", "rig", "weapons", "sh_guns.lua")

LOOP = """local AT4_SOUNDS = { { "TIF_AT4.Fire", CHAN_WEAPON, 1, 140, { 97, 103 }, "shot", 4 },
	{ "TIF_AT4.TailOut", CHAN_AUTO, 0.9, 150, { 98, 102 }, "tail", 3 },
	{ "TIF_AT4.TailIn", CHAN_AUTO, 0.9, 120, { 98, 102 }, "tail_in", 3 } }

for _, s in ipairs(AT4_SOUNDS) do
	local files = {}
	for i = 1, s[7] do
		files[i] = string.format("tif/at4/%s_%02d.ogg", s[6], i)
	end

	sound.Add({ name = s[1], channel = s[2], volume = s[3], level = s[4], pitch = s[5], sound = files })
end

local BASES = TIF.Rig.WeaponBases

for _, g in ipairs(GUNS) do
	local SWEP = table.Copy(BASES[g.base])
	SWEP.ClassName = "weapon_tifmw_" .. g.id
	SWEP.PrintName = g.name
	SWEP.Category = "TIF MW guns"
	SWEP.WorldModel = "models/tif_guns/" .. g.id .. ".mdl"
	SWEP.Primary = { ClipSize = g.clip, DefaultClip = g.clip, Automatic = g.auto, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
	SWEP.MWA_Suppressed = g.suppressed

	local def = SWEP.TIFDef
	def.rate, def.auto, def.reload_time, def.mag, def.mw = g.rate, g.auto, g.reload, nil, g.mw
	for k, v in pairs(g.def or {}) do
		def[k] = v
	end

	SWEP.TIFBaked = { id = g.id, swep = g.swep, tiers = g.tiers, hold = g.hold }
	TIF.Rig.RegisterWeaponDef(SWEP)
end
"""

ORDER = ["id", "base", "name", "clip", "auto", "rate", "reload", "swep", "tiers", "suppressed", "def", "mw", "hold"]


def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return ("%.10g" % v)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, list):
        return "{ " + ", ".join(lua(x) for x in v) + " }"
    if isinstance(v, dict):
        return "{ " + ", ".join(("%s = %s" % (k, lua(x)) if k.isidentifier() else '["%s"] = %s' % (k, lua(x))) for k, x in v.items()) + " }"
    raise TypeError(type(v))


def load():
    with open(GUNS_JSON, encoding="utf-8") as f:
        return json.load(f)


def save(guns):
    guns = sorted(guns, key=lambda g: g["id"])
    with open(GUNS_JSON, "w", encoding="utf-8", newline="\n") as f:
        f.write("[\n" + ",\n".join(json.dumps(g, sort_keys=True) for g in guns) + "\n]\n")
    rows = []
    for g in guns:
        head = ", ".join("%s = %s" % (k, lua(g[k])) for k in ORDER[:10] if k in g)
        tail = "".join(",\n\t\t%s = %s" % (k, lua(g[k])) for k in ORDER[10:] if k in g)
        rows.append("\t{ " + head + tail + " },")
    text = "local GUNS = {\n" + "\n".join(rows) + "\n}\n\n" + LOOP
    with open(GUNS_LUA, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    return GUNS_LUA


def upsert(entry):
    guns = [g for g in load() if g["id"] != entry["id"]] if os.path.exists(GUNS_JSON) else []
    guns.append(entry)
    return save(guns)
