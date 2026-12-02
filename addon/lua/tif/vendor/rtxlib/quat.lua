--[[
    Copyright © 2026 Stephen Leitnick
    Copyright (c) 2023 tukars

    Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
    documentation files (the "Software"), to deal in the Software without restriction, including without limitation
    the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
    permit persons to whom the Software is furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all copies or substantial portions of
    the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO
    THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
    AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
    TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
    SOFTWARE.
]]

local QUAT = rtxlib.quat
local Unit = rtxlib.math.Unit
local sqrt, abs, exp, min, max = math.sqrt, math.abs, math.exp, math.min, math.max
local QUAT_EPSILON = 1e-5
local sin, cos, acos, atan2, rad, deg, log = math.sin, math.cos, math.acos, math.atan2, math.rad, math.deg, math.log

local function QuatDot(ax, ay, az, aw, bx, by, bz, bw)
    return ax * bx + ay * by + az * bz + aw * bw
end
QUAT.Dot = QuatDot

local function QuatNormalize(x, y, z, w)
    local len = sqrt(x * x + y * y + z * z + w * w)
    if len < QUAT_EPSILON then return 0, 0, 0, 1 end

    local inv = 1 / len
    return x * inv, y * inv, z * inv, w * inv
end
QUAT.Normalize = QuatNormalize

local function QuatMul(ax, ay, az, aw, bx, by, bz, bw)
    return aw * bx + ax * bw + ay * bz - az * by,
        aw * by + ay * bw + az * bx - ax * bz,
        aw * bz + az * bw + ax * by - ay * bx,
        aw * bw - ax * bx - ay * by - az * bz
end
QUAT.Mul = QuatMul

local function QuatInverse(x, y, z, w)
    local inv = 1 / (x * x + y * y + z * z + w * w)
    return -x * inv, -y * inv, -z * inv, w * inv
end
QUAT.Inverse = QuatInverse

local function QuatAxisAngle(ax, ay, az, angle)
    local s = sin(angle * 0.5)
    return ax * s, ay * s, az * s, cos(angle * 0.5)
end
QUAT.AxisAngle = QuatAxisAngle

local function QuatToAxisAngle(x, y, z, w)
    local scale = sqrt(x * x + y * y + z * z)
    if scale < QUAT_EPSILON or w > 1 or w < -1 then return 0, 0, 1, 0 end

    local inv = 1 / scale
    return x * inv, y * inv, z * inv, 2 * acos(w)
end
QUAT.ToAxisAngle = QuatToAxisAngle

local function QuatRotate(x, y, z, w, vx, vy, vz)
    local x2, y2, z2 = x * 2, y * 2, z * 2
    local xx, yy, zz = x * x2, y * y2, z * z2
    local xy, xz, yz = x * y2, x * z2, y * z2
    local wx, wy, wz = w * x2, w * y2, w * z2

    return (1 - (yy + zz)) * vx + (xy - wz) * vy + (xz + wy) * vz,
        (xy + wz) * vx + (1 - (xx + zz)) * vy + (yz - wx) * vz,
        (xz - wy) * vx + (yz + wx) * vy + (1 - (xx + yy)) * vz
end
QUAT.Rotate = QuatRotate

local function QuatSlerp(ax, ay, az, aw, bx, by, bz, bw, t)
    local cosOmega = ax * bx + ay * by + az * bz + aw * bw
    local flip = cosOmega < 0
    if flip then cosOmega = -cosOmega end

    local s1, s2
    if cosOmega > 1 - QUAT_EPSILON then
        s1, s2 = 1 - t, t
    else
        local omega = acos(cosOmega)
        local invSin = 1 / sin(omega)
        s1, s2 = sin((1 - t) * omega) * invSin, sin(t * omega) * invSin
    end
    if flip then s2 = -s2 end

    return s1 * ax + s2 * bx, s1 * ay + s2 * by, s1 * az + s2 * bz, s1 * aw + s2 * bw
end
QUAT.Slerp = QuatSlerp

