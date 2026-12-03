jit.off(true, true)
TIF.Rig = TIF.Rig or {}
local Rig = TIF.Rig

local math_floor, math_sqrt, math_max = math.floor, math.sqrt, math.max
local string_lower = string.lower

Rig.Packs = Rig.Packs or {}
Rig.PackMeta = Rig.PackMeta or {}
Rig.PackSets = Rig.PackSets or {}
Rig.Characters = Rig.Characters or {}
Rig.ByModel = Rig.ByModel or {}
Rig.Weapons = Rig.Weapons or {}
Rig.PMS = Rig.PMS or {}

local function curve_at(clip, frame, axis)
	local c = clip.curve
	local n = #c / 3
	if n == 0 then return 0 end

	local fi = frame / 3
	if fi <= 0 then return c[axis] end
	if fi >= n - 1 then return c[(n - 1) * 3 + axis] end

	local i = math_floor(fi)
	local a = c[i * 3 + axis]
	return a + (c[i * 3 + 3 + axis] - a) * (fi - i)
end

Rig.ClipCurve = curve_at

local function dedupe_wrap(plants, frames)
	if #plants >= 2 and plants[1] == 0 and frames - 1 - plants[#plants] < (plants[2] - plants[1]) * 0.5 then
		local out = {}
		for i = 2, #plants do
			out[i - 1] = plants[i]
		end

		return out
	end

	return plants
end

local function heel_plants(clip)
	local tags = clip.tags
	if not tags then return nil end

	local l, r = {}, {}
	for _, t in ipairs(tags) do
		local a = t[4]
		if t[1] == "Foot" and istable(a) and a.Heel == true then
			local f = math_floor(t[2] * (clip.frames - 1) + 0.5)
			if a.Right == true then
				r[#r + 1] = f
			else
				l[#l + 1] = f
			end
		end
	end

	if #l == 0 or #r == 0 then return nil end

	table.sort(l)
	table.sort(r)
	return l, r
end

local function by_frame(a, b)
	return a[1] < b[1]
end

local function build_phase(clip)
	local tl, tr = heel_plants(clip)
	local lp, rp = tl or clip.lplant or {}, tr or clip.rplant or {}

	if clip.loop then
		lp, rp = dedupe_wrap(lp, clip.frames), dedupe_wrap(rp, clip.frames)
	end

	local events = {}
	for _, f in ipairs(lp) do
		events[#events + 1] = { f, false }
	end

	for _, f in ipairs(rp) do
		events[#events + 1] = { f, true }
	end

	table.sort(events, by_frame)

	local pts, phase = {}, nil
	for i, e in ipairs(events) do
		if not phase then
			phase = e[2] and 0.5 or 0
		else
			phase = phase + (events[i - 1][2] ~= e[2] and 0.5 or 1)
		end

		pts[i] = { e[1], phase }
	end

	clip.strides = nil

	if clip.loop and #lp >= 1 then
		local strides = #lp
		clip.strides = strides
		local period, n, wrapped = clip.frames - 1, #pts, {}

		for i = 1, n do
			local p = pts[i]
			wrapped[i] = { p[1] - period, p[2] - strides }
			wrapped[n + i] = p
			wrapped[2 * n + i] = { p[1] + period, p[2] + strides }
		end

		pts = wrapped
	end

	clip.phase_pts = pts
	clip.phase_base = clip.strides and pts[#pts / 3 + 1][2] or (pts[1] and pts[1][2] or 0)
	clip.stride_rate = clip.strides and clip.strides / math_max(0.01, clip.dur) or nil
	clip.phase_rate = clip.stride_rate or 1 / math_max(0.1, clip.dur)
end

function Rig.ClipFrameForPhase(clip, phase)
	local pts, strides = clip.phase_pts, clip.strides
	if not strides or not pts or #pts < 2 then
		return (phase % 1) * (clip.frames - 1)
	end

	local base = clip.phase_base
	local p = base + ((phase - base) % strides)

	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		if p <= b[2] then
			return (a[1] + (b[1] - a[1]) * (p - a[2]) / math_max(1e-6, b[2] - a[2])) % (clip.frames - 1)
		end
	end

	return 0
end

local function derive(clip, name, pack)
	clip.name, clip.pack = name, pack
	clip.move = clip.move or { 0, 0, 0 }
	clip.curve = clip.curve or {}
	clip.travel = math.deg(math.atan2(clip.move[2], clip.move[1]))
	clip.dist = math_sqrt(clip.move[1] ^ 2 + clip.move[2] ^ 2)
	build_phase(clip)
end

local function build_set(key, packs)
	local merged = {}
	for i = #packs, 1, -1 do
		local clips = Rig.Packs[packs[i]]
		if clips and key ~= packs[i] then
			for name, clip in pairs(clips) do
				merged[name] = clip
			end
		end
	end

	Rig.Packs[key] = merged
end

function Rig.ClipSet(packs)
	if #packs == 1 then return packs[1] end

	local key = table.concat(packs, "+")
	Rig.PackSets[key] = packs
	build_set(key, packs)
	return key
end

function Rig.RegisterClips(pack, clips, meta)
	if not isstring(pack) or not istable(clips) then
		ErrorNoHalt("[TIF] RegisterClips: needs a pack name and a table of clips\n")
		return
	end

	for name, clip in pairs(clips) do
		derive(clip, name, pack)
	end

	Rig.Packs[pack] = clips
	Rig.PackMeta[pack] = istable(meta) and meta or nil

	for key, packs in pairs(Rig.PackSets) do
		for _, p in ipairs(packs) do
			if p == pack then
				build_set(key, packs)
				break
			end
		end
	end

	return clips
end

function Rig.RegisterCharacter(id, def)
	if not isstring(id) or id == "" then
		ErrorNoHalt("[TIF] RegisterCharacter: the id must be a non-empty string\n")
		return
	end

	if not istable(def) or not isstring(def.model) then
		ErrorNoHalt("[TIF] RegisterCharacter(" .. id .. "): the definition needs a model path\n")
		return
	end

	local char = table.Copy(def)
	char.id = id
	char.name = char.name or id
	char.model = string_lower((string.gsub(char.model, "\\", "/")))
	char.ownPack = char.ownPack or char.clips or id
	char.libraries = istable(char.libraries) and char.libraries or {}
	char.packs = { char.ownPack }

	local seen = {}
	local function add(lib)
		if not isstring(lib) or lib == char.ownPack or seen[lib] then return end

		seen[lib] = true
		char.packs[#char.packs + 1] = lib
		local meta = Rig.PackMeta[lib]

		for _, inc in ipairs(meta and istable(meta.includes) and meta.includes or {}) do
			add(inc)
		end
	end

	for _, lib in ipairs(char.libraries) do
		add(lib)
	end

	char.clips = Rig.ClipSet(char.packs)
	util.PrecacheModel(char.model)

	Rig.Characters[id] = char
	Rig.ByModel[char.model] = id
	return char
end

function Rig.RegisterWeaponDef(swep)
	Rig.Weapons[swep.ClassName] = swep
end

for id, char in pairs(Rig.Characters) do
	Rig.RegisterCharacter(id, char)
end
