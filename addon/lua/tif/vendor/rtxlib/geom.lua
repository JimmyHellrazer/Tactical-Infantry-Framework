local GEOM = rtxlib.geom
local sqrt, abs, min, max, tan, rad, huge = math.sqrt, math.abs, math.min, math.max, math.tan, math.rad, math.huge

local EPS = 1e-9

function GEOM.RayPlane(ox, oy, oz, dx, dy, dz, px, py, pz, nx, ny, nz)
    local denom = dx * nx + dy * ny + dz * nz
    if abs(denom) < EPS then return end

    local t = ((px - ox) * nx + (py - oy) * ny + (pz - oz) * nz) / denom
    if t < 0 then return end
    return t
end

local function RaySphere(ox, oy, oz, dx, dy, dz, cx, cy, cz, radius)
    local ocx, ocy, ocz = ox - cx, oy - cy, oz - cz
    local a = dx * dx + dy * dy + dz * dz
    if a < EPS then return end

    local b = ocx * dx + ocy * dy + ocz * dz
    local c = ocx * ocx + ocy * ocy + ocz * ocz - radius * radius
    local disc = b * b - a * c
    if disc < 0 then return end

    local s = sqrt(disc)
    local inv = 1 / a
    local t1, t2 = (-b - s) * inv, (-b + s) * inv
    if t2 < 0 then return end
    return t1 > 0 and t1 or 0, t2
end
GEOM.RaySphere = RaySphere

local function RayAABB(ox, oy, oz, dx, dy, dz, minX, minY, minZ, maxX, maxY, maxZ)
    local tMin, tMax = -huge, huge

    if abs(dx) < EPS then
        if ox < minX or ox > maxX then return end
    else
        local inv = 1 / dx
        local t1, t2 = (minX - ox) * inv, (maxX - ox) * inv
        if t1 > t2 then t1, t2 = t2, t1 end
        if t1 > tMin then tMin = t1 end
        if t2 < tMax then tMax = t2 end
        if tMin > tMax then return end
    end

    if abs(dy) < EPS then
        if oy < minY or oy > maxY then return end
    else
        local inv = 1 / dy
        local t1, t2 = (minY - oy) * inv, (maxY - oy) * inv
        if t1 > t2 then t1, t2 = t2, t1 end
        if t1 > tMin then tMin = t1 end
        if t2 < tMax then tMax = t2 end
        if tMin > tMax then return end
    end

    if abs(dz) < EPS then
        if oz < minZ or oz > maxZ then return end
    else
        local inv = 1 / dz
        local t1, t2 = (minZ - oz) * inv, (maxZ - oz) * inv
        if t1 > t2 then t1, t2 = t2, t1 end
        if t1 > tMin then tMin = t1 end
        if t2 < tMax then tMax = t2 end
        if tMin > tMax then return end
    end

    if tMax < 0 then return end
    return tMin > 0 and tMin or 0, tMax
end
GEOM.RayAABB = RayAABB

function GEOM.RayOBB(ox, oy, oz, dx, dy, dz, mat, minX, minY, minZ, maxX, maxY, maxZ)
    local m1, m2, m3, m4 = mat[1], mat[2], mat[3], mat[4]
    local m5, m6, m7, m8 = mat[5], mat[6], mat[7], mat[8]
    local m9, m10, m11, m12 = mat[9], mat[10], mat[11], mat[12]

    local sx = m1 * m1 + m5 * m5 + m9 * m9
    local sy = m2 * m2 + m6 * m6 + m10 * m10
    local sz = m3 * m3 + m7 * m7 + m11 * m11
    if sx < EPS or sy < EPS or sz < EPS then return end

    local rx, ry, rz = ox - m4, oy - m8, oz - m12
    local lox = (rx * m1 + ry * m5 + rz * m9) / sx
    local loy = (rx * m2 + ry * m6 + rz * m10) / sy
    local loz = (rx * m3 + ry * m7 + rz * m11) / sz

    local ldx = (dx * m1 + dy * m5 + dz * m9) / sx
    local ldy = (dx * m2 + dy * m6 + dz * m10) / sy
    local ldz = (dx * m3 + dy * m7 + dz * m11) / sz

    return RayAABB(lox, loy, loz, ldx, ldy, ldz, minX, minY, minZ, maxX, maxY, maxZ)
