local BUF = rtxlib.buf
local sbyte, schar, sfind, ssub, tconcat = string.byte, string.char, string.find, string.sub, table.concat
local band, bor, lshift, rshift, arshift = bit.band, bit.bor, bit.lshift, bit.rshift, bit.arshift
local floor, frexp, ldexp, min, huge = math.floor, math.frexp, math.ldexp, math.min, math.huge

local TWO32 = 4294967296
local TWO52 = 4503599627370496

local CHAR = {}
for i = 0, 255 do CHAR[i] = schar(i) end

local POW2 = {}
for i = 0, 32 do POW2[i] = 2 ^ i end

local MASK = {}
for i = 0, 8 do MASK[i] = lshift(1, i) - 1 end

local function ReadU8(data, offset)
    return sbyte(data, offset + 1) or 0
end

local function ReadI8(data, offset)
    local b = sbyte(data, offset + 1) or 0
    return b >= 128 and b - 256 or b
end

local function ReadU16(data, offset)
    local b0, b1 = sbyte(data, offset + 1, offset + 2)
    if not b1 then return 0 end
    return b0 + b1 * 256
end

local function ReadI16(data, offset)
    local b0, b1 = sbyte(data, offset + 1, offset + 2)
    if not b1 then return 0 end
    return arshift(lshift(bor(b0, lshift(b1, 8)), 16), 16)
end

local function ReadU32(data, offset)
    local b0, b1, b2, b3 = sbyte(data, offset + 1, offset + 4)
    if not b3 then return 0 end
    return b0 + b1 * 256 + b2 * 65536 + b3 * 16777216
end

local function ReadI32(data, offset)
    local b0, b1, b2, b3 = sbyte(data, offset + 1, offset + 4)
    if not b3 then return 0 end
    return bor(b0, lshift(b1, 8), lshift(b2, 16), lshift(b3, 24))
end

local function ReadF32(data, offset)
    local b0, b1, b2, b3 = sbyte(data, offset + 1, offset + 4)
    if not b3 then return 0 end
    local bits = bor(b0, lshift(b1, 8), lshift(b2, 16), lshift(b3, 24))
    local e = band(rshift(bits, 23), 0xFF)
    local m = band(bits, 0x7FFFFF)
    local v
    if e == 0 then
        if m == 0 then return bits < 0 and -0.0 or 0.0 end
        v = ldexp(m, -149)
    elseif e == 255 then
        if m ~= 0 then return 0 / 0 end
        v = huge
    else
        v = ldexp(m + 0x800000, e - 150)
    end
    return bits < 0 and -v or v
end

local function ReadF64(data, offset)
    local b0, b1, b2, b3, b4, b5, b6, b7 = sbyte(data, offset + 1, offset + 8)
    if not b7 then return 0 end
    local sign = b7 >= 128 and -1 or 1
    local e = band(b7, 0x7F) * 16 + rshift(b6, 4)
    local m = (((((band(b6, 0x0F) * 256 + b5) * 256 + b4) * 256 + b3) * 256 + b2) * 256 + b1) * 256 + b0
    if e == 0 then
        if m == 0 then return sign < 0 and -0.0 or 0.0 end
        return sign * ldexp(m, -1074)
    elseif e == 2047 then
        if m ~= 0 then return 0 / 0 end
        return sign * huge
    end
    return sign * ldexp(m + TWO52, e - 1075)
end

