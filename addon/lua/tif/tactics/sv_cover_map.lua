local TIF = TIF
TIF.Cover = TIF.Cover or {}
local C = TIF.Cover
TIF.Prof = TIF.Prof or {}
local Prof = TIF.Prof

TIF.CoverMap = TIF.CoverMap or {}
local CM = TIF.CoverMap

local SPATIAL = rtxlib and rtxlib.spatial
local MDL = rtxlib and rtxlib.mdl

local sbyte, bor, lshift = string.byte, bit.bor, bit.lshift
local math_floor, math_abs, math_rad, math_cos, math_sin, math_min, math_max =
	math.floor, math.abs, math.rad, math.cos, math.sin, math.min, math.max

local cvOn
if CreateConVar then
	cvOn = CreateConVar("tif_cover_precompute", "1", FCVAR_ARCHIVE,
		"Precompute map cover spots into an Octree using .ain AI nodes and navmesh (1/0)", 0, 1)
end

function CM.Enabled()
	return not cvOn or cvOn:GetBool()
end

CM.SEED_GRID = 112
CM.RAY_DIST = 160
CM.SEEDS_PER_TICK = 6
CM.MAX_TRACES_PER_TICK = 64
CM.CELL_XY = 44
CM.SWEEP_STEP = 48
CM.SWEEP_STEPS = 3
CM.CELL_Z = 64

local AIN_VERSION = 37
local AIN_NODE_STRIDE = 61
local NODE_GROUND = 2

local VEC_WAIST = Vector(0, 0, C and C.WAIST or 30)
local VEC_CHEST = Vector(0, 0, C and C.CHEST or 44)
local VEC_HEAD = Vector(0, 0, C and C.HEAD or 60)
local VEC_24 = Vector(0, 0, 24)
local VEC_64 = Vector(0, 0, 64)

local MASK = (C and C.MASK) or bit.bor(CONTENTS_SOLID, CONTENTS_MOVEABLE, CONTENTS_WINDOW, CONTENTS_GRATE)
local HUG = (C and C.HUG) or 20
local EDGE_STEP = (C and C.EDGE_STEP) or 36

local trOut, hullOut = {}, {}
local traceCfg = { output = trOut, mask = MASK }
local hullCfg = { output = hullOut, mask = MASK, mins = Vector(-13, -13, 4), maxs = Vector(13, 13, 46) }

local RAY_DIRS = {}
for i = 0, 7 do
	local a = math_rad(i * 45)
	RAY_DIRS[i + 1] = Vector(math_cos(a), math_sin(a), 0)
end

local function line(a, b)
	traceCfg.start, traceCfg.endpos = a, b
	util.TraceLine(traceCfg)
	return trOut
end

local function flat(v)
	local f = Vector(v.x, v.y, 0)
	f:Normalize()
	return f
end

local function yaw_dir(yaw)
	local r = math_rad(yaw)
	return Vector(math_cos(r), math_sin(r), 0)
end

local function u16(data, offset)
	local b0, b1 = sbyte(data, offset + 1, offset + 2)
	if not b1 then return 0 end
	return bor(b0, lshift(b1, 8))
end

function CM.ReadAIN(mapName)
	if not (MDL and file and file.Read) then return {} end

	mapName = mapName or (game and game.GetMap and game.GetMap()) or ""
	if mapName == "" then return {} end

	local data = file.Read("maps/graphs/" .. mapName .. ".ain", "GAME")
	if not data or #data < 16 then return {} end

	local ver = MDL.Int32(data, 0)
	local numNodes = MDL.Int32(data, 8)
	if ver ~= AIN_VERSION or numNodes <= 0 or 12 + numNodes * AIN_NODE_STRIDE > #data then
		return {}
	end

	local nodes = {}
	for i = 0, numNodes - 1 do
		local o = 12 + i * AIN_NODE_STRIDE
		local nodeType = sbyte(data, o + 57)
		if nodeType == NODE_GROUND then
			local x = MDL.Float(data, o)
			local y = MDL.Float(data, o + 4)
			local z = MDL.Float(data, o + 8)
			local yaw = MDL.Float(data, o + 12)
			local info = u16(data, o + 57)
			if math_abs(x) < 32768 and math_abs(y) < 32768 and math_abs(z) < 32768 then
				nodes[#nodes + 1] = {
					pos = Vector(x, y, z),
					yaw = yaw,
					info = info,
					source = "ain",
				}
			end
		end
	end

	return nodes