local function QuatNlerp(ax, ay, az, aw, bx, by, bz, bw, t)
    if ax * bx + ay * by + az * bz + aw * bw < 0 then t = -t end
    local s = t < 0 and 1 + t or 1 - t

    return QuatNormalize(ax * s + bx * t, ay * s + by * t, az * s + bz * t, aw * s + bw * t)
end
QUAT.Nlerp = QuatNlerp

local function QuatAngle(ax, ay, az, aw, bx, by, bz, bw)
    local dot = min(abs(ax * bx + ay * by + az * bz + aw * bw), 1)
    return dot > 1 - QUAT_EPSILON and 0 or acos(dot) * 2
end
QUAT.Angle = QuatAngle

local function QuatFromBasis(m00, m01, m02, m10, m11, m12, m20, m21, m22)
    local trace = m00 + m11 + m22
    if trace > 0 then
        local s = sqrt(trace + 1) * 2
        local inv = 1 / s
        return (m21 - m12) * inv, (m02 - m20) * inv, (m10 - m01) * inv, 0.25 * s
    elseif m00 > m11 and m00 > m22 then
        local s = sqrt(1 + m00 - m11 - m22) * 2
        local inv = 1 / s
        return 0.25 * s, (m01 + m10) * inv, (m02 + m20) * inv, (m21 - m12) * inv
    elseif m11 > m22 then
        local s = sqrt(1 + m11 - m00 - m22) * 2
        local inv = 1 / s
        return (m01 + m10) * inv, 0.25 * s, (m12 + m21) * inv, (m02 - m20) * inv
    end

    local s = sqrt(1 + m22 - m00 - m11) * 2
    local inv = 1 / s
    return (m02 + m20) * inv, (m12 + m21) * inv, 0.25 * s, (m10 - m01) * inv
end

QUAT.FromBasis = QuatFromBasis

local function QuatFromRotation(m00, m01, m02, m10, m11, m12, m20, m21, m22)
    local fx, fy, fz = Unit(m00, m10, m20)
    local lx, ly, lz = Unit(m01, m11, m21)
    local ux, uy, uz = Unit(m02, m12, m22)

    return QuatFromBasis(fx, lx, ux, fy, ly, uy, fz, lz, uz)
end
QUAT.FromRotation = QuatFromRotation

local function QuatFromMatrix(mat)
    local m00, m01, m02, _, m10, m11, m12, _, m20, m21, m22 = mat:Unpack()
    return QuatFromRotation(m00, m01, m02, m10, m11, m12, m20, m21, m22)
end
QUAT.FromMatrix = QuatFromMatrix

local function QuatToRotation(x, y, z, w)
    local x2, y2, z2 = x * 2, y * 2, z * 2
    local xx, yy, zz = x * x2, y * y2, z * z2
    local xy, xz, yz = x * y2, x * z2, y * z2
    local wx, wy, wz = w * x2, w * y2, w * z2

    return 1 - (yy + zz), xy - wz, xz + wy,
        xy + wz, 1 - (xx + zz), yz - wx,
        xz - wy, yz + wx, 1 - (xx + yy)
end
QUAT.ToRotation = QuatToRotation

function QUAT.ToMatrix(out, x, y, z, w, tx, ty, tz, sx, sy, sz)
    local m00, m01, m02, m10, m11, m12, m20, m21, m22 = QuatToRotation(x, y, z, w)
    sx, sy, sz = sx or 1, sy or 1, sz or 1

    out:SetUnpacked(
        m00 * sx, m01 * sy, m02 * sz, tx or 0,
        m10 * sx, m11 * sy, m12 * sz, ty or 0,
        m20 * sx, m21 * sy, m22 * sz, tz or 0,
        0, 0, 0, 1)
    return out
end

local function QuatFromAngles(p, y, r)
    p, y, r = rad(p) * 0.5, rad(y) * 0.5, rad(r) * 0.5
    local sp, cp, sy, cy, sr, cr = sin(p), cos(p), sin(y), cos(y), sin(r), cos(r)

    return cy * cp * sr - sy * sp * cr,
        cy * sp * cr + sy * cp * sr,
        sy * cp * cr - cy * sp * sr,
        cy * cp * cr + sy * sp * sr
