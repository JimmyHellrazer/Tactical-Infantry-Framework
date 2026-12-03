TIF.Rig = TIF.Rig or {}
local Rig = TIF.Rig
local MDL = rtxlib.mdl

local HOST = "models/tif_mw/mw_male.mdl"
local PACK = "mw_male"
local FPS = 30
local STEP = 3
local SEQ_LOOPING = 1

local EV_MOVE, EV_FOOT, EV_LPLANT, EV_RPLANT = 4701, 4702, 4703, 4704

local math_floor, math_sqrt, math_max = math.floor, math.sqrt, math.max
local string_sub, string_lower = string.sub, string.lower

local function round(v, places)
	local m = 10 ^ places
	return math_floor(v * m + 0.5) / m
end

local function numbers(value)
	local out = {}
	for v in string.gmatch(tostring(value), "%S+") do
		out[#out + 1] = tonumber(v)
	end

	return out
end

local function flag(value)
	return value ~= nil and tostring(value) == "1"
end

local function unwrapped(movements)
	local keys, last = {}, 0
	for i, m in ipairs(movements) do
		local yaw = m.yaw
		while yaw - last > 180 do yaw = yaw - 360 end
		while yaw - last < -180 do yaw = yaw + 360 end
		last = yaw

		keys[i] = { m.frame, m.v0, m.v1, yaw, m.dir, m.pos }
	end

	return keys
end

local function move_at(keys, frame)
	local x, y, z, yaw, prev = 0, 0, 0, 0, 0

	for i = 1, #keys do
		local k = keys[i]
		if k[1] >= frame then
			local span = k[1] - prev
			local t = span > 0 and (frame - prev) / span or 1
			local d = k[2] * t + 0.5 * (k[3] - k[2]) * t * t
			local dir = k[5]
			return x + d * dir.x, y + d * dir.y, z + d * dir.z, yaw + (k[4] - yaw) * t
		end

		local pos = k[6]
		prev, x, y, z, yaw = k[1], pos.x, pos.y, pos.z, k[4]
	end

	return x, y, z, yaw
end

local function read_events(seq, longNames)
	local span = math_max(1, seq.frames - 1)
	local tags, lplant, rplant = {}, {}, {}

	for _, e in ipairs(seq.events) do
		local t = round(e.cycle, 3)
		local opt = e.options

		if e.event == EV_MOVE then
			if string_sub(opt, 1, 1) == "@" then
				local id = string_sub(opt, 2)
				opt = longNames[id] or longNames[tonumber(id)] or opt
			end

			tags[#tags + 1] = { "MoveEvent", t, t, { MoveEvent = tostring(opt) } }
		elseif e.event == EV_FOOT then
			tags[#tags + 1] = { "Foot", t, t, { Heel = string_sub(opt, 1, 4) == "heel", Right = string_sub(opt, -5) == "right" } }
		elseif e.event == EV_LPLANT then
			lplant[#lplant + 1] = math_floor(e.cycle * span + 0.5)
		elseif e.event == EV_RPLANT then
			rplant[#rplant + 1] = math_floor(e.cycle * span + 0.5)
		end
	end

	return #tags > 0 and tags or nil, lplant, rplant
end

local function build_clip(row, seq, longNames)
	local keys = unwrapped(seq.movements)
	local frames = tonumber(row.frames) or seq.frames
	local dur = (frames - 1) / FPS

	local rises = false
	for _, k in ipairs(keys) do
		if k[6].z ~= 0 then
			rises = true
			break
		end
	end

	local curve, zcurve = {}, rises and {} or nil
	for frame = 0, frames - 1, STEP do
		local x, y, z, yaw = move_at(keys, frame)
		local n = #curve
		curve[n + 1], curve[n + 2], curve[n + 3] = round(x, 1), round(y, 1), round(yaw, 1)

		if zcurve then
			zcurve[#zcurve + 1] = round(z, 1)
		end
	end

	local x, y, _, yaw = move_at(keys, frames - 1)
	if row.move then
		local m = numbers(row.move)
		x, y, yaw = m[1] or x, m[2] or y, m[3] or yaw
	end

	local tags, lplant, rplant = read_events(seq, longNames)
	local clip = {
		seq = seq.label,
		from = row.from and tostring(row.from) or seq.label,
		ub = row.ub and tostring(row.ub) or nil,
		dur = round(dur, 3),
		frames = frames,
		loop = row.loop ~= nil and flag(row.loop) or (row.loop == nil and seq.flags % 2 == SEQ_LOOPING),
		move = { round(x, 1), round(y, 1), round(yaw, 1) },
		speed = round(math_sqrt(x * x + y * y) / math_max(0.01, dur), 1),
		curve = curve,
		zcurve = zcurve,
		tags = tags,
		lplant = lplant,
		rplant = rplant,
		cut = tonumber(row.cut),
		fall = row.fall and numbers(row.fall) or nil,
		push = row.push and numbers(row.push) or nil,
		kick = flag(row.kick) or nil,
	}

	if row.aim9 then
		local a = numbers(row.aim9)
		clip.aim9 = { pitch = a[1], yaw = a[2] }
	end

	return clip
end

local function joined(row, key)
	local parts, i = {}, 1
	while true do
		local v = row[i == 1 and key or key .. i]
		if v == nil then break end

		parts[i] = tostring(v)
		i = i + 1
	end

	return i > 1 and numbers(table.concat(parts, " ")) or nil
end

local function read_guns(rows, guns)
	for src, row in pairs(rows) do
		if flag(row.undriven) then
			guns.undriven[src] = true
		end

		local hold = { a = joined(row, "a"), r = joined(row, "r"), o = joined(row, "o") }
		if hold.a and #hold.a == 12 and hold.r and #hold.r > 0 then
			guns.hold[src] = hold
		elseif hold.a or hold.r or hold.o then
			guns.broken = (guns.broken or 0) + 1
		end
	end
end

local function read_model(path, clips, guns)
	local model = MDL.Read(path)
	if not model then
		ErrorNoHalt("[TIF] animation model missing: " .. path .. "\n")
		return {}
	end

	local kv = MDL.KeyValues(path)
	local rows = kv.tif_clips
	if not rows then return model.includes end

	local longNames = kv.tif_events or {}

	if kv.tif_guns then
		read_guns(kv.tif_guns, guns)
	end

	for name, row in pairs(rows) do
		local seq = row.seq and model.sequences[string_lower(tostring(row.seq))]
		if seq then
			clips[name] = build_clip(row, seq, longNames)

			if row.gunlow then
				guns.low[name] = numbers(row.gunlow)
			end
		else
			ErrorNoHalt("[TIF] " .. path .. ": clip " .. name .. " names a missing sequence " .. tostring(row.seq) .. "\n")
		end
	end

	return model.includes
end

local function load_pack()
	local clips, queue, seen = {}, { HOST }, { [HOST] = true }
	local guns = { hold = {}, undriven = {}, low = {} }

	while #queue > 0 do
		local path = table.remove(queue, 1)
		for _, inc in ipairs(read_model(path, clips, guns)) do
			inc = string_lower(string.gsub(inc, "\\", "/"))
			if not seen[inc] then
				seen[inc] = true
				queue[#queue + 1] = inc
			end
		end
	end

	return clips, guns
end

local clips, guns = load_pack()
Rig.GunHold, Rig.GunUndriven, Rig.GunLow = guns.hold, guns.undriven, guns.low

if guns.broken then
	MsgC(Color(255, 120, 80), "[TIF] ", guns.broken, " gun hold entries in the tif_mw models are incomplete and were skipped (", table.Count(guns.hold), " loaded)\n")
end
Rig.RegisterClips(PACK, clips)