end

local function spot_key(pos, ny)
	local oct = math_floor((((ny + 360) % 360) + 22.5) / 45) % 8
	return math_floor(pos.x / CM.CELL_XY) .. ":" .. math_floor(pos.y / CM.CELL_XY) .. ":"
		.. math_floor(pos.z / CM.CELL_Z) .. ":" .. oct
end

local function spot_quality(spot)
	local q = 0
	if not spot.high then q = q + 2 end
	if spot.edgeL or spot.edgeR then q = q + 2 end
	if spot.source == "ain_hint" then q = q + 2 elseif spot.source == "ain" then q = q + 1 end
	return q
end

local spot_on_wall

local function probe_wall(seedPos, dir, source, traces)
	local pWaist = seedPos + VEC_WAIST
	traces.n = traces.n + 1
	local w = line(pWaist, pWaist + dir * CM.RAY_DIST)
	local wallOk = w.Hit and not w.StartSolid and not w.HitSky and math_abs(w.HitNormal.z) <= 0.55 and w.Fraction > 0.03

	if not wallOk then
		local pChest = seedPos + VEC_CHEST
		traces.n = traces.n + 1
		w = line(pChest, pChest + dir * CM.RAY_DIST)
		wallOk = w.Hit and not w.StartSolid and not w.HitSky and math_abs(w.HitNormal.z) <= 0.55 and w.Fraction > 0.03
	end

	if not wallOk then return nil end

	local ent = IsValid(w.Entity) and w.Entity or nil
	if ent and ent:GetClass() == "prop_physics" then return nil end

	local n = flat(w.HitNormal)
	if n:LengthSqr() < 0.1 then return nil end

	return spot_on_wall(Vector(w.HitPos), n, ent, source, traces)
end

function spot_on_wall(hitPos, n, ent, source, traces)
	local origin = hitPos + n * HUG
	traces.n = traces.n + 1
	local g = line(origin + VEC_24, origin - VEC_64)
	if not g.Hit or g.StartSolid then return nil end

	origin = Vector(g.HitPos)

	if navmesh and navmesh.GetNearestNavArea then
		if not IsValid(navmesh.GetNearestNavArea(origin, false, 72, false, true)) then
			return nil
		end
	end

	traces.n = traces.n + 1
	hullCfg.start, hullCfg.endpos = origin, origin
	local h = util.TraceHull(hullCfg)
	if h.Hit or h.StartSolid then return nil end

	local ny = n:Angle().y
	local wallBack = n * (HUG + 24)

	traces.n = traces.n + 1
	local oHead = origin + VEC_HEAD
	local high = line(oHead, oHead - wallBack).Hit
	local mid = high

	if not high then
		traces.n = traces.n + 1
		local oChest = origin + VEC_CHEST
		mid = line(oChest, oChest - wallBack).Hit
	end

	local tL, tR = yaw_dir(ny - 90), yaw_dir(ny + 90)
	local probeZ = high and VEC_HEAD or VEC_WAIST

	traces.n = traces.n + 2
	local sL = origin + tL * EDGE_STEP + probeZ
	local edgeL = not line(sL, sL - wallBack).Hit
	local sR = origin + tR * EDGE_STEP + probeZ
	local edgeR = not line(sR, sR - wallBack).Hit

	if high and not edgeL and not edgeR and source ~= "ain_hint" then
		return nil
	end

	return {
		pos = origin,
		normal = n,
		ny = ny,
		high = high,
		mid = mid,
		edgeL = edgeL,
		edgeR = edgeR,
		material = ent and (ent.IsGlideVehicle and "vehicle" or "prop") or "world",
		ent = ent,
		source = source,
		key = spot_key(origin, ny),
	}
end

local function add_spot(spot)
	if not CM.Tree then return false end

	local prev = CM.ByKey[spot.key]
	if prev then
		if spot_quality(spot) <= spot_quality(prev) then return false end
		CM.Tree:Remove(prev)
	end

	CM.ByKey[spot.key] = spot
	CM.Tree:Insert(spot, spot.pos.x, spot.pos.y, spot.pos.z)
	CM.Version = (CM.Version or 0) + 1
	return true
