import glob, os, re, shutil, subprocess, sys, json
from lupa.luajit21 import LuaRuntime

ADDONS = r"K:\SteamLibrary\steamapps\common\GarrysMod\garrysmod\addons"
TIF = os.path.join(ADDONS, "tactical_infantry_framework")
DRY = "--dry" in sys.argv
FF = sorted(glob.glob(os.path.join(os.environ.get("LOCALAPPDATA", ""), "Medal", "recorder-*", "ffmpeg7.exe")))
FF = FF[-1] if FF else "ffmpeg"
MW_DIRS = [d for d in glob.glob(os.path.join(ADDONS, "*")) if os.path.isdir(d) and re.match(r"(modern_|mw_base_|black_ops_)", os.path.basename(d))]

need = set()
for f in glob.glob(os.path.join(TIF, "lua", "tif", "gta", "weapons", "weapon_tifmw_*.lua")):
    t = open(f, encoding="utf-8").read()
    m = re.search(r"SWEP\.TIFDef\.mw = (\{.*\})\s*$", t, re.M)
    if not m:
        continue
    need.update(re.findall(r'"([^"]+)"', m.group(1)))
need.discard("")
print(len(need), "sound names used by TIF's guns")

L =LuaRuntime(unpack_returned_tuples=True)
L.execute("""
CHAN_AUTO, CHAN_WEAPON, CHAN_VOICE, CHAN_ITEM, CHAN_BODY, CHAN_STREAM, CHAN_STATIC, CHAN_VOICE2, CHAN_VOICE_BASE = 0,1,2,3,4,5,6,7,8
CHAN_USER_BASE, CHAN_REPLACE = 136, -1
CHAN_ATMO, CHAN_REFLECTION, CHAN_CASINGS, CHAN_TRIGGER, CHAN_MINIGUNFIRE, CHAN_MAGAZINEDROP, CHAN_WPNFOLEY = 137, 138, 139, 140, 141, 142, 143
AddCSLuaFile, include = function() end, function() end
SERVER, CLIENT = true, true
SNDLVL_NONE, SNDLVL_NORM, SNDLVL_GUNFIRE = 0, 75, 140
for i = 20, 180, 5 do _G["SNDLVL_" .. i .. "dB"] = i end
SNDLVL_TALKING, SNDLVL_STATIC, SNDLVL_IDLE = 60, 66, 70
PITCH_NORM, PITCH_LOW, PITCH_HIGH = 100, 95, 120
DEFS = {}
local src = ""
sound = { Add = function(t) if type(t) == "table" and t.name then DEFS[t.name] = DEFS[t.name] or { def = t, src = src } end end,
          GetProperties = function() return nil end, Play = function() end }
function Sound(s) return s end
function SetSrc(s) src = s end
""")
setsrc = L.globals().SetSrc
runner = L.eval("function(code, name) local f, e = loadstring(code, name) if not f then return e end local ok, err = pcall(f) return ok and 'ok' or tostring(err) end")
nfiles, nerr = 0, 0
for d in MW_DIRS:
    for f in glob.glob(os.path.join(d, "lua", "**", "*.lua"), recursive=True):
        t = open(f, encoding="utf-8", errors="replace").read()
        if "sound.Add" not in t:
            continue
        nfiles += 1
        setsrc(os.path.basename(d))
        r = runner(t, os.path.basename(f))
        if r != "ok":
            nerr += 1
            if '--why' in sys.argv and nerr <= 12: print('  ERR', os.path.relpath(f, ADDONS)[:90], r[:120])
DEFS = L.globals().DEFS
print(nfiles, "MW Lua files with sound.Add,", nerr, "with errors (partial),", len(list(DEFS.keys())), "definitions")

def tolist(v):
    if v is None:
        return None
    if isinstance(v, (str, int, float)):
        return v
    keys = list(v.keys())
    if keys and all(isinstance(k, int) for k in keys):
        return [tolist(v[k]) for k in sorted(keys)]
    return {k: tolist(v[k]) for k in keys}

