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