end
QUAT.FromAngles = QuatFromAngles

local function QuatToAngles(x, y, z, w)
    local m00, m01, _, m10, m11, _, m20, m21, m22 = QuatToRotation(x, y, z, w)
    local flat = sqrt(m00 * m00 + m10 * m10)

    if flat > 0.001 then
        return deg(atan2(-m20, flat)), deg(atan2(m10, m00)), deg(atan2(m21, m22))
    end

    return deg(atan2(-m20, flat)), deg(atan2(-m01, m11)), 0
end
QUAT.ToAngles = QuatToAngles

local function QuatLookRotation(fx, fy, fz, ux, uy, uz)
    fx, fy, fz = Unit(fx, fy, fz)
    ux, uy, uz = ux or 0, uy or 0, uz or 1

    local lx, ly, lz = Unit(uy * fz - uz * fy, uz * fx - ux * fz, ux * fy - uy * fx)
    if lx == 0 and ly == 0 and lz == 0 then lx, ly, lz = Unit(fz, 0, -fx) end
    ux, uy, uz = fy * lz - fz * ly, fz * lx - fx * lz, fx * ly - fy * lx

    return QuatFromRotation(fx, lx, ux, fy, ly, uy, fz, lz, uz)
end
QUAT.LookRotation = QuatLookRotation

local function QuatLog(x, y, z, w)
    local vv = x * x + y * y + z * z
    local mm = w * w + vv
    if mm <= 0 then return 0, 0, 0, -math.huge end
    if vv <= 0 then return 0, 0, 0, log(mm) * 0.5 end

    local m = sqrt(mm)
    local s = acos(w / m) / sqrt(vv)
    return x * s, y * s, z * s, log(m)
end
QUAT.Log = QuatLog

local function QuatExp(x, y, z, w)
    local m = exp(w)
    local vv = x * x + y * y + z * z
    if vv <= 0 then return 0, 0, 0, m end

    local v = sqrt(vv)
    local s = m * sin(v) / v
    return x * s, y * s, z * s, m * cos(v)
end
QUAT.Exp = QuatExp

local function QuatPow(x, y, z, w, power)
    if power == -1 then return QuatInverse(x, y, z, w) end

    local im = x * x + y * y + z * z
    local mag = sqrt(w * w + im)
    local imLen = sqrt(im)
    local outMag = mag ^ power
    if imLen <= QUAT_EPSILON * mag then return 0, 0, 0, outMag end

    local angle = power * atan2(imLen, w)
    local s = outMag * sin(angle) / imLen
    return x * s, y * s, z * s, outMag * cos(angle)
end
QUAT.Pow = QuatPow

local function QuatDifference(ax, ay, az, aw, bx, by, bz, bw)
    if ax * bx + ay * by + az * bz + aw * bw < 0 then ax, ay, az, aw = -ax, -ay, -az, -aw end

    local ix, iy, iz, iw = QuatInverse(ax, ay, az, aw)
    return QuatMul(ix, iy, iz, iw, bx, by, bz, bw)
end
QUAT.Difference = QuatDifference

local function QuatToRotationVector(x, y, z, w)
    local ax, ay, az, angle = QuatToAxisAngle(x, y, z, w)
    return ax * angle, ay * angle, az * angle
end
QUAT.ToRotationVector = QuatToRotationVector

function QUAT.AngularVelocity(ax, ay, az, aw, bx, by, bz, bw, dt)
    if dt <= 0 then return 0, 0, 0 end

    local vx, vy, vz = QuatToRotationVector(QuatDifference(ax, ay, az, aw, bx, by, bz, bw))
    local inv = 1 / dt
    return vx * inv, vy * inv, vz * inv
end

function QUAT.Integrate(x, y, z, w, rx, ry, rz, dt)
    x, y, z, w = QuatNormalize(x, y, z, w)

    local ax, ay, az, angle = Unit(rx * dt, ry * dt, rz * dt)
    if angle <= 0 then return x, y, z, w end

    local qx, qy, qz, qw = QuatAxisAngle(ax, ay, az, angle)
    return QuatNormalize(QuatMul(x, y, z, w, qx, qy, qz, qw))