found, missing = {}, []
for n in sorted(need):
    e = DEFS[n]
    if e is None:
        missing.append(n)
        continue
    found[n] = {"def": tolist(e["def"]), "src": e["src"]}
print(len(found), "found,", len(missing), "missing:", missing[:20])
if "--miss" in sys.argv:
    import collections
    g = collections.Counter(re.sub(r"[._](\w+)$", "", m) for m in missing)
    print(g.most_common(40))
    print([m for m in missing if m.startswith(("ps", "wfoly"))][:30])
    for w in glob.glob(os.path.join(TIF, "lua", "tif", "gta", "weapons", "weapon_tifmw_*.lua")):
        t = open(w, encoding="utf-8").read()
        if any(m in t for m in missing): print("  uses missing:", os.path.basename(w))

def clean(p):
    return re.sub(r"^[\^\)\(\*\#\@\>\<\!\?\&\~\$\%\]\[\}\{]+", "", p).replace("\\", "/")
files = {}
for n, e in found.items():
    s = e["def"].get("sound")
    for p in (s if isinstance(s, list) else [s]):
        if isinstance(p, str):
            files[clean(p)] = e["src"]
have, lost, size = {}, [], 0
for rel in sorted(files):
    hit = None
    for d in [os.path.join(ADDONS, files[rel])] + MW_DIRS:
        q = os.path.join(d, "sound", rel)
        if os.path.exists(q):
            hit = q
            break
    if hit:
        have[rel] = hit
        size += os.path.getsize(hit)
    else:
        lost.append(rel)
print(len(have), "sound files,", "%.1f MB" % (size / 1048576), "|", len(lost), "not found:", lost[:10])

if DRY:
    sys.exit(0)

def packed(rel):
    return rel[:-4] + ".ogg" if rel.lower().endswith(".wav") else rel

for rel, q in have.items():
    dst = os.path.join(TIF, "sound", packed(rel))
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if dst.endswith(".ogg") and q.lower().endswith(".wav"):
        if not os.path.exists(dst) or os.path.getmtime(dst) < os.path.getmtime(q):
            subprocess.run([FF, "-nostdin", "-hide_banner", "-loglevel", "error", "-y", "-i", q, "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    else:
        shutil.copy2(q, dst)

def topack(v):
    if isinstance(v, str):
        c = clean(v)
        return v[:len(v) - len(c)] + packed(c) if c in have else v
    if isinstance(v, list):
        return [topack(x) for x in v]
    return v

def lua(v):
    if isinstance(v, str):
        return '"' + v.replace("\\", "/").replace('"', '\\"') + '"'
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, list):
        return "{ " + ", ".join(lua(x) for x in v) + " }"
    if isinstance(v, dict):
        return "{ " + ", ".join(f"{k} = {lua(x)}" for k, x in sorted(v.items())) + " }"
    return "nil"

dst = os.path.join(TIF, "lua", "tif", "config", "sh_mwsounds.lua")
rows = {}
if os.path.exists(dst):
    for line in open(dst, encoding="utf-8"):
        m = re.match(r'^\t\["([^"]+)"\] = ', line)
        if m:
            rows[m.group(1)] = line.rstrip("\n")
for n in sorted(found):
    d = dict(found[n]["def"])
    d.pop("name", None)
    if "sound" in d:
        d["sound"] = topack(d["sound"])
    rows[n] = f"\t[{lua(n)}] = {lua(d)},"
out = ["local defs = {"] + [rows[n] for n in sorted(rows)]
out +=["}", "", "for name, d in pairs(defs) do",
        "\tif not sound.GetProperties(name) then",
        "\t\td.name = name",
        "\t\tsound.Add(d)",
        "\tend", "end", ""]
with open(dst, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(out))
print("wrote", dst, len(rows), "definitions; packed", len(have), "files")