end

local function ClosestPointSegment(px, py, pz, ax, ay, az, bx, by, bz)
    local abx, aby, abz = bx - ax, by - ay, bz - az
    local denom = abx * abx + aby * aby + abz * abz
    local t
    if denom < EPS then
        t = 0
    else
        t = ((px - ax) * abx + (py - ay) * aby + (pz - az) * abz) / denom
        t = t < 0 and 0 or (t > 1 and 1 or t)
    end
    local cx, cy, cz = ax + abx * t, ay + aby * t, az + abz * t
    local dx, dy, dz = px - cx, py - cy, pz - cz
    return cx, cy, cz, t, dx * dx + dy * dy + dz * dz
end
GEOM.ClosestPointSegment = ClosestPointSegment

function GEOM.RayCapsule(ox, oy, oz, dx, dy, dz, ax, ay, az, bx, by, bz, radius)
    local dLen = sqrt(dx * dx + dy * dy + dz * dz)
    if dLen < EPS then return end

    local _, _, _, _, startD2 = ClosestPointSegment(ox, oy, oz, ax, ay, az, bx, by, bz)
    if startD2 <= radius * radius then return 0 end

    local invD = 1 / dLen
    local rdx, rdy, rdz = dx * invD, dy * invD, dz * invD

    local bax, bay, baz = bx - ax, by - ay, bz - az
    local baba = bax * bax + bay * bay + baz * baz
    if baba < EPS then
        local t = RaySphere(ox, oy, oz, dx, dy, dz, ax, ay, az, radius)
        return t
    end

    local oax, oay, oaz = ox - ax, oy - ay, oz - az
    local bard = bax * rdx + bay * rdy + baz * rdz
    local baoa = bax * oax + bay * oay + baz * oaz
    local rdoa = rdx * oax + rdy * oay + rdz * oaz
    local oaoa = oax * oax + oay * oay + oaz * oaz

    local a = baba - bard * bard
    if a < EPS then
        local t1 = RaySphere(ox, oy, oz, dx, dy, dz, ax, ay, az, radius)
        local t2 = RaySphere(ox, oy, oz, dx, dy, dz, bx, by, bz, radius)
        if t1 and t2 then return min(t1, t2) end
        return t1 or t2
    end

    local b = baba * rdoa - baoa * bard
    local c = baba * oaoa - baoa * baoa - radius * radius * baba
    local h = b * b - a * c
    if h < 0 then return end

    local t = (-b - sqrt(h)) / a
    local y = baoa + t * bard
    if y > 0 and y < baba then
        if t >= 0 then return t * invD end
        return
    end

    local ocx, ocy, ocz
    if y <= 0 then
        ocx, ocy, ocz = oax, oay, oaz
    else
        ocx, ocy, ocz = ox - bx, oy - by, oz - bz
    end
    local cb = rdx * ocx + rdy * ocy + rdz * ocz
    local cc = ocx * ocx + ocy * ocy + ocz * ocz - radius * radius
    local ch = cb * cb - cc
    if ch < 0 then return end

    local ct = -cb - sqrt(ch)
    if ct < 0 then return end
    return ct * invD
end

function GEOM.RayTriangle(ox, oy, oz, dx, dy, dz, ax, ay, az, bx, by, bz, cx, cy, cz, cull)
    local e1x, e1y, e1z = bx - ax, by - ay, bz - az
    local e2x, e2y, e2z = cx - ax, cy - ay, cz - az

    local px = dy * e2z - dz * e2y
    local py = dz * e2x - dx * e2z
    local pz = dx * e2y - dy * e2x
    local det = e1x * px + e1y * py + e1z * pz

    if cull then
        if det < EPS then return end
    else
        if abs(det) < EPS then return end
    end

    local invDet = 1 / det
    local tx, ty, tz = ox - ax, oy - ay, oz - az
    local u = (tx * px + ty * py + tz * pz) * invDet
    if u < 0 or u > 1 then return end

    local qx = ty * e1z - tz * e1y
    local qy = tz * e1x - tx * e1z
    local qz = tx * e1y - ty * e1x
    local v = (dx * qx + dy * qy + dz * qz) * invDet
    if v < 0 or u + v > 1 then return end

    local t = (e2x * qx + e2y * qy + e2z * qz) * invDet
    if t < 0 then return end
    return t, u, v