local function ReadCString(data, offset)
    local stop = sfind(data, "\0", offset + 1, true)
    return ssub(data, offset + 1, (stop or #data + 1) - 1)
end

BUF.U8, BUF.I8 = ReadU8, ReadI8
BUF.U16, BUF.I16 = ReadU16, ReadI16
BUF.U32, BUF.I32 = ReadU32, ReadI32
BUF.F32, BUF.F64 = ReadF32, ReadF64
BUF.CString = ReadCString

local Reader = {}
Reader.__index = Reader

function BUF.Reader(data, pos)
    data = data or ""
    return setmetatable({ data = data, len = #data, pos = pos or 0, bitBuf = 0, bitCount = 0 }, Reader)
end

function Reader:Reset(data, pos)
    self.data = data or ""
    self.len = #self.data
    self.pos = pos or 0
    self.bitBuf = 0
    self.bitCount = 0
    return self
end

function Reader:Tell()
    return self.pos
end

function Reader:Size()
    return self.len
end

function Reader:Remaining()
    return self.len - self.pos
end

function Reader:EOF()
    return self.pos >= self.len and self.bitCount == 0
end

function Reader:Seek(pos)
    self.pos = pos
    self.bitBuf = 0
    self.bitCount = 0
    return self
end

function Reader:Skip(n)
    self.pos = self.pos + n
    self.bitBuf = 0
    self.bitCount = 0
    return self
end

function Reader:Align()
    self.bitBuf = 0
    self.bitCount = 0
end

function Reader:U8()
    local pos = self.pos
    self.pos = pos + 1
    return sbyte(self.data, pos + 1) or 0
end

function Reader:I8()
    local b = self:U8()
    return b >= 128 and b - 256 or b
end

function Reader:Bool()
    return self:U8() ~= 0
end

function Reader:U16()
    local pos = self.pos
    self.pos = pos + 2
    return ReadU16(self.data, pos)
end

function Reader:I16()
    local pos = self.pos
    self.pos = pos + 2
    return ReadI16(self.data, pos)
end

function Reader:U32()
    local pos = self.pos
    self.pos = pos + 4
    return ReadU32(self.data, pos)
end

function Reader:I32()
    local pos = self.pos
    self.pos = pos + 4
    return ReadI32(self.data, pos)
end

function Reader:F32()
    local pos = self.pos
    self.pos = pos + 4
    return ReadF32(self.data, pos)
end

function Reader:F64()
    local pos = self.pos
    self.pos = pos + 8
    return ReadF64(self.data, pos)
end

function Reader:VarUInt()
    local data, pos = self.data, self.pos
    local result, shift = 0, 0
    for _ = 1, 8 do
        pos = pos + 1
        local b = sbyte(data, pos) or 0
        result = result + band(b, 0x7F) * (2 ^ shift)
        if b < 128 then
            self.pos = pos
            return result
        end
        shift = shift + 7
    end
    self.pos = pos
    return result
end

function Reader:VarInt()
    local v = self:VarUInt()
    if v % 2 == 0 then return v * 0.5 end
    return -((v + 1) * 0.5)
end

function Reader:Bytes(n)
    local pos = self.pos
    self.pos = pos + n
    return ssub(self.data, pos + 1, pos + n)
end

function Reader:String()
    local len = self:VarUInt()
    return self:Bytes(len)
end

function Reader:CString()
    local pos = self.pos
    local data = self.data
    local stop = sfind(data, "\0", pos + 1, true)
    if stop then
        self.pos = stop
        return ssub(data, pos + 1, stop - 1)
    end
    self.pos = self.len
    return ssub(data, pos + 1)
end

function Reader:Vec3()
    local data, pos = self.data, self.pos
    self.pos = pos + 12
    return ReadF32(data, pos), ReadF32(data, pos + 4), ReadF32(data, pos + 8)
end

function Reader:Vector(out)
    local x, y, z = self:Vec3()
    if out then
        out:SetUnpacked(x, y, z)
        return out
    end
    return Vector(x, y, z)
end

function Reader:Bits(n)
    local out, got = 0, 0
    local bitBuf, bitCount = self.bitBuf, self.bitCount
    local data, pos = self.data, self.pos

    while got < n do
        if bitCount == 0 then
            pos = pos + 1
            bitBuf = sbyte(data, pos) or 0
            bitCount = 8
        end
        local need = n - got
        local take = need < bitCount and need or bitCount
        out = out + band(bitBuf, MASK[take]) * POW2[got]
        bitBuf = rshift(bitBuf, take)
        bitCount = bitCount - take
        got = got + take
    end

    self.bitBuf, self.bitCount, self.pos = bitBuf, bitCount, pos
    return out
end

local Writer = {}
Writer.__index = Writer

function BUF.Writer()
    return setmetatable({ buf = {}, n = 0, bytes = 0, bitBuf = 0, bitCount = 0 }, Writer)
end

function Writer:Reset()
    self.n = 0
    self.bytes = 0
    self.bitBuf = 0
    self.bitCount = 0
    return self
end

function Writer:Clear()
    local buf = self.buf
    for i = #buf, 1, -1 do buf[i] = nil end
    self.n = 0
    self.bytes = 0
    self.bitBuf = 0
    self.bitCount = 0
    return self
end

function Writer:Size()
    return self.bytes + (self.bitCount > 0 and 1 or 0)
end

function Writer:Align()
    if self.bitCount > 0 then
        local n = self.n + 1
        self.buf[n] = CHAR[band(self.bitBuf, 0xFF)]
        self.n = n
        self.bytes = self.bytes + 1
        self.bitBuf = 0
        self.bitCount = 0
    end
    return self
end

function Writer:U8(v)
    local n = self.n + 1
    self.buf[n] = CHAR[band(v, 0xFF)]
    self.n = n
    self.bytes = self.bytes + 1
    return self
end

function Writer:I8(v)
    return self:U8(v < 0 and v + 256 or v)
end

function Writer:Bool(v)
    return self:U8(v and 1 or 0)
end

function Writer:U16(v)
    local buf, n = self.buf, self.n
    buf[n + 1] = CHAR[band(v, 0xFF)]
    buf[n + 2] = CHAR[band(rshift(v, 8), 0xFF)]
    self.n = n + 2
    self.bytes = self.bytes + 2
    return self
end

function Writer:I16(v)
    return self:U16(v < 0 and v + 65536 or v)
end

function Writer:U32(v)
    local buf, n = self.buf, self.n
    if v >= 2147483648 then v = v - TWO32 end
    buf[n + 1] = CHAR[band(v, 0xFF)]
    buf[n + 2] = CHAR[band(rshift(v, 8), 0xFF)]
    buf[n + 3] = CHAR[band(rshift(v, 16), 0xFF)]
    buf[n + 4] = CHAR[band(rshift(v, 24), 0xFF)]
    self.n = n + 4
    self.bytes = self.bytes + 4
    return self
end

function Writer:I32(v)
    local buf, n = self.buf, self.n
    buf[n + 1] = CHAR[band(v, 0xFF)]
    buf[n + 2] = CHAR[band(rshift(v, 8), 0xFF)]
    buf[n + 3] = CHAR[band(rshift(v, 16), 0xFF)]
    buf[n + 4] = CHAR[band(rshift(v, 24), 0xFF)]
    self.n = n + 4
    self.bytes = self.bytes + 4
    return self
end

function Writer:F32(v)
    local buf, n = self.buf, self.n
    if v ~= v then
        buf[n + 1], buf[n + 2], buf[n + 3], buf[n + 4] = CHAR[0], CHAR[0], CHAR[0xC0], CHAR[0x7F]
        self.n = n + 4
        self.bytes = self.bytes + 4
        return self
    end
    if v == 0 then
        buf[n + 1], buf[n + 2], buf[n + 3], buf[n + 4] = CHAR[0], CHAR[0], CHAR[0], CHAR[1 / v < 0 and 0x80 or 0]
        self.n = n + 4
        self.bytes = self.bytes + 4
        return self
    end

    local sign = 0
    if v < 0 then
        sign = 0x80
        v = -v
    end

    if v == huge then
        buf[n + 1], buf[n + 2], buf[n + 3], buf[n + 4] = CHAR[0], CHAR[0], CHAR[0x80], CHAR[sign + 0x7F]
        self.n = n + 4
        self.bytes = self.bytes + 4
        return self
    end

    local m, e = frexp(v)
    local exp = e + 126
    local mant
    if exp <= 0 then
        mant = floor(ldexp(m, e + 149) + 0.5)
        if mant >= 0x800000 then
            exp, mant = 1, 0
        else
            exp = 0
        end
    elseif exp >= 255 then
        exp, mant = 255, 0
    else
        mant = floor((m * 2 - 1) * 0x800000 + 0.5)
        if mant >= 0x800000 then
            mant = 0
            exp = exp + 1
            if exp >= 255 then exp = 255 end
        end
    end

    buf[n + 1] = CHAR[band(mant, 0xFF)]
    buf[n + 2] = CHAR[band(rshift(mant, 8), 0xFF)]
    buf[n + 3] = CHAR[bor(band(rshift(mant, 16), 0x7F), lshift(band(exp, 1), 7))]
    buf[n + 4] = CHAR[bor(sign, rshift(exp, 1))]
    self.n = n + 4
    self.bytes = self.bytes + 4
    return self
end

function Writer:F64(v)
    local buf, n = self.buf, self.n
    if v ~= v then
        buf[n + 1], buf[n + 2], buf[n + 3], buf[n + 4] = CHAR[0], CHAR[0], CHAR[0], CHAR[0]
        buf[n + 5], buf[n + 6], buf[n + 7], buf[n + 8] = CHAR[0], CHAR[0], CHAR[0xF8], CHAR[0x7F]
        self.n = n + 8
        self.bytes = self.bytes + 8
        return self
    end
    if v == 0 then
        buf[n + 1], buf[n + 2], buf[n + 3], buf[n + 4] = CHAR[0], CHAR[0], CHAR[0], CHAR[0]
        buf[n + 5], buf[n + 6], buf[n + 7], buf[n + 8] = CHAR[0], CHAR[0], CHAR[0], CHAR[1 / v < 0 and 0x80 or 0]
        self.n = n + 8
        self.bytes = self.bytes + 8
        return self
    end

    local sign = 0
    if v < 0 then
        sign = 0x80
        v = -v
    end

    if v == huge then
        buf[n + 1], buf[n + 2], buf[n + 3], buf[n + 4] = CHAR[0], CHAR[0], CHAR[0], CHAR[0]
        buf[n + 5], buf[n + 6], buf[n + 7], buf[n + 8] = CHAR[0], CHAR[0], CHAR[0xF0], CHAR[sign + 0x7F]
        self.n = n + 8
        self.bytes = self.bytes + 8
        return self
    end

    local m, e = frexp(v)
    local exp = e + 1022
    local mant
    if exp <= 0 then
        mant = floor(ldexp(m, e + 1074) + 0.5)
        if mant >= TWO52 then
            exp, mant = 1, 0
        else
            exp = 0
        end
    elseif exp >= 2047 then
        exp, mant = 2047, 0
    else
        mant = floor((m * 2 - 1) * TWO52 + 0.5)
        if mant >= TWO52 then
            mant = 0
            exp = exp + 1
            if exp >= 2047 then exp = 2047 end
        end
    end

    local hi = floor(mant / TWO32)
    local lo = mant - hi * TWO32
    if lo >= 2147483648 then lo = lo - TWO32 end

    buf[n + 1] = CHAR[band(lo, 0xFF)]
    buf[n + 2] = CHAR[band(rshift(lo, 8), 0xFF)]
    buf[n + 3] = CHAR[band(rshift(lo, 16), 0xFF)]
    buf[n + 4] = CHAR[band(rshift(lo, 24), 0xFF)]
    buf[n + 5] = CHAR[band(hi, 0xFF)]
    buf[n + 6] = CHAR[band(rshift(hi, 8), 0xFF)]
    buf[n + 7] = CHAR[bor(band(rshift(hi, 16), 0x0F), lshift(band(exp, 0x0F), 4))]
    buf[n + 8] = CHAR[bor(sign, rshift(exp, 4))]
    self.n = n + 8
    self.bytes = self.bytes + 8
    return self
end

function Writer:VarUInt(v)
    local buf, n, start = self.buf, self.n, self.n
    v = floor(v)
    while v >= 128 do
        n = n + 1
        buf[n] = CHAR[bor(v % 128, 0x80)]
        v = floor(v / 128)
    end
    n = n + 1
    buf[n] = CHAR[v % 128]
    self.n = n
    self.bytes = self.bytes + (n - start)
    return self
end

function Writer:VarInt(v)
    return self:VarUInt(v >= 0 and v * 2 or (-v * 2 - 1))
end

function Writer:Bytes(str)
    local len = #str
    if len == 0 then return self end
    local n = self.n + 1
    self.buf[n] = str
    self.n = n
    self.bytes = self.bytes + len
    return self
end

function Writer:String(str)
    self:VarUInt(#str)
    return self:Bytes(str)
end

function Writer:CString(str)
    self:Bytes(str)
    return self:U8(0)
end

function Writer:Vec3(x, y, z)
    self:F32(x)
    self:F32(y)
    return self:F32(z)
end

function Writer:Vector(vec)
    return self:Vec3(vec.x, vec.y, vec.z)
end

function Writer:Bits(value, n)
    local buf, wn, start = self.buf, self.n, self.n
    local bitBuf, bitCount = self.bitBuf, self.bitCount
    local left = n
    local v = floor(value)

    while left > 0 do
        local space = 8 - bitCount
        local take = left < space and left or space
        local chunk = v % POW2[take]
        bitBuf = bor(bitBuf, lshift(chunk, bitCount))
        bitCount = bitCount + take
        v = floor(v / POW2[take])
        left = left - take
        if bitCount == 8 then
            wn = wn + 1
            buf[wn] = CHAR[bitBuf]
            bitBuf = 0
            bitCount = 0
        end
    end

    self.n, self.bitBuf, self.bitCount = wn, bitBuf, bitCount
    self.bytes = self.bytes + (wn - start)
    return self
end

function Writer:Finish()
    self:Align()
    if self.n == 0 then return "" end
    return tconcat(self.buf, "", 1, self.n)
end
