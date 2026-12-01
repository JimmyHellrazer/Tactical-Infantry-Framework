local SPATIAL = rtxlib.spatial
local floor, sqrt, min, huge = math.floor, math.sqrt, math.min, math.huge

local OFFSET, SPAN = 65536, 131072

local Hash = {}
Hash.__index = Hash

function SPATIAL.Hash(cellSize)
    return setmetatable({ size = cellSize or 128, cells = {}, where = {}, px = {}, py = {}, pz = {}, n = 0, pool = {}, poolN = 0 }, Hash)
end

local function Key(self, x, y, z)
    local s = self.size
    return (floor(x / s) + OFFSET) + (floor(y / s) + OFFSET) * SPAN + (floor(z / s) + OFFSET) * SPAN * SPAN
end

local function GetCell(self, key)
    local cell = self.cells[key]
    if cell then return cell end

    local pn = self.poolN
    if pn > 0 then
        cell = self.pool[pn]
        self.pool[pn] = nil
        self.poolN = pn - 1
    else
        cell = {}
    end
    self.cells[key] = cell
    return cell
end

local function Unlink(self, item, key)
    local cell = self.cells[key]
    if not cell then return end

    cell[item] = nil
    if next(cell) == nil then
        self.cells[key] = nil
        local pn = self.poolN + 1
        self.pool[pn] = cell
        self.poolN = pn
    end
end

function Hash:Insert(item, x, y, z)
    if self.where[item] then return self:Update(item, x, y, z) end

    local key = Key(self, x, y, z)
    local cell = GetCell(self, key)
    cell[item] = true
    self.where[item] = key
    self.px[item], self.py[item], self.pz[item] = x, y, z
    self.n = self.n + 1
end

function Hash:Update(item, x, y, z)
    local old = self.where[item]
    if not old then return self:Insert(item, x, y, z) end

    self.px[item], self.py[item], self.pz[item] = x, y, z
    local key = Key(self, x, y, z)
    if key == old then return end

    Unlink(self, item, old)
    local cell = GetCell(self, key)
    cell[item] = true
    self.where[item] = key
end

function Hash:Remove(item)
    local key = self.where[item]
    if not key then return false end

    Unlink(self, item, key)
    self.where[item] = nil
    self.px[item], self.py[item], self.pz[item] = nil, nil, nil
    self.n = self.n - 1
    return true
end

function Hash:Position(item)
    return self.px[item], self.py[item], self.pz[item]
end

function Hash:Count()
    return self.n
end

function Hash:Clear()
    local cells, pool, pn = self.cells, self.pool, self.poolN
    for k, cell in pairs(cells) do
        for item in pairs(cell) do cell[item] = nil end
        pn = pn + 1
        pool[pn] = cell
        cells[k] = nil
    end
    self.poolN = pn
    for k in pairs(self.where) do self.where[k] = nil end
    for k in pairs(self.px) do self.px[k], self.py[k], self.pz[k] = nil, nil, nil end
    self.n = 0
end

function Hash:QueryBox(minX, minY, minZ, maxX, maxY, maxZ, out)
    out = out or {}
    local count = #out
    local s, cells, px, py, pz = self.size, self.cells, self.px, self.py, self.pz

    for cz = floor(minZ / s), floor(maxZ / s) do
        local zOff = (cz + OFFSET) * SPAN * SPAN
        for cy = floor(minY / s), floor(maxY / s) do
            local yzOff = (cy + OFFSET) * SPAN + zOff
            for cx = floor(minX / s), floor(maxX / s) do
                local cell = cells[(cx + OFFSET) + yzOff]
                if cell then
                    for item in pairs(cell) do
                        local x, y, z = px[item], py[item], pz[item]
                        if x >= minX and x <= maxX and y >= minY and y <= maxY and z >= minZ and z <= maxZ then
                            count = count + 1
                            out[count] = item
                        end
                    end
                end
            end
        end
    end

    return out, count
end

function Hash:Query(x, y, z, radius, out)
    out = out or {}
    local count = #out
    local s, cells, px, py, pz = self.size, self.cells, self.px, self.py, self.pz
    local r2 = radius * radius

    for cz = floor((z - radius) / s), floor((z + radius) / s) do
        local zOff = (cz + OFFSET) * SPAN * SPAN
        for cy = floor((y - radius) / s), floor((y + radius) / s) do
            local yzOff = (cy + OFFSET) * SPAN + zOff
            for cx = floor((x - radius) / s), floor((x + radius) / s) do
                local cell = cells[(cx + OFFSET) + yzOff]
                if cell then
                    for item in pairs(cell) do
                        local dx, dy, dz = px[item] - x, py[item] - y, pz[item] - z
                        if dx * dx + dy * dy + dz * dz <= r2 then
                            count = count + 1
                            out[count] = item
                        end
                    end
                end
            end
        end
    end

    return out, count
