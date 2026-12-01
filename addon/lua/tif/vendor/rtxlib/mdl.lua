local MDL = rtxlib.mdl
local sbyte, sfind, ssub, slower = string.byte, string.find, string.sub, string.lower
local bor, band, lshift, rshift, arshift = bit.bor, bit.band, bit.lshift, bit.rshift, bit.arshift
local ldexp, huge = math.ldexp, math.huge

local function Int32(data, offset)
    local b0, b1, b2, b3 = sbyte(data, offset + 1, offset + 4)
    if not b3 then return 0 end
    return bor(b0, lshift(b1, 8), lshift(b2, 16), lshift(b3, 24))
end

local function Int16(data, offset)
    local b0, b1 = sbyte(data, offset + 1, offset + 2)
    if not b1 then return 0 end
    return arshift(lshift(bor(b0, lshift(b1, 8)), 16), 16)
end

local function Float(data, offset)
    local bits = Int32(data, offset)
    local e = band(rshift(bits, 23), 0xFF)
    local m = band(bits, 0x7FFFFF)
    local v
    if e == 0 then
        if m == 0 then return 0 end
        v = ldexp(m, -149)
    elseif e == 255 then
        v = huge
    else
        v = ldexp(m + 0x800000, e - 150)
    end
    return bits < 0 and -v or v
end

local function String(data, offset)
    local stop = sfind(data, "\0", offset + 1, true)
    return ssub(data, offset + 1, (stop or #data + 1) - 1)
end

MDL.Int32, MDL.Int16, MDL.Float, MDL.String = Int32, Int16, Float, String

local MAX_INCLUDE_DEPTH = 4

local function ReadBones(data)
    local bones = {}
    local version = Int32(data, 4)
    if version < 44 or version > 49 then return bones end

    local count, index = Int32(data, 156), Int32(data, 160)
    for i = 0, count - 1 do
        local base = index + i * 216
        bones[i] = {
            name = String(data, base + Int32(data, base)),
            parent = Int32(data, base + 4),
            pos = Vector(Float(data, base + 32), Float(data, base + 36), Float(data, base + 40)),
            quat = { Float(data, base + 44), Float(data, base + 48), Float(data, base + 52), Float(data, base + 56) },
            flags = Int32(data, base + 160),
            proctype = Int32(data, base + 164),
        }
    end

    bones.count = count
    return bones
end

local function ReadSequences(data, seqs)
    local numAnim, animIndex = Int32(data, 180), Int32(data, 184)
    local numSeq, seqIndex = Int32(data, 188), Int32(data, 192)

    for i = 0, numSeq - 1 do
        local base = seqIndex + i * 212
        local label = String(data, base + Int32(data, base + 4))
        local key = slower(label)
        if seqs[key] == nil then
            local numEvents, eventIndex = Int32(data, base + 24), Int32(data, base + 28)
            local animIdx = Int16(data, base + Int32(data, base + 60))

            local len, frames, fps = 0, 0, 0
            if animIdx >= 0 and animIdx < numAnim then
                local animBase = animIndex + animIdx * 100
                fps, frames = Float(data, animBase + 8), Int32(data, animBase + 16)
                if fps > 0 and frames > 1 then len = (frames - 1) / fps end
            end

            local events = {}
            for k = 0, numEvents - 1 do
                local eventBase = base + eventIndex + k * 80
                events[k + 1] = { cycle = Float(data, eventBase), event = Int32(data, eventBase + 4), options = String(data, eventBase + 12) }
            end
            table.sort(events, function(a, b) return a.cycle < b.cycle end)

            seqs[key] = {
                label = label,
                activity = String(data, base + Int32(data, base + 8)),
                len = len,
                frames = frames,
                fps = fps,
                events = events,
            }
        end
    end
end

local cache = {}

local function Read(path, depth)
    local data = file.Read(path, "GAME")
    if not data or #data < 200 or ssub(data, 1, 4) ~= "IDST" then return end

    local model = {
        path = path,
        version = Int32(data, 4),
        name = String(data, 12),
        bones = ReadBones(data),
        sequences = {},
        includes = {},
    }
    ReadSequences(data, model.sequences)

    local numInc, incIndex = Int32(data, 336), Int32(data, 340)
    if depth < MAX_INCLUDE_DEPTH and numInc > 0 and numInc <= 32 and incIndex > 0 and incIndex < #data then
        for k = 0, numInc - 1 do
            local incBase = incIndex + k * 8
            local name = String(data, incBase + Int32(data, incBase + 4))
            if name ~= "" then
                model.includes[#model.includes + 1] = name
                local inc = MDL.Read(name, depth + 1)
                if inc then
                    for key, seq in pairs(inc.sequences) do
                        if model.sequences[key] == nil then model.sequences[key] = seq end
                    end
                end
            end
        end
    end

    return model
end

function MDL.Read(path, depth)
    if not isstring(path) or path == "" then return end

    local model = cache[path]
    if model == nil then
        model = Read(path, depth or 0) or false
        cache[path] = model
    end

    return model or nil
end

local EMPTY = {}

function MDL.Sequences(path)
    local model = MDL.Read(path)
    return model and model.sequences or EMPTY
end

function MDL.Sequence(path, name)
    if not isstring(name) then return end
    local seqs = MDL.Sequences(path)
    return seqs[name] or seqs[slower(name)]
end

function MDL.Bones(path)
    local model = MDL.Read(path)
    return model and model.bones or EMPTY
end

function MDL.Clear(path)
    if path then cache[path] = nil else cache = {} end
end
