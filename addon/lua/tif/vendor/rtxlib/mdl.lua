local MDL = rtxlib.mdl
local sbyte, sfind, ssub, slower, smatch = string.byte, string.find, string.sub, string.lower, string.match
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
local MAX_TRIGGERS, TRIGGER_SIZE = 32, 48
local MAX_HITBOXES, HITBOX_SIZE = 256, 68
local MAX_BODYPARTS, BODYPART_SIZE = 256, 16
local MAX_SUBMODELS, SUBMODEL_SIZE = 512, 148

local function FixedString(data, offset, maxLen)
    local limit = offset + maxLen
    if limit > #data then limit = #data end
    local stop = sfind(data, "\0", offset + 1, true)
    if stop and stop - 1 < limit then limit = stop - 1 end
    return ssub(data, offset + 1, limit)
end

local function IsBlankSubmodel(name, meshes, vertices)
    if meshes <= 0 or vertices <= 0 or name == "" then return true end
    local stem = slower(smatch(name, "([^/\\]+)$") or name)
    stem = smatch(stem, "^(.-)%.[^.]+$") or stem
    return stem == "" or stem == "blank"
end

local function ReadQuatRule(data, at)
    local size = #data
    if at < 0 or at + 12 > size then return nil end

    local control, count, index = Int32(data, at), Int32(data, at + 4), Int32(data, at + 8)
    if count < 1 or count > MAX_TRIGGERS or at + index < 0 or at + index + count * TRIGGER_SIZE > size then
        return nil
    end

    local triggers = {}
    for k = 1, count do
        local o = at + index + (k - 1) * TRIGGER_SIZE
        triggers[k] = {
            tol = Float(data, o),
            trigger = { Float(data, o + 4), Float(data, o + 8), Float(data, o + 12), Float(data, o + 16) },
            pos = { Float(data, o + 20), Float(data, o + 24), Float(data, o + 28) },
            quat = { Float(data, o + 32), Float(data, o + 36), Float(data, o + 40), Float(data, o + 44) },
        }
    end

    return { control = control, triggers = triggers }
end

local function ReadBones(data)
    local bones = {}
    local version = Int32(data, 4)
    if version < 44 or version > 49 then return bones end

    local count, index = Int32(data, 156), Int32(data, 160)
    if count < 0 or index < 0 or index + count * 216 > #data then return bones end

    for i = 0, count - 1 do
        local base = index + i * 216
        local proctype, procindex = Int32(data, base + 164), Int32(data, base + 168)
        bones[i] = {
            name = String(data, base + Int32(data, base)),
            parent = Int32(data, base + 4),
            pos = Vector(Float(data, base + 32), Float(data, base + 36), Float(data, base + 40)),
            quat = { Float(data, base + 44), Float(data, base + 48), Float(data, base + 52), Float(data, base + 56) },
            poseToBone = {
                Float(data, base + 96), Float(data, base + 100), Float(data, base + 104), Float(data, base + 108),
                Float(data, base + 112), Float(data, base + 116), Float(data, base + 120), Float(data, base + 124),
                Float(data, base + 128), Float(data, base + 132), Float(data, base + 136), Float(data, base + 140),
            },
            flags = Int32(data, base + 160),
            proctype = proctype,
            procindex = procindex,
            quatRule = (proctype == 2 and procindex ~= 0) and ReadQuatRule(data, base + procindex) or nil,
        }
    end

    bones.count = count
    return bones
end

local function ReadHitboxes(data, boneCount)
    local out = {}
    local size = #data
    local sets, at = Int32(data, 172), Int32(data, 176)
    if sets < 1 or at < 0 or at + 12 > size then return out end

    local count, index = Int32(data, at + 4), Int32(data, at + 8)
    if count < 0 or count > MAX_HITBOXES or at + index < 0 or at + index + count * HITBOX_SIZE > size then
        return out
    end

    for h = 0, count - 1 do
        local o = at + index + h * HITBOX_SIZE
        local bone, group = Int32(data, o), Int32(data, o + 4)
        if bone >= 0 and bone < boneCount then
            out[#out + 1] = {
                bone = bone,
                group = group,
                index = h,
                min = { Float(data, o + 8), Float(data, o + 12), Float(data, o + 16) },
                max = { Float(data, o + 20), Float(data, o + 24), Float(data, o + 28) },
            }
        end
    end

    return out
end