end

function Hash:Nearest(x, y, z, maxRadius)
    local best, bestD2
    local s = self.size
    local radius = s
    maxRadius = maxRadius or s * 16
    local scratch = self.scratch
    if not scratch then
        scratch = {}
        self.scratch = scratch
    end

    while radius <= maxRadius * 2 do
        local found, count = self:Query(x, y, z, min(radius, maxRadius), scratch)
        local px, py, pz = self.px, self.py, self.pz
        for i = 1, count do
            local item = found[i]
            local dx, dy, dz = px[item] - x, py[item] - y, pz[item] - z
            local d2 = dx * dx + dy * dy + dz * dz
            if not bestD2 or d2 < bestD2 then best, bestD2 = item, d2 end
            found[i] = nil
        end
        if best or radius >= maxRadius then break end
        radius = radius * 2
    end

    return best, bestD2 and sqrt(bestD2)
end

local Octree = {}
Octree.__index = Octree

local function AllocNode(self, minX, minY, minZ, maxX, maxY, maxZ, depth, parent)
    local pn = self.poolN
    local node
    if pn > 0 then
        node = self.pool[pn]
        self.pool[pn] = nil
        self.poolN = pn - 1
        node.minX, node.minY, node.minZ = minX, minY, minZ
        node.maxX, node.maxY, node.maxZ = maxX, maxY, maxZ
        node.depth, node.parent, node.children, node.n = depth, parent, nil, 0
    else
        node = {
            minX = minX, minY = minY, minZ = minZ,
            maxX = maxX, maxY = maxY, maxZ = maxZ,
            depth = depth, parent = parent, items = {}, n = 0,
        }
    end
    return node
end

local function RecycleNode(self, node)
    if node.children then
        local children = node.children
        for i = 1, 8 do RecycleNode(self, children[i]) end
        node.children = nil
    end
    for k in pairs(node.items) do node.items[k] = nil end
    node.parent, node.n = nil, 0
    local pn = self.poolN + 1
    self.pool[pn] = node
    self.poolN = pn
end

function SPATIAL.Octree(minPos, maxPos, capacity, maxDepth)
    local self = setmetatable({
        capacity = capacity or 8,
        maxDepth = maxDepth or 8,
        px = {}, py = {}, pz = {}, node = {}, n = 0,
        pool = {}, poolN = 0,
    }, Octree)
    self.root = AllocNode(self, minPos.x, minPos.y, minPos.z, maxPos.x, maxPos.y, maxPos.z, 0, nil)
    return self
end

local function ChildIndex(node, x, y, z)
    local mx, my, mz = (node.minX + node.maxX) * 0.5, (node.minY + node.maxY) * 0.5, (node.minZ + node.maxZ) * 0.5
    return 1 + (x >= mx and 1 or 0) + (y >= my and 2 or 0) + (z >= mz and 4 or 0)
end

local function Split(self, node)
    local mx, my, mz = (node.minX + node.maxX) * 0.5, (node.minY + node.maxY) * 0.5, (node.minZ + node.maxZ) * 0.5
    local children = {}
    for i = 0, 7 do
        local hx, hy, hz = i % 2 == 1, floor(i / 2) % 2 == 1, i >= 4
        children[i + 1] = AllocNode(self,
            hx and mx or node.minX, hy and my or node.minY, hz and mz or node.minZ,
            hx and node.maxX or mx, hy and node.maxY or my, hz and node.maxZ or mz,
            node.depth + 1, node)
    end
    node.children = children

    local items = node.items
    for item in pairs(items) do
        local child = children[ChildIndex(node, self.px[item], self.py[item], self.pz[item])]
        child.items[item] = true
        child.n = child.n + 1
        self.node[item] = child
        items[item] = nil
    end
    node.n = 0
end

local function Prune(self, node)
    local p = node.parent
    while p do
        local children = p.children
        for i = 1, 8 do
            local c = children[i]
            if c.children or c.n > 0 then return end
        end
        for i = 1, 8 do RecycleNode(self, children[i]) end
        p.children = nil
        p = p.parent
    end
end

local function InsertAt(self, node, item, x, y, z)
    while node.children do node = node.children[ChildIndex(node, x, y, z)] end

    node.items[item] = true
    node.n = node.n + 1
    self.node[item] = node

    if node.n > self.capacity and node.depth < self.maxDepth then Split(self, node) end
end

function Octree:Insert(item, x, y, z)
    if self.node[item] then self:Remove(item) end

    self.px[item], self.py[item], self.pz[item] = x, y, z
    InsertAt(self, self.root, item, x, y, z)
    self.n = self.n + 1
end