end

function GEOM.ClosestPointAABB(px, py, pz, minX, minY, minZ, maxX, maxY, maxZ)
    local cx = px < minX and minX or (px > maxX and maxX or px)
    local cy = py < minY and minY or (py > maxY and maxY or py)
    local cz = pz < minZ and minZ or (pz > maxZ and maxZ or pz)
    local dx, dy, dz = px - cx, py - cy, pz - cz
    return cx, cy, cz, dx * dx + dy * dy + dz * dz
end

function GEOM.ClosestPointTriangle(px, py, pz, ax, ay, az, bx, by, bz, cx, cy, cz)
    local abx, aby, abz = bx - ax, by - ay, bz - az
    local acx, acy, acz = cx - ax, cy - ay, cz - az
    local apx, apy, apz = px - ax, py - ay, pz - az

    local d1 = abx * apx + aby * apy + abz * apz
    local d2 = acx * apx + acy * apy + acz * apz
    if d1 <= 0 and d2 <= 0 then
        return ax, ay, az, apx * apx + apy * apy + apz * apz
    end

    local bpx, bpy, bpz = px - bx, py - by, pz - bz
    local d3 = abx * bpx + aby * bpy + abz * bpz
    local d4 = acx * bpx + acy * bpy + acz * bpz
    if d3 >= 0 and d4 <= d3 then
        return bx, by, bz, bpx * bpx + bpy * bpy + bpz * bpz
    end

    local vc = d1 * d4 - d3 * d2
    if vc <= 0 and d1 >= 0 and d3 <= 0 then
        local v = d1 / (d1 - d3)
        local qx, qy, qz = ax + abx * v, ay + aby * v, az + abz * v
        local dx, dy, dz = px - qx, py - qy, pz - qz
        return qx, qy, qz, dx * dx + dy * dy + dz * dz
    end

    local cpx, cpy, cpz = px - cx, py - cy, pz - cz
    local d5 = abx * cpx + aby * cpy + abz * cpz
    local d6 = acx * cpx + acy * cpy + acz * cpz
    if d6 >= 0 and d5 <= d6 then
        return cx, cy, cz, cpx * cpx + cpy * cpy + cpz * cpz
    end

    local vb = d5 * d2 - d1 * d6
    if vb <= 0 and d2 >= 0 and d6 <= 0 then
        local w = d2 / (d2 - d6)
        local qx, qy, qz = ax + acx * w, ay + acy * w, az + acz * w
        local dx, dy, dz = px - qx, py - qy, pz - qz
        return qx, qy, qz, dx * dx + dy * dy + dz * dz
    end

    local va = d3 * d6 - d5 * d4
    if va <= 0 and (d4 - d3) >= 0 and (d5 - d6) >= 0 then
        local w = (d4 - d3) / ((d4 - d3) + (d5 - d6))
        local qx, qy, qz = bx + (cx - bx) * w, by + (cy - by) * w, bz + (cz - bz) * w
        local dx, dy, dz = px - qx, py - qy, pz - qz
        return qx, qy, qz, dx * dx + dy * dy + dz * dz
    end

    local denom = 1 / (va + vb + vc)
    local v, w = vb * denom, vc * denom
    local qx, qy, qz = ax + abx * v + acx * w, ay + aby * v + acy * w, az + abz * v + acz * w
    local dx, dy, dz = px - qx, py - qy, pz - qz
    return qx, qy, qz, dx * dx + dy * dy + dz * dz
end

local function Clamp01(x)
    return x < 0 and 0 or (x > 1 and 1 or x)
end

