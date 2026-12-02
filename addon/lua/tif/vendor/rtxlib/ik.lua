local IK, BONE, QUAT = rtxlib.ik, rtxlib.bone, rtxlib.quat
local Clamp01, Unit = rtxlib.math.Clamp01, rtxlib.math.Unit
local QuatFromRotation, QuatMul, QuatRotate, RotateOnto = QUAT.FromRotation, QUAT.Mul, QUAT.Rotate, QUAT.RotateOnto
local CopyBone = BONE.Copy
local sqrt = math.sqrt

local SOFT_STRETCH_START = 0.92

local function TwoBone(rx, ry, rz, tx, ty, tz, px, py, pz, upper, lower, stretch)
    local dx, dy, dz, reach = Unit(tx - rx, ty - ry, tz - rz)
    if reach < 1e-3 then dx, dy, dz, reach = 0, 0, -1, 1e-3 end

    local span = upper + lower
    stretch = stretch or 1
    if stretch > 1 and span > 0 then
        local scale = 1 + (stretch - 1) * Clamp01((reach / span - SOFT_STRETCH_START) / (stretch - SOFT_STRETCH_START))
        upper, lower, span = upper * scale, lower * scale, span * scale
    end

    if reach >= span then
        return rx + dx * upper, ry + dy * upper, rz + dz * upper, rx + dx * span, ry + dy * span, rz + dz * span
    end

    local dot = px * dx + py * dy + pz * dz
    local bx, by, bz, bend = Unit(px - dx * dot, py - dy * dot, pz - dz * dot)
    if bend == 0 then
        bx, by, bz, bend = Unit(-dy, dx, 0)
        if bend == 0 then bx, by, bz = 1, 0, 0 end
    end

    local cosA = (upper * upper + reach * reach - lower * lower) / (2 * upper * reach)
    cosA = cosA < -1 and -1 or (cosA > 1 and 1 or cosA)
    local along, out = upper * cosA, upper * sqrt(1 - cosA * cosA)

    return rx + dx * along + bx * out, ry + dy * along + by * out, rz + dz * along + bz * out, tx, ty, tz
end
IK.TwoBone = TwoBone

local ikUpper, ikLower, ikEnd, ikOut = Matrix(), Matrix(), Matrix(), Matrix()

local function ReadBone(mat)
    local m1, m2, m3, m4, m5, m6, m7, m8, m9, m10, m11, m12 = mat:Unpack()
    local sx = sqrt(m1 * m1 + m5 * m5 + m9 * m9)
    local sy = sqrt(m2 * m2 + m6 * m6 + m10 * m10)
    local sz = sqrt(m3 * m3 + m7 * m7 + m11 * m11)
    local x, y, z, w = QuatFromRotation(m1, m2, m3, m5, m6, m7, m9, m10, m11)

    return x, y, z, w, m4, m8, m12, sx, sy, sz
end

function IK.Solve(ent, upperBone, lowerBone, endBone, target, pole, stretch, endRot)
    if not CopyBone(ent, upperBone, ikUpper) or not CopyBone(ent, lowerBone, ikLower) or not CopyBone(ent, endBone, ikEnd) then
        return false
    end

    local ux, uy, uz, uw, rx, ry, rz, usx, usy, usz = ReadBone(ikUpper)
    local lx, ly, lz, lw, jx, jy, jz, lsx, lsy, lsz = ReadBone(ikLower)
    local _, _, _, _, ex, ey, ez = ReadBone(ikEnd)

    local dx1, dy1, dz1 = jx - rx, jy - ry, jz - rz
    local dx2, dy2, dz2 = ex - jx, ey - jy, ez - jz
    local upperLen = sqrt(dx1 * dx1 + dy1 * dy1 + dz1 * dz1)
    local lowerLen = sqrt(dx2 * dx2 + dy2 * dy2 + dz2 * dz2)
    if upperLen < 1e-4 or lowerLen < 1e-4 then return false end

    local px, py, pz
    if pole then
        px, py, pz = pole.x, pole.y, pole.z
    else
        px, py, pz = jx - (rx + ex) * 0.5, jy - (ry + ey) * 0.5, jz - (rz + ez) * 0.5
    end

    local kx, ky, kz, hx, hy, hz = TwoBone(rx, ry, rz, target.x, target.y, target.z, px, py, pz, upperLen, lowerLen, stretch)

    local nux, nuy, nuz, nuw = RotateOnto(ux, uy, uz, uw, jx - rx, jy - ry, jz - rz, kx - rx, ky - ry, kz - rz)
    local dx, dy, dz, dw = QuatMul(nux, nuy, nuz, nuw, -ux, -uy, -uz, uw)
    local nlx, nly, nlz, nlw = QuatMul(dx, dy, dz, dw, lx, ly, lz, lw)
    local cx, cy, cz = QuatRotate(dx, dy, dz, dw, ex - jx, ey - jy, ez - jz)
    nlx, nly, nlz, nlw = RotateOnto(nlx, nly, nlz, nlw, cx, cy, cz, hx - kx, hy - ky, hz - kz)

    QUAT.ToMatrix(ikOut, nux, nuy, nuz, nuw, rx, ry, rz, usx, usy, usz)
    BONE.ApplyDelta(ent, upperBone, ikOut, lowerBone)

    QUAT.ToMatrix(ikOut, nlx, nly, nlz, nlw, kx, ky, kz, lsx, lsy, lsz)
    BONE.ApplyDelta(ent, lowerBone, ikOut, endBone)

    if CopyBone(ent, endBone, ikOut) then
        if endRot then ikOut:Set(endRot) end
        ikOut:SetField(1, 4, hx)
        ikOut:SetField(2, 4, hy)
        ikOut:SetField(3, 4, hz)
        BONE.ApplyDelta(ent, endBone, ikOut)
    end

    return true
end