end

local Quaternion = {}
Quaternion.__index = Quaternion

local function NewQuat(x, y, z, w)
    return setmetatable({ X = x, Y = y, Z = z, W = w }, Quaternion)
end

local QOBJ = {
    new = NewQuat,
    identity = NewQuat(0, 0, 0, 1),
}
rtxlib.Quaternion = QOBJ

function QOBJ.axisAngle(axis, angle)
    local ax, ay, az = Unit(axis.x, axis.y, axis.z)
    return NewQuat(QuatAxisAngle(ax, ay, az, angle))
end

function QOBJ.angles(ang)
    return NewQuat(QuatFromAngles(ang.p, ang.y, ang.r))
end

function QOBJ.lookRotation(forward, up)
    if up then return NewQuat(QuatLookRotation(forward.x, forward.y, forward.z, up.x, up.y, up.z)) end
    return NewQuat(QuatLookRotation(forward.x, forward.y, forward.z))
end

function QOBJ.matrix(mat)
    return NewQuat(QuatFromMatrix(mat))
end

local function QuatFromTo(ax, ay, az, bx, by, bz)
    ax, ay, az = Unit(ax, ay, az)
    bx, by, bz = Unit(bx, by, bz)

    local dot = ax * bx + ay * by + az * bz
    if dot >= 1 - QUAT_EPSILON then return 0, 0, 0, 1 end
    if dot <= -1 + QUAT_EPSILON then
        local px, py, pz
        if abs(ax) > abs(az) then
            px, py, pz = Unit(-ay, ax, 0)
        else
            px, py, pz = Unit(0, -az, ay)
        end
        return px, py, pz, 0
    end

    return QuatNormalize(ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx, 1 + dot)
end
QUAT.FromTo = QuatFromTo

function QOBJ.fromTo(from, to)
    return NewQuat(QuatFromTo(from.x, from.y, from.z, to.x, to.y, to.z))
end

function QOBJ.IsQuaternion(value)
    return getmetatable(value) == Quaternion
end

function Quaternion:Unpack()
    return self.X, self.Y, self.Z, self.W
end

function Quaternion:Dot(other)
    return QuatDot(self.X, self.Y, self.Z, self.W, other.X, other.Y, other.Z, other.W)
end

function Quaternion:Slerp(other, t)
    return NewQuat(QuatSlerp(self.X, self.Y, self.Z, self.W, other.X, other.Y, other.Z, other.W, t))
end

function Quaternion:Nlerp(other, t)
    return NewQuat(QuatNlerp(self.X, self.Y, self.Z, self.W, other.X, other.Y, other.Z, other.W, t))
end

function Quaternion:Angle(other)
    return QuatAngle(self.X, self.Y, self.Z, self.W, other.X, other.Y, other.Z, other.W)
end

function Quaternion:RotateTowards(other, maxRadiansDelta)
    local angle = self:Angle(other)
    if angle == 0 then return self end

    return self:Slerp(other, min(maxRadiansDelta / angle, 1))
end

function Quaternion:ToMatrix(pos, out)
    out = out or Matrix()
    if pos then return QUAT.ToMatrix(out, self.X, self.Y, self.Z, self.W, pos.x, pos.y, pos.z) end

    return QUAT.ToMatrix(out, self.X, self.Y, self.Z, self.W)
end

function Quaternion:ToAngles()
    return Angle(QuatToAngles(self.X, self.Y, self.Z, self.W))
end

function Quaternion:ToAxisAngle()
    local ax, ay, az, angle = QuatToAxisAngle(self.X, self.Y, self.Z, self.W)
    return Vector(ax, ay, az), angle
end

function Quaternion:Inverse()
    return NewQuat(QuatInverse(self.X, self.Y, self.Z, self.W))
end

function Quaternion:Conjugate()
    return NewQuat(-self.X, -self.Y, -self.Z, self.W)
end

function Quaternion:Normalize()
    return NewQuat(QuatNormalize(self.X, self.Y, self.Z, self.W))