function Octree:Remove(item)
    local node = self.node[item]
    if not node then return false end

    node.items[item] = nil
    node.n = node.n - 1
    self.node[item] = nil
    self.px[item], self.py[item], self.pz[item] = nil, nil, nil
    self.n = self.n - 1
    if node.n == 0 then Prune(self, node) end
    return true
end

function Octree:Update(item, x, y, z)
    local node = self.node[item]
    if node and x >= node.minX and x < node.maxX and y >= node.minY and y < node.maxY and z >= node.minZ and z < node.maxZ then
        self.px[item], self.py[item], self.pz[item] = x, y, z
        return
    end
    self:Insert(item, x, y, z)
end

function Octree:Clear()
    local root = self.root
    if root.children then
        for i = 1, 8 do RecycleNode(self, root.children[i]) end
        root.children = nil
    end
    for k in pairs(root.items) do root.items[k] = nil end
    root.n = 0
    for k in pairs(self.node) do self.node[k] = nil end
    for k in pairs(self.px) do self.px[k], self.py[k], self.pz[k] = nil, nil, nil end
    self.n = 0
end

function Octree:Count()
    return self.n
end

local function BoxQuery(self, node, minX, minY, minZ, maxX, maxY, maxZ, out, count)
    if node.maxX < minX or node.minX > maxX or node.maxY < minY or node.minY > maxY or node.maxZ < minZ or node.minZ > maxZ then
        return count
    end

    if node.children then
        for i = 1, 8 do count = BoxQuery(self, node.children[i], minX, minY, minZ, maxX, maxY, maxZ, out, count) end
        return count
    end

    local px, py, pz = self.px, self.py, self.pz
    for item in pairs(node.items) do
        local x, y, z = px[item], py[item], pz[item]
        if x >= minX and x <= maxX and y >= minY and y <= maxY and z >= minZ and z <= maxZ then
            count = count + 1
            out[count] = item
        end
    end
    return count
end

function Octree:QueryBox(minX, minY, minZ, maxX, maxY, maxZ, out)
    out = out or {}
    local count = BoxQuery(self, self.root, minX, minY, minZ, maxX, maxY, maxZ, out, #out)
    return out, count
end

local function SphereQuery(self, node, x, y, z, r2, out, count)
    local cx = x < node.minX and node.minX or (x > node.maxX and node.maxX or x)
    local cy = y < node.minY and node.minY or (y > node.maxY and node.maxY or y)
    local cz = z < node.minZ and node.minZ or (z > node.maxZ and node.maxZ or z)
    local dx, dy, dz = cx - x, cy - y, cz - z
    if dx * dx + dy * dy + dz * dz > r2 then return count end

    if node.children then
        for i = 1, 8 do count = SphereQuery(self, node.children[i], x, y, z, r2, out, count) end
        return count
    end

    local px, py, pz = self.px, self.py, self.pz
    for item in pairs(node.items) do
        local ix, iy, iz = px[item] - x, py[item] - y, pz[item] - z
        if ix * ix + iy * iy + iz * iz <= r2 then
            count = count + 1
            out[count] = item
        end
    end
    return count
end

function Octree:Query(x, y, z, radius, out)
    out = out or {}
    local count = SphereQuery(self, self.root, x, y, z, radius * radius, out, #out)
    return out, count
end

local function NodeDist2(node, x, y, z)
    local dx = x < node.minX and (node.minX - x) or (x > node.maxX and (x - node.maxX) or 0)
    local dy = y < node.minY and (node.minY - y) or (y > node.maxY and (y - node.maxY) or 0)
    local dz = z < node.minZ and (node.minZ - z) or (z > node.maxZ and (z - node.maxZ) or 0)
    return dx * dx + dy * dy + dz * dz
end

local function NearestWalk(self, node, x, y, z, best, bestD2)
    if NodeDist2(node, x, y, z) > bestD2 then return best, bestD2 end

    if node.children then
        local children = node.children
        local first = ChildIndex(node, x, y, z)
        best, bestD2 = NearestWalk(self, children[first], x, y, z, best, bestD2)
        for i = 1, 8 do
            if i ~= first then
                best, bestD2 = NearestWalk(self, children[i], x, y, z, best, bestD2)
            end
        end
        return best, bestD2
    end

    local px, py, pz = self.px, self.py, self.pz
    for item in pairs(node.items) do
        local dx, dy, dz = px[item] - x, py[item] - y, pz[item] - z
        local d2 = dx * dx + dy * dy + dz * dz
        if d2 < bestD2 then best, bestD2 = item, d2 end
    end
    return best, bestD2
end

function Octree:Nearest(x, y, z, maxRadius)
    local limit = maxRadius and (maxRadius * maxRadius) or huge
    local best, bestD2 = NearestWalk(self, self.root, x, y, z, nil, limit)
    if not best then return end
    return best, sqrt(bestD2)
end