end

local function rehit_wall(base, n, traces)
	for _, h in ipairs({ VEC_WAIST, VEC_CHEST }) do
		local a = base + n * 28 + h
		traces.n = traces.n + 1
		local w = line(a, base - n * (HUG + 24) + h)

		if w.Hit and not w.StartSolid and not w.HitSky and flat(w.HitNormal):Dot(n) > 0.9 then
			return w
		end
	end

	return nil
end

local function sweep_wall(spot, traces)
	local n = spot.normal
	local tangent = Vector(-n.y, n.x, 0)
	local added = 0

	for _, sign in ipairs({ -1, 1 }) do
		for k = 1, CM.SWEEP_STEPS do
			local base = spot.pos + tangent * (sign * k * CM.SWEEP_STEP)

			if not CM.ByKey[spot_key(base, spot.ny)] then
				local w = rehit_wall(base, n, traces)
				local ent = w and IsValid(w.Entity) and w.Entity or nil

				if w and not (ent and ent:GetClass() == "prop_physics") then
					local s = spot_on_wall(Vector(w.HitPos), flat(w.HitNormal), ent, spot.source, traces)
					if s and add_spot(s) then
						added = added + 1
					end
				end
			end
		end
	end

	return added
end

local function bake_seed(seed, traces)
	local pos = seed.pos
	local src = seed.source
	local added = 0

	for i = 1, 8 do
		local spot = probe_wall(pos, RAY_DIRS[i], src, traces)
		if spot then
			if add_spot(spot) then
				added = added + 1
			end

			added = added + sweep_wall(spot, traces)
		end
	end

	return added
end