end

function Quaternion:Magnitude()
    return sqrt(self:Dot(self))
end

function Quaternion:SqrMagnitude()
    return self:Dot(self)
end

function Quaternion:Log()
    return NewQuat(QuatLog(self.X, self.Y, self.Z, self.W))
end

function Quaternion:Exp()
    return NewQuat(QuatExp(self.X, self.Y, self.Z, self.W))
end

function Quaternion:Pow(power)
    return NewQuat(QuatPow(self.X, self.Y, self.Z, self.W, power))
end

function Quaternion:Difference(other)
    return NewQuat(QuatDifference(self.X, self.Y, self.Z, self.W, other.X, other.Y, other.Z, other.W))
end

function Quaternion:AngularVelocity(other, dt)
    return Vector(QUAT.AngularVelocity(self.X, self.Y, self.Z, self.W, other.X, other.Y, other.Z, other.W, dt))
end

function Quaternion:Integrate(rate, dt)
    return NewQuat(QUAT.Integrate(self.X, self.Y, self.Z, self.W, rate.x, rate.y, rate.z, dt))
end

function Quaternion:Rotate(vec)
    return Vector(QuatRotate(self.X, self.Y, self.Z, self.W, vec.x, vec.y, vec.z))
end

function Quaternion.__mul(a, b)
    if getmetatable(b) == Quaternion then
        return NewQuat(QuatMul(a.X, a.Y, a.Z, a.W, b.X, b.Y, b.Z, b.W))
    end
    if isvector(b) then return a:Rotate(b) end

    error("cannot multiply a quaternion with " .. type(b), 2)
end

function Quaternion.__pow(self, power)
    return self:Pow(power)
end

function Quaternion.__unm(self)
    return NewQuat(-self.X, -self.Y, -self.Z, -self.W)
end

function Quaternion.__eq(a, b)
    return a.X == b.X and a.Y == b.Y and a.Z == b.Z and a.W == b.W
end

function Quaternion.__tostring(self)
    return string.format("Quaternion(%g, %g, %g, %g)", self.X, self.Y, self.Z, self.W)
end

local function RotateOnto(x, y, z, w, fx, fy, fz, tx, ty, tz)
    fx, fy, fz = Unit(fx, fy, fz)
    tx, ty, tz = Unit(tx, ty, tz)

    local cos = fx * tx + fy * ty + fz * tz
    local ax, ay, az, sin = Unit(fy * tz - fz * ty, fz * tx - fx * tz, fx * ty - fy * tx)
    if sin < 1e-6 then
        if cos > 0 then return x, y, z, w end
        ax, ay, az = QuatRotate(x, y, z, w, 0, 0, 1)
        sin = 0
    end

    local qx, qy, qz, qw = QuatAxisAngle(ax, ay, az, atan2(sin, cos))
    return QuatMul(qx, qy, qz, qw, x, y, z, w)
end
QUAT.RotateOnto = RotateOnto

local function QuatSwingTwist(x, y, z, w, ax, ay, az)
    local dot = x * ax + y * ay + z * az
    local tx, ty, tz, tw = ax * dot, ay * dot, az * dot, w
    local len = sqrt(tx * tx + ty * ty + tz * tz + tw * tw)
    if len < QUAT_EPSILON then
        tx, ty, tz, tw = 0, 0, 0, 1
    else
        local inv = 1 / len
        tx, ty, tz, tw = tx * inv, ty * inv, tz * inv, tw * inv
    end
    local sx, sy, sz, sw = QuatMul(x, y, z, w, -tx, -ty, -tz, tw)
    return sx, sy, sz, sw, tx, ty, tz, tw
end
QUAT.SwingTwist = QuatSwingTwist

function Quaternion:SwingTwist(axis)
    local ax, ay, az = Unit(axis.x, axis.y, axis.z)
    local sx, sy, sz, sw, tx, ty, tz, tw = QuatSwingTwist(self.X, self.Y, self.Z, self.W, ax, ay, az)
    return NewQuat(sx, sy, sz, sw), NewQuat(tx, ty, tz, tw)
end