local function SegmentSegment(p1x, p1y, p1z, q1x, q1y, q1z, p2x, p2y, p2z, q2x, q2y, q2z)
    local d1x, d1y, d1z = q1x - p1x, q1y - p1y, q1z - p1z
    local d2x, d2y, d2z = q2x - p2x, q2y - p2y, q2z - p2z
    local rx, ry, rz = p1x - p2x, p1y - p2y, p1z - p2z

    local a = d1x * d1x + d1y * d1y + d1z * d1z
    local e = d2x * d2x + d2y * d2y + d2z * d2z
    local f = d2x * rx + d2y * ry + d2z * rz

    local s, t
    if a <= EPS and e <= EPS then
        s, t = 0, 0
    elseif a <= EPS then
        s, t = 0, Clamp01(f / e)
    else
        local c = d1x * rx + d1y * ry + d1z * rz
        if e <= EPS then
            t, s = 0, Clamp01(-c / a)
        else
            local b = d1x * d2x + d1y * d2y + d1z * d2z
            local denom = a * e - b * b
            if denom ~= 0 then
                s = Clamp01((b * f - c * e) / denom)
            else
                s = 0
            end
            t = (b * s + f) / e
            if t < 0 then
                t = 0
                s = Clamp01(-c / a)
            elseif t > 1 then
                t = 1
                s = Clamp01((b - c) / a)
            end
        end
    end

    local c1x, c1y, c1z = p1x + d1x * s, p1y + d1y * s, p1z + d1z * s
    local c2x, c2y, c2z = p2x + d2x * t, p2y + d2y * t, p2z + d2z * t
    local dx, dy, dz = c1x - c2x, c1y - c2y, c1z - c2z
    return c1x, c1y, c1z, c2x, c2y, c2z, s, t, dx * dx + dy * dy + dz * dz
end
GEOM.SegmentSegment = SegmentSegment

function GEOM.AABBOverlap(aMinX, aMinY, aMinZ, aMaxX, aMaxY, aMaxZ, bMinX, bMinY, bMinZ, bMaxX, bMaxY, bMaxZ)
    return aMinX <= bMaxX and aMaxX >= bMinX
        and aMinY <= bMaxY and aMaxY >= bMinY
        and aMinZ <= bMaxZ and aMaxZ >= bMinZ
end

function GEOM.SphereAABB(cx, cy, cz, radius, minX, minY, minZ, maxX, maxY, maxZ)
    local qx = cx < minX and minX or (cx > maxX and maxX or cx)
    local qy = cy < minY and minY or (cy > maxY and maxY or cy)
    local qz = cz < minZ and minZ or (cz > maxZ and maxZ or cz)
    local dx, dy, dz = cx - qx, cy - qy, cz - qz
    return dx * dx + dy * dy + dz * dz <= radius * radius
end

function GEOM.CapsuleSphere(ax, ay, az, bx, by, bz, r1, cx, cy, cz, r2)
    local _, _, _, _, d2 = ClosestPointSegment(cx, cy, cz, ax, ay, az, bx, by, bz)
    local r = r1 + r2
    return d2 <= r * r
end

function GEOM.CapsuleCapsule(a1x, a1y, a1z, b1x, b1y, b1z, r1, a2x, a2y, a2z, b2x, b2y, b2z, r2)
    local _, _, _, _, _, _, _, _, d2 = SegmentSegment(a1x, a1y, a1z, b1x, b1y, b1z, a2x, a2y, a2z, b2x, b2y, b2z)
    local r = r1 + r2
    return d2 <= r * r
end

local Frustum = {}
Frustum.__index = Frustum

function GEOM.Frustum()
    return setmetatable({ p = {
        0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0,
    } }, Frustum)
end

function Frustum:SetPlane(index, nx, ny, nz, d)
    local p = self.p
    local o = (index - 1) * 4
    p[o + 1], p[o + 2], p[o + 3], p[o + 4] = nx, ny, nz, d
end

