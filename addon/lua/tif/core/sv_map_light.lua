local TIF = TIF
TIF.MapLight = TIF.MapLight or {}
local ML = TIF.MapLight

local LUMP_PLANES, LUMP_NODES, LUMP_LEAFS = 1, 5, 10
local LUMP_AMBIENT_INDEX, LUMP_AMBIENT_INDEX_HDR = 52, 51
local LUMP_AMBIENT, LUMP_AMBIENT_HDR = 56, 55

local function fits(l, stride, size)
	return l.ofs > 0 and l.len > 0 and l.ofs + l.len <= size and l.len % stride == 0
end

local function layout(raw, iOfs, iLen, iVer, size)
	local lumps = {}
	for i = 0, 63 do
		local r = raw[i]
		lumps[i] = { ofs = r[iOfs], len = r[iLen], ver = r[iVer], cc = r[4] }
	end

	if fits(lumps[LUMP_PLANES], 20, size) and fits(lumps[LUMP_NODES], 32, size) then return lumps end
end

local function read_header(f)
	if f:Read(4) ~= "VBSP" then return nil end
	f:ReadLong()

	local raw = {}
	for i = 0, 63 do
		raw[i] = { f:ReadLong(), f:ReadLong(), f:ReadLong(), f:ReadLong() }
	end

	local size = f:Size()
	local lumps = layout(raw, 1, 2, 3, size)
	if lumps then return lumps end

	lumps = layout(raw, 2, 3, 1, size)
	if lumps then
		lumps.dimScale = true
	end

	return lumps
end

local function read_planes(f, l)
	local nx, ny, nz, dist = {}, {}, {}, {}
	f:Seek(l.ofs)
	for i = 0, math.floor(l.len / 20) - 1 do
		nx[i], ny[i], nz[i], dist[i] = f:ReadFloat(), f:ReadFloat(), f:ReadFloat(), f:ReadFloat()
		f:ReadLong()
	end

	return { nx = nx, ny = ny, nz = nz, dist = dist }
end

local function read_nodes(f, l)
	local plane, front, back = {}, {}, {}
	f:Seek(l.ofs)
	for i = 0, math.floor(l.len / 32) - 1 do
		plane[i], front[i], back[i] = f:ReadLong(), f:ReadLong(), f:ReadLong()
		f:Skip(20)
	end

	return { plane = plane, front = front, back = back }
end

local function cube_lum(f)
	local best = 0
	for _ = 1, 6 do
		local r, g, b, e = f:ReadByte(), f:ReadByte(), f:ReadByte(), f:ReadByte()
		if e > 127 then e = e - 256 end
		best = math.max(best, (0.2126 * r + 0.7152 * g + 0.0722 * b) * 2 ^ e)
	end

	return best
end

local function usable(l)
	return l and l.len > 0 and l.cc == 0
end

local function read_ambient_v19(f, l)
	if not usable(l) or l.ver ~= 0 then return nil end

	local leafLum = {}
	for leaf = 0, math.floor(l.len / 56) - 1 do
		f:Seek(l.ofs + leaf * 56 + 30)
		leafLum[leaf] = cube_lum(f)
	end

	return leafLum
end

local function read_ambient(f, idx, amb)
	if not (usable(idx) and usable(amb)) then return nil end

	local sampleLum = {}
	f:Seek(amb.ofs)
	for i = 0, math.floor(amb.len / 28) - 1 do
		sampleLum[i] = cube_lum(f)
		f:ReadLong()
	end

	local leafLum = {}
	f:Seek(idx.ofs)
	for leaf = 0, math.floor(idx.len / 4) - 1 do
		local count, first = f:ReadUShort(), f:ReadUShort()
		if count > 0 then
			local s = 0
			for j = first, first + count - 1 do
				s = s + (sampleLum[j] or 0)
			end
			leafLum[leaf] = s / count
		end
	end

	return next(leafLum) and leafLum or nil
end

local function percentile(leafLum, p)
	local list = {}
	for _, v in pairs(leafLum) do
		list[#list + 1] = v
	end

	table.sort(list)
	return list[math.max(1, math.ceil(#list * p))] or 0
end

ML.DEAD = 0.0001
ML.ON, ML.OFF = 0.010, 0.016
ML.REL_ON, ML.REL_OFF = 0.12, 0.18
ML.REL_AT = 0.75

local function pick_lighting(f, lumps)
	local ldr = read_ambient(f, lumps[LUMP_AMBIENT_INDEX], lumps[LUMP_AMBIENT])
	if ldr and percentile(ldr, 0.9) > ML.DEAD then return ldr, nil end

	local hdr = read_ambient(f, lumps[LUMP_AMBIENT_INDEX_HDR], lumps[LUMP_AMBIENT_HDR])
	if hdr then return hdr, lumps.dimScale and percentile(hdr, ML.REL_AT) or nil end

	return read_ambient_v19(f, lumps[LUMP_LEAFS]), nil
end

local function load()
	local f = file.Open("maps/" .. game.GetMap() .. ".bsp", "rb", "GAME")
	if not f then return nil end

	local lumps = read_header(f)
	local data
	if lumps and usable(lumps[LUMP_PLANES]) and usable(lumps[LUMP_NODES]) then
		local leafLum, ref = pick_lighting(f, lumps)
		if leafLum and next(leafLum) then
			data = { planes = read_planes(f, lumps[LUMP_PLANES]), nodes = read_nodes(f, lumps[LUMP_NODES]), leafLum = leafLum, ref = ref }
		end
	end

	f:Close()
	return data
end

function ML.Data()
	if ML.data == nil then
		local ok, data = pcall(load)
		ML.data = ok and data or false
		TIF.Event("maplight", ML.data and (ML.data.ref and "read leaf lighting, judged relative to the map" or "read leaf lighting") or "no usable leaf lighting, using map name")
	end

	return ML.data or nil
end

function ML.Leaf(pos)
	local d = ML.Data()
	if not d then return nil end

	local P, N = d.planes, d.nodes
	local node = 0
	for _ = 1, 4096 do
		if node < 0 then return -node - 1 end
		local p = N.plane[node]
		if not p or not P.nx[p] then return nil end

		local side = pos.x * P.nx[p] + pos.y * P.ny[p] + pos.z * P.nz[p] - P.dist[p]
		node = side >= 0 and N.front[node] or N.back[node]
	end
end

function ML.Lum(pos)
	local leaf = ML.Leaf(pos)
	return leaf and ML.data.leafLum[leaf] or nil
end

function ML.Limit(wasOn)
	local d = ML.Data()
	if d and d.ref then return d.ref * (wasOn and ML.REL_OFF or ML.REL_ON) end

	return wasOn and ML.OFF or ML.ON
end