local function ReadBodygroups(data)
    local groups = {}
    local size = #data
    local version = Int32(data, 4)
    if version < 44 or version > 49 or size < 240 then return groups end

    local count, index = Int32(data, 232), Int32(data, 236)
    if count < 0 or count > MAX_BODYPARTS or index < 0 or index + count * BODYPART_SIZE > size then
        return groups
    end

    for i = 0, count - 1 do
        local base = index + i * BODYPART_SIZE
        local name = String(data, base + Int32(data, base))
        local num = Int32(data, base + 4)
        local bpBase = Int32(data, base + 8)
        local modelIndex = Int32(data, base + 12)

        local subs, blank = {}, {}
        if num > 0 and num <= MAX_SUBMODELS and base + modelIndex >= 0 and base + modelIndex + num * SUBMODEL_SIZE <= size then
            for m = 0, num - 1 do
                local mb = base + modelIndex + m * SUBMODEL_SIZE
                local subName = FixedString(data, mb, 64)
                local meshes = Int32(data, mb + 72)
                local vertices = Int32(data, mb + 80)
                local isBlank = IsBlankSubmodel(subName, meshes, vertices)
                subs[m] = {
                    name = subName,
                    meshes = meshes,
                    vertices = vertices,
                    blank = isBlank,
                }
                if isBlank then blank[m] = true end
            end
        else
            num = 0
        end

        groups[i] = {
            id = i,
            name = name,
            num = num,
            base = bpBase,
            submodels = subs,
            blank = blank,
        }
    end

    groups.count = count
    return groups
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

            local len, frames, fps, movements = 0, 0, 0, {}
            if animIdx >= 0 and animIdx < numAnim then
                local animBase = animIndex + animIdx * 100
                fps, frames = Float(data, animBase + 8), Int32(data, animBase + 16)
                if fps > 0 and frames > 1 then len = (frames - 1) / fps end

                local numMoves, moveIndex = Int32(data, animBase + 20), Int32(data, animBase + 24)
                for m = 0, numMoves - 1 do
                    local moveBase = animBase + moveIndex + m * 44
                    movements[m + 1] = {
                        frame = Int32(data, moveBase),
                        v0 = Float(data, moveBase + 8),
                        v1 = Float(data, moveBase + 12),
                        yaw = Float(data, moveBase + 16),
                        dir = Vector(Float(data, moveBase + 20), Float(data, moveBase + 24), Float(data, moveBase + 28)),
                        pos = Vector(Float(data, moveBase + 32), Float(data, moveBase + 36), Float(data, moveBase + 40)),
                    }
                end
            end

            local events = {}
            for k = 0, numEvents - 1 do
                local eventBase = base + eventIndex + k * 80
                events[k + 1] = { cycle = Float(data, eventBase), event = Int32(data, eventBase + 4), options = String(data, eventBase + 12), order = k }
            end
            table.sort(events, function(a, b)
                if a.cycle ~= b.cycle then return a.cycle < b.cycle end
                return a.order < b.order
            end)

            seqs[key] = {
                label = label,
                activity = String(data, base + Int32(data, base + 8)),
                len = len,
                frames = frames,
                fps = fps,
                flags = Int32(data, base + 12),
                events = events,
                movements = movements,
            }
        end
    end
end

local function ReadKeyValues(data)
    local index, size = Int32(data, 312), Int32(data, 316)
    if size <= 0 or index <= 0 or index + size > #data then return "" end

    local text = ssub(data, index + 1, index + size)
    local stop = sfind(text, "\0", 1, true)
    return stop and ssub(text, 1, stop - 1) or text
end

local cache = {}

local function Read(path, depth)
    local data = file.Read(path, "GAME")
    if not data or #data < 200 or ssub(data, 1, 4) ~= "IDST" then return end

    local bones = ReadBones(data)
    local skins = #data >= 228 and Int32(data, 224) or 1
    if skins < 1 then skins = 1 end

    local model = {
        path = path,
        version = Int32(data, 4),
        name = String(data, 12),
        skins = skins,
        bones = bones,
        hitboxes = ReadHitboxes(data, bones.count or 0),
        bodygroups = ReadBodygroups(data),
        sequences = {},
        includes = {},
        keyvalues = ReadKeyValues(data),
    }
    ReadSequences(data, model.sequences)

    local numInc, incIndex = Int32(data, 336), Int32(data, 340)
    if depth < MAX_INCLUDE_DEPTH and numInc > 0 and numInc <= 256 and incIndex > 0 and incIndex < #data then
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

function MDL.Hitboxes(path)
    local model = MDL.Read(path)
    return model and model.hitboxes or EMPTY
end

function MDL.Bodygroups(path)
    local model = MDL.Read(path)
    return model and model.bodygroups or EMPTY
end

function MDL.KeyValues(path)
    local model = MDL.Read(path)
    if not model or model.keyvalues == "" then return EMPTY end

    if model.parsedKeyValues == nil then
        model.parsedKeyValues = util.KeyValuesToTable(model.keyvalues, false, true) or false
    end

    return model.parsedKeyValues or EMPTY
end

function MDL.Clear(path)
    if path then cache[path] = nil else cache = {} end
end
