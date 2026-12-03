local HOST = "models/tif_mw/mw_male.mdl"
local PACK = "mw_male"
local FPS = 30
local STEP = 3

local EV_MOVE, EV_FOOT, EV_LPLANT, EV_RPLANT = 4701, 4702, 4703, 4704

local ANIM_SIZE, SEQ_SIZE, MOVE_SIZE, EVENT_SIZE = 100, 212, 44, 80
local SEQ_LOOPING = 1

local math_floor, math_sqrt, math_max = math.floor, math.sqrt, math.max
local string_find, string_sub = string.find, string.sub

local function round(v, places)
	local m = 10 ^ places
	return math_floor(v * m + 0.5) / m
end

local function read_string(f, at)
	f:Seek(at)
	local raw = f:Read(128) or ""
	local stop = string_find(raw, "\0", 1, true)
	return stop and string_sub(raw, 1, stop - 1) or raw
end

local function parse_keyvalues(text)
	local pos, len = 1, #text

	local function token()
		local a, b = string_find(text, "^%s+", pos)
		if a then pos = b + 1 end
		if pos > len then return nil end

		local ch = string_sub(text, pos, pos)
		if ch == "{" or ch == "}" then
			pos = pos + 1
			return ch, true
		end

		if ch == '"' then
			local close = string_find(text, '"', pos + 1, true) or len + 1
			local s = string_sub(text, pos + 1, close - 1)
			pos = close + 1
			return s
		end

		local _, e = string_find(text, '^[^%s{}"]+', pos)
		local s = string_sub(text, pos, e)
		pos = e + 1
		return s
	end

	local function block()
		local out = {}

		while true do
			local key, brace = token()
			if not key or (brace and key == "}") then return out end

			local value, vbrace = token()
			if vbrace and value == "{" then
				out[key] = block()
			else
				out[key] = value
			end
		end
	end

	return block()
end

local function read_moves(f, base, count)
	local keys, last = {}, 0
	f:Seek(base)

	for i = 1, count do
		local endframe = f:ReadLong()
		f:Skip(4)
		local v0, v1, angle = f:ReadFloat(), f:ReadFloat(), f:ReadFloat()
		local dx, dy, dz = f:ReadFloat(), f:ReadFloat(), f:ReadFloat()
		local px, py, pz = f:ReadFloat(), f:ReadFloat(), f:ReadFloat()

		while angle - last > 180 do angle = angle - 360 end
		while angle - last < -180 do angle = angle + 360 end
		last = angle

		keys[i] = { endframe, v0, v1, angle, dx, dy, dz, px, py, pz }
	end

	return keys
end

local function move_at(keys, frame)
	local px, py, pz, yaw, prev = 0, 0, 0, 0, 0

	for i = 1, #keys do
		local k = keys[i]
		if k[1] >= frame then
			local span = k[1] - prev
			local t = span > 0 and (frame - prev) / span or 1
			local d = k[2] * t + 0.5 * (k[3] - k[2]) * t * t
			return px + d * k[5], py + d * k[6], pz + d * k[7], yaw + (k[4] - yaw) * t
		end

		prev, px, py, pz, yaw = k[1], k[8], k[9], k[10], k[4]
	end

	return px, py, pz, yaw
end