local function collect_seeds()
	local seeds = {}
	local seen = {}
	local minX, minY, minZ = 1e9, 1e9, 1e9
	local maxX, maxY, maxZ = -1e9, -1e9, -1e9

	local function push_seed(pos, source)
		local gx = math_floor(pos.x / CM.SEED_GRID)
		local gy = math_floor(pos.y / CM.SEED_GRID)
		local gz = math_floor(pos.z / 96)
		local k = gx .. ":" .. gy .. ":" .. gz
		if seen[k] then return end
		seen[k] = true

		seeds[#seeds + 1] = { pos = Vector(pos), source = source }
		if pos.x < minX then minX = pos.x end
		if pos.y < minY then minY = pos.y end
		if pos.z < minZ then minZ = pos.z end
		if pos.x > maxX then maxX = pos.x end
		if pos.y > maxY then maxY = pos.y end
		if pos.z > maxZ then maxZ = pos.z end
	end

	local ainHints, ainCount, navCount = 0, 0, 0

	if ents and ents.FindByClass then
		for _, cls in ipairs({ "info_node_hint", "info_hint" }) do
			for _, e in ipairs(ents.FindByClass(cls) or {}) do
				if IsValid(e) then
					push_seed(e:GetPos(), "ain_hint")
					ainHints = ainHints + 1
				end
			end
		end
	end

	local ainNodes = CM.ReadAIN()
	for i = 1, #ainNodes do
		push_seed(ainNodes[i].pos, "ain")
		ainCount = ainCount + 1
	end

	if navmesh and navmesh.GetAllNavAreas then
		local areas = navmesh.GetAllNavAreas() or {}
		for i = 1, #areas do
			local a = areas[i]
			if IsValid(a) then
				local c = a:GetCenter()
				push_seed(c, "nav")
				navCount = navCount + 1

				local sx, sy = a:GetSizeX(), a:GetSizeY()
				if sx > 200 or sy > 200 then
					for ci = 0, 3 do
						local corner = a:GetCorner(ci)
						if corner then
							push_seed(corner, "nav")
						end
					end
				end
			end
		end
	end

	if #seeds == 0 then
		minX, minY, minZ = -16384, -16384, -16384
		maxX, maxY, maxZ = 16384, 16384, 16384
	else
		minX, minY, minZ = minX - 512, minY - 512, minZ - 512
		maxX, maxY, maxZ = maxX + 512, maxY + 512, maxZ + 512
	end

	return seeds, Vector(minX, minY, minZ), Vector(maxX, maxY, maxZ), { ainHints = ainHints, ain = ainCount, nav = navCount }
end

local function step_bake()
	if not CM.Enabled() or not CM.Queue then
		hook.Remove("Think", "tif_covermap_bake")
		return
	end

	if Prof then Prof.Begin("cover_bake") end

	local traces = { n = 0 }
	local done = 0
	local q = CM.Queue

	while CM.QueueIdx <= #q and done < CM.SEEDS_PER_TICK and traces.n < CM.MAX_TRACES_PER_TICK do
		local seed = q[CM.QueueIdx]
		CM.QueueIdx = CM.QueueIdx + 1
		if seed and not seed.baked then
			seed.baked = true
			bake_seed(seed, traces)
			done = done + 1
		end
	end

	if CM.QueueIdx > #q then
		CM.Queue = nil
		CM.Ready = true
		hook.Remove("Think", "tif_covermap_bake")

		if TIF.Log then
			local st = CM.SeedStats or {}
			TIF.Log("CoverMap: baked ", CM.Tree and CM.Tree:Count() or 0,
				" cover spots (ain=", st.ain or 0, ", hints=", st.ainHints or 0, ", nav=", st.nav or 0, ")")
		end
	end

	if Prof then Prof.End() end
end

function CM.Rebuild()
	if not SPATIAL then return end

	local seeds, minP, maxP, stats = collect_seeds()
	CM.Tree = SPATIAL.Octree(minP, maxP, 12, 8)
	CM.ByKey = {}
	CM.Queue = seeds
	CM.QueueIdx = 1
	CM.Ready = #seeds == 0
	CM.SeedStats = stats
	CM.Version = (CM.Version or 0) + 1

	if not CM.Ready and hook and hook.Add then
		hook.Add("Think", "tif_covermap_bake", step_bake)
	end
end

function CM.BakeAround(center, radius, maxSeeds)
	if not CM.Enabled() then return 0 end
	if not CM.Tree then CM.Rebuild() end

	local q = CM.Queue
	if not q or CM.Ready then return 0 end

	local r2 = (radius or 800) ^ 2
	local traces = { n = 0 }
	local baked = 0
	local limit = maxSeeds or 8

	for i = CM.QueueIdx, #q do
		local seed = q[i]
		if seed and not seed.baked and seed.pos:DistToSqr(center) <= r2 then
			seed.baked = true
			bake_seed(seed, traces)
			baked = baked + 1
			if baked >= limit or traces.n >= CM.MAX_TRACES_PER_TICK then break end
		end
	end

	return baked
end

function CM.Query(center, radius, out)
	if not CM.Enabled() then return out or {}, 0 end
	if not CM.Tree then CM.Rebuild() end
	if not CM.Tree then return out or {}, 0 end

	if not CM.Ready then
		CM.BakeAround(center, radius + 128, 6)
	end

	return CM.Tree:Query(center.x, center.y, center.z, radius, out)
end

if hook and hook.Add then
	hook.Add("InitPostEntity", "tif_covermap_init", function()
		if timer and timer.Simple then
			timer.Simple(1, function()
				if CM.Enabled() then CM.Rebuild() end
			end)
		else
			if CM.Enabled() then CM.Rebuild() end
		end
	end)

	hook.Add("PostCleanupMap", "tif_covermap_cleanup", function()
		if CM.Enabled() then CM.Rebuild() end
	end)
end

if concommand and concommand.Add then
	concommand.Add("tif_cover_rebake", function(ply)
		if IsValid(ply) and TIF.CanUseDev and not TIF.CanUseDev(ply) then return end
		CM.Rebuild()
		if TIF.Log then TIF.Log("CoverMap: rebuilding octree cover index...") end
	end, nil, "Rebuild the precomputed Octree cover map")
end

local MAX_DBG_NODES = 256
local MAX_DBG_SPOTS = 320

local function node_intersects_sphere(node, x, y, z, r2)
	local cx = x < node.minX and node.minX or (x > node.maxX and node.maxX or x)
	local cy = y < node.minY and node.minY or (y > node.maxY and node.maxY or y)
	local cz = z < node.minZ and node.minZ or (z > node.maxZ and node.maxZ or z)
	local dx, dy, dz = cx - x, cy - y, cz - z
	return dx * dx + dy * dy + dz * dz <= r2
end

local function walk_debug(node, x, y, z, r2, boxes)
	if #boxes >= MAX_DBG_NODES then return false end
	if not node_intersects_sphere(node, x, y, z, r2) then return false end

	if node.children then
		local anyChild = false
		local children = node.children
		for i = 1, 8 do
			if walk_debug(children[i], x, y, z, r2, boxes) then
				anyChild = true
			end
		end

		if anyChild and #boxes < MAX_DBG_NODES then
			boxes[#boxes + 1] = {
				node.minX, node.minY, node.minZ,
				node.maxX, node.maxY, node.maxZ,
				node.depth or 0, 0,
			}
		end
		return anyChild
	end

	if (node.n or 0) <= 0 then return false end

	boxes[#boxes + 1] = {
		node.minX, node.minY, node.minZ,
		node.maxX, node.maxY, node.maxZ,
		node.depth or 0, node.n,
	}
	return true
end

function CM.DebugSnapshot(center, radius)
	if not CM.Tree then CM.Rebuild() end

	local boxes, spots = {}, {}
	if not CM.Tree then
		return boxes, spots
	end

	radius = math_min(math_max(radius or 1600, 200), 4096)
	if not CM.Ready then
		CM.BakeAround(center, radius, 8)
	end

	walk_debug(CM.Tree.root, center.x, center.y, center.z, radius * radius, boxes)

	local found, count = CM.Tree:Query(center.x, center.y, center.z, radius, {})
	if count > MAX_DBG_SPOTS then
		table.sort(found, function(a, b)
			return a.pos:DistToSqr(center) < b.pos:DistToSqr(center)
		end)
		count = MAX_DBG_SPOTS
	end

	for i = 1, count do
		spots[i] = found[i]
	end

	return boxes, spots
end

if SERVER and util and util.AddNetworkString and net and net.Receive then
	util.AddNetworkString("tif_covermap_dbg_req")
	util.AddNetworkString("tif_covermap_dbg")

	net.Receive("tif_covermap_dbg_req", function(_, ply)
		if not IsValid(ply) then return end
		if TIF.CanUseDev and not TIF.CanUseDev(ply) then return end

		local now = CurTime()
		if now < (ply.tifCoverDbgNext or 0) then return end
		ply.tifCoverDbgNext = now + 0.35

		local radius = math_min(math_max(net.ReadUInt(13), 200), 4096)
		local origin = ply:EyePos()
		local boxes, spots = CM.DebugSnapshot(origin, radius)
		local st = CM.SeedStats or {}
		local qLeft = CM.Queue and math_max(0, #CM.Queue - (CM.QueueIdx or 1) + 1) or 0

		net.Start("tif_covermap_dbg")
		net.WriteUInt(CM.Version or 0, 24)
		net.WriteBool(CM.Ready == true)
		net.WriteUInt(CM.Tree and CM.Tree:Count() or 0, 16)
		net.WriteUInt(math_min(qLeft, 65535), 16)
		net.WriteUInt(math_min(st.ain or 0, 65535), 16)
		net.WriteUInt(math_min(st.ainHints or 0, 65535), 16)
		net.WriteUInt(math_min(st.nav or 0, 65535), 16)

		net.WriteUInt(#boxes, 10)
		for i = 1, #boxes do
			local b = boxes[i]
			net.WriteFloat(b[1])
			net.WriteFloat(b[2])
			net.WriteFloat(b[3])
			net.WriteFloat(b[4])
			net.WriteFloat(b[5])
			net.WriteFloat(b[6])
			net.WriteUInt(math_min(b[7], 15), 4)
			net.WriteUInt(math_min(b[8], 255), 8)
		end

		net.WriteUInt(#spots, 10)
		for i = 1, #spots do
			local s = spots[i]
			net.WriteVector(s.pos)
			net.WriteInt(math_floor((s.ny or 0) + 0.5), 10)
			local flags = (s.high and 1 or 0)
				+ (s.edgeL and 2 or 0)
				+ (s.edgeR and 4 or 0)
				+ (s.source == "ain" and 8 or 0)
				+ (s.source == "ain_hint" and 16 or 0)
			net.WriteUInt(flags, 5)
		end
		net.Send(ply)
	end)
end
