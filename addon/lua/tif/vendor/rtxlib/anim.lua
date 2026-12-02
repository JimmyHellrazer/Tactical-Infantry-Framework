local ANIM = rtxlib.anim

function ANIM.SequenceName(ent, seq)
    local model = ent:GetModel()
    local cache = ent.RTXLibSeqNames
    if not cache or cache.model ~= model then
        cache = { model = model }
        ent.RTXLibSeqNames = cache
    end

    seq = seq or ent:GetSequence()
    local name = cache[seq]
    if not name then
        name = string.lower(ent:GetSequenceName(seq) or "")
        cache[seq] = name
    end

    return name
end

local seqIds = {}

function ANIM.SequenceId(ent, name)
    if not name or name == "" then return nil end

    local model = ent:GetModel()
    if not model or model == "" then
        local id = ent:LookupSequence(name)
        return id and id >= 0 and id or nil
    end

    local ids = seqIds[model]
    if not ids then
        ids = {}
        seqIds[model] = ids
    end

    local id = ids[name]
    if id == nil then
        id = ent:LookupSequence(name)
        if not id or id < 0 then id = false end
        ids[name] = id
    end

    return id or nil
end