local function numbers(s)
	local out = {}
	for v in string.gmatch(s, "%S+") do
		out[#out + 1] = tonumber(v)
	end

	return out
end

local function read_model(path, clips)
	local f = file.Open(path, "rb", "GAME")
	if not f then
		ErrorNoHalt("[TIF] animation model missing: " .. path .. "\n")
		return {}
	end

	f:Seek(180)
	local anim_count, anim_at, seq_count, seq_at = f:ReadLong(), f:ReadLong(), f:ReadLong(), f:ReadLong()
	f:Seek(312)
	local kv_at, kv_size = f:ReadLong(), f:ReadLong()
	f:Seek(336)
	local inc_count, inc_at = f:ReadLong(), f:ReadLong()

	local includes = {}
	for i = 0, inc_count - 1 do
		local at = inc_at + i * 8
		f:Seek(at + 4)
		includes[#includes + 1] = string.lower(string.gsub(read_string(f, at + f:ReadLong()), "\\", "/"))
	end

	local kv
	if kv_size > 0 then
		f:Seek(kv_at)
		kv = parse_keyvalues(f:Read(kv_size) or "")
		kv = kv.mdlkeyvalue or kv
	end

	local rows = kv and kv.tif_clips
	if not rows then
		f:Close()
		return includes
	end

	local long_names = kv.tif_events or {}
	local seqs = {}

	for i = 0, seq_count - 1 do
		local at = seq_at + i * SEQ_SIZE
		f:Seek(at + 4)
		local label = f:ReadLong()
		f:Skip(4)
		local flags = f:ReadLong()
		f:Skip(8)
		local event_count, event_at = f:ReadLong(), f:ReadLong()
		f:Seek(at + 60)
		local anim_ref = f:ReadLong()
		f:Seek(at + anim_ref)
		local anim = f:ReadShort()

		seqs[read_string(f, at + label)] = { at = at, flags = flags, event_count = event_count, event_at = event_at, anim = anim }
	end

	local function load_seq(s)
		if s.keys then return end

		local at = anim_at + s.anim * ANIM_SIZE
		f:Seek(at + 16)
		s.frames = f:ReadLong()
		local move_count, move_at_ = f:ReadLong(), f:ReadLong()
		s.keys = read_moves(f, at + move_at_, move_count)
		s.rises = false

		for i = 1, #s.keys do
			if s.keys[i][10] ~= 0 then
				s.rises = true
				break
			end
		end

		local span = math_max(1, s.frames - 1)
		local tags, lplant, rplant = {}, {}, {}

		for i = 0, s.event_count - 1 do
			f:Seek(s.at + s.event_at + i * EVENT_SIZE)
			local cycle, id = f:ReadFloat(), f:ReadLong()
			f:Skip(4)
			local raw = f:Read(64) or ""
			local stop = string_find(raw, "\0", 1, true)
			local opt = stop and string_sub(raw, 1, stop - 1) or raw
			local t = round(cycle, 3)

			if id == EV_MOVE then
				if string_sub(opt, 1, 1) == "@" then
					opt = long_names[string_sub(opt, 2)] or opt
				end

				tags[#tags + 1] = { "MoveEvent", t, t, { MoveEvent = opt } }
			elseif id == EV_FOOT then
				tags[#tags + 1] = { "Foot", t, t, { Heel = string_sub(opt, 1, 4) == "heel", Right = string_sub(opt, -5) == "right" } }
			elseif id == EV_LPLANT then
				lplant[#lplant + 1] = math_floor(cycle * span + 0.5)
			elseif id == EV_RPLANT then
				rplant[#rplant + 1] = math_floor(cycle * span + 0.5)
			end
		end

		s.tags, s.lplant, s.rplant = tags, lplant, rplant
	end

	for name, row in pairs(rows) do
		local s = seqs[row.seq]
		if s then
			load_seq(s)

			local frames = tonumber(row.frames) or s.frames
			local dur = (frames - 1) / FPS
			local curve, zcurve = {}, s.rises and {} or nil

			for frame = 0, frames - 1, STEP do
				local x, y, z, yaw = move_at(s.keys, frame)
				local n = #curve
				curve[n + 1], curve[n + 2], curve[n + 3] = round(x, 1), round(y, 1), round(yaw, 1)

				if zcurve then
					zcurve[#zcurve + 1] = round(z, 1)
				end
			end

			local x, y, _, yaw = move_at(s.keys, frames - 1)
			local clip = {
				seq = row.seq,
				from = row.from or row.seq,
				ub = row.ub,
				dur = round(dur, 3),
				frames = frames,
				loop = row.loop and row.loop == "1" or (row.loop == nil and s.flags % 2 == SEQ_LOOPING),
				move = { round(x, 1), round(y, 1), round(yaw, 1) },
				speed = round(math_sqrt(x * x + y * y) / math_max(0.01, dur), 1),
				curve = curve,
				zcurve = zcurve,
				tags = #s.tags > 0 and s.tags or nil,
				lplant = s.lplant,
				rplant = s.rplant,
				cut = tonumber(row.cut),
				fall = row.fall and numbers(row.fall) or nil,
				push = row.push and numbers(row.push) or nil,
				kick = row.kick == "1" or nil,
			}

			if row.aim9 then
				local a = numbers(row.aim9)
				clip.aim9 = { pitch = a[1], yaw = a[2] }
			end

			clips[name] = clip
		else
			ErrorNoHalt("[TIF] " .. path .. ": clip " .. name .. " names a missing sequence " .. tostring(row.seq) .. "\n")
		end
	end

	f:Close()
	return includes
end

local function load_pack()
	local clips, queue, seen = {}, { HOST }, { [HOST] = true }

	while #queue > 0 do
		local path = table.remove(queue, 1)
		for _, inc in ipairs(read_model(path, clips)) do
			if not seen[inc] then
				seen[inc] = true
				queue[#queue + 1] = inc
			end
		end
	end

	return clips
end

TIFG.RegisterClips(PACK, load_pack())
