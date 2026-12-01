local MATH = rtxlib.math
local sqrt = math.sqrt

local function Clamp01(x)
    return x < 0 and 0 or (x > 1 and 1 or x)
end
MATH.Clamp01 = Clamp01

local function Smoothstep(t)
    return t * t * (3 - 2 * t)
end
MATH.Smoothstep = Smoothstep

function MATH.Smoothstep01(t)
    return Smoothstep(Clamp01(t))
end

local function Unit(x, y, z)
    local len = sqrt(x * x + y * y + z * z)
    if len < 1e-6 then return 0, 0, 0, 0 end

    return x / len, y / len, z / len, len
end
MATH.Unit = Unit

local function RotateXYZ(vx, vy, vz, ax, ay, az, cos, sin)
    local dot = (ax * vx + ay * vy + az * vz) * (1 - cos)
    return vx * cos + (ay * vz - az * vy) * sin + ax * dot,
        vy * cos + (az * vx - ax * vz) * sin + ay * dot,
        vz * cos + (ax * vy - ay * vx) * sin + az * dot
end

local function TurnMatrix(mat, axis, cos, sin, pivot)
    local m11, m12, m13, m14, m21, m22, m23, m24, m31, m32, m33, m34 = mat:Unpack()
    local ax, ay, az = axis.x, axis.y, axis.z
    local px, py, pz = pivot.x, pivot.y, pivot.z

    m11, m21, m31 = RotateXYZ(m11, m21, m31, ax, ay, az, cos, sin)
    m12, m22, m32 = RotateXYZ(m12, m22, m32, ax, ay, az, cos, sin)
    m13, m23, m33 = RotateXYZ(m13, m23, m33, ax, ay, az, cos, sin)
    m14, m24, m34 = RotateXYZ(m14 - px, m24 - py, m34 - pz, ax, ay, az, cos, sin)

    mat:SetUnpacked(
        m11, m12, m13, m14 + px,
        m21, m22, m23, m24 + py,
        m31, m32, m33, m34 + pz,
        0, 0, 0, 1)
    return mat
end
MATH.RotateXYZ = RotateXYZ
MATH.TurnMatrix = TurnMatrix
