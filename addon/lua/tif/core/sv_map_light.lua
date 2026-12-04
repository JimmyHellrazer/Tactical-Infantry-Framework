local TIF = TIF
TIF.MapLight = TIF.MapLight or {}
local ML = TIF.MapLight

local LUMP_PLANES, LUMP_NODES, LUMP_LEAFS = 1, 5, 10
local LUMP_AMBIENT_INDEX, LUMP_AMBIENT_INDEX_HDR = 52, 51
local LUMP_AMBIENT, LUMP_AMBIENT_HDR = 56, 55

local function read_header(f)
	if f:Read(4) ~= "VBSP" then return nil end
	f:ReadLong()

	local lumps = {}
	for i = 0, 63 do
		lumps[i] = { ofs = f:ReadLong(), len = f:ReadLong(), ver = f:ReadLong(), cc = f:ReadLong() }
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
	local sum = 0
	for _ = 1, 6 do
		local r, g, b, e = f:ReadByte(), f:ReadByte(), f:ReadByte(), f:ReadByte()
		if e > 127 then e = e - 256 end
		sum = sum + (0.2126 * r + 0.7152 * g + 0.0722 * b) * 2 ^ e
	end

	return sum / 6
end

local function usable(l)
	return l and l.len > 0 and l.cc == 0
end

local function read_ambient(f, lumps)
	local idx, amb = lumps[LUMP_AMBIENT_INDEX], lumps[LUMP_AMBIENT]
	if not (usable(idx) and usable(amb)) then
		idx, amb = lumps[LUMP_AMBIENT_INDEX_HDR], lumps[LUMP_AMBIENT_HDR]
	end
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

	return leafLum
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

local function load()
	local f = file.Open("maps/" .. game.GetMap() .. ".bsp", "rb", "GAME")
	if not f then return nil end

	local lumps = read_header(f)
	local data
	if lumps and usable(lumps[LUMP_PLANES]) and usable(lumps[LUMP_NODES]) then
		local leafLum = read_ambient(f, lumps) or read_ambient_v19(f, lumps[LUMP_LEAFS])
		if leafLum and next(leafLum) then
			data = { planes = read_planes(f, lumps[LUMP_PLANES]), nodes = read_nodes(f, lumps[LUMP_NODES]), leafLum = leafLum }
		end
	end

	f:Close()
	return data
end

function ML.Data()
	if ML.data == nil then
		local ok, data = pcall(load)
		ML.data = ok and data or false
		TIF.Event("maplight", ML.data and "read leaf ambient lighting" or "no usable leaf lighting, using map name")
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