function Frustum:SetPerspective(ox, oy, oz, fx, fy, fz, rx, ry, rz, ux, uy, uz, fovDeg, aspect, near, far)
    local p = self.p
    local halfW = tan(rad(fovDeg) * 0.5)
    local halfH = halfW / aspect
    local invW = 1 / sqrt(halfW * halfW + 1)
    local invH = 1 / sqrt(halfH * halfH + 1)

    local fo = fx * ox + fy * oy + fz * oz
    p[1], p[2], p[3], p[4] = fx, fy, fz, -fo - near
    p[5], p[6], p[7], p[8] = -fx, -fy, -fz, fo + far

    local lnx, lny, lnz = (halfW * fx + rx) * invW, (halfW * fy + ry) * invW, (halfW * fz + rz) * invW
    p[9], p[10], p[11], p[12] = lnx, lny, lnz, -(lnx * ox + lny * oy + lnz * oz)

    local rnx, rny, rnz = (halfW * fx - rx) * invW, (halfW * fy - ry) * invW, (halfW * fz - rz) * invW
    p[13], p[14], p[15], p[16] = rnx, rny, rnz, -(rnx * ox + rny * oy + rnz * oz)

    local tnx, tny, tnz = (halfH * fx - ux) * invH, (halfH * fy - uy) * invH, (halfH * fz - uz) * invH
    p[17], p[18], p[19], p[20] = tnx, tny, tnz, -(tnx * ox + tny * oy + tnz * oz)

    local bnx, bny, bnz = (halfH * fx + ux) * invH, (halfH * fy + uy) * invH, (halfH * fz + uz) * invH
    p[21], p[22], p[23], p[24] = bnx, bny, bnz, -(bnx * ox + bny * oy + bnz * oz)
    return self
end

function Frustum:Point(x, y, z)
    local p = self.p
    for i = 0, 20, 4 do
        if p[i + 1] * x + p[i + 2] * y + p[i + 3] * z + p[i + 4] < 0 then return false end
    end
    return true
end

function Frustum:Sphere(x, y, z, radius)
    local p = self.p
    local negR = -radius
    for i = 0, 20, 4 do
        if p[i + 1] * x + p[i + 2] * y + p[i + 3] * z + p[i + 4] < negR then return false end
    end
    return true
end

function Frustum:AABB(minX, minY, minZ, maxX, maxY, maxZ)
    local p = self.p
    for i = 0, 20, 4 do
        local nx, ny, nz = p[i + 1], p[i + 2], p[i + 3]
        local px = nx >= 0 and maxX or minX
        local py = ny >= 0 and maxY or minY
        local pz = nz >= 0 and maxZ or minZ
        if nx * px + ny * py + nz * pz + p[i + 4] < 0 then return false end
    end
    return true
end

function GEOM.PointInRect(px, py, x, y, w, h)
    return px >= x and py >= y and px <= x + w and py <= y + h
end

function GEOM.RectOverlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by
end

function GEOM.RectIntersect(ax, ay, aw, ah, bx, by, bw, bh)
    local x1 = ax > bx and ax or bx
    local y1 = ay > by and ay or by
    local x2 = (ax + aw) < (bx + bw) and (ax + aw) or (bx + bw)
    local y2 = (ay + ah) < (by + bh) and (ay + ah) or (by + bh)
    if x2 <= x1 or y2 <= y1 then return end
    return x1, y1, x2 - x1, y2 - y1
end

function GEOM.PointInPoly(px, py, verts, n)
    n = n or #verts
    local inside = false
    local jx, jy = verts[n - 1], verts[n]
    for i = 1, n, 2 do
        local ix, iy = verts[i], verts[i + 1]
        if (iy > py) ~= (jy > py) and px < (jx - ix) * (py - iy) / (jy - iy) + ix then
            inside = not inside
        end
        jx, jy = ix, iy
    end
    return inside
end

function GEOM.SegmentIntersect2D(ax, ay, bx, by, cx, cy, dx, dy)
    local rx, ry = bx - ax, by - ay
    local sx, sy = dx - cx, dy - cy
    local denom = rx * sy - ry * sx
    if abs(denom) < EPS then return end

    local qpx, qpy = cx - ax, cy - ay
    local inv = 1 / denom
    local t = (qpx * sy - qpy * sx) * inv
    if t < 0 or t > 1 then return end

    local u = (qpx * ry - qpy * rx) * inv
    if u < 0 or u > 1 then return end

    return ax + rx * t, ay + ry * t, t, u
end
