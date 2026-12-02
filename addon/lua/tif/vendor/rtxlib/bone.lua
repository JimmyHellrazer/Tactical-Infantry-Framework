local BONE = rtxlib.bone

local ENTITY = FindMetaTable("Entity")
local copyBoneMatrix, getBoneMatrix = ENTITY.CopyBoneMatrix, ENTITY.GetBoneMatrix

function BONE.Copy(ent, bone, out)
    if not bone then return end
    if not copyBoneMatrix then
        local mat = getBoneMatrix(ent, bone)
        if not mat then return end

        out:Set(mat)
        return out
    end

    out:SetField(4, 4, 0)
    copyBoneMatrix(ent, bone, out)
    if out:GetField(4, 4) ~= 1 then return end

    return out
end

local setBoneMatrix, lookupBone = ENTITY.SetBoneMatrix, ENTITY.LookupBone
local CopyBone = BONE.Copy

local boneIds = {}
function BONE.Id(ent, name)
    local model = ent:GetModel()
    if not model then
        local id = lookupBone(ent, name)
        return id and id >= 0 and id or nil
    end

    local ids = boneIds[model]
    if not ids then
        ids = {}
        boneIds[model] = ids
    end

    local id = ids[name]
    if id == nil then
        id = lookupBone(ent, name)
        if not id or id < 0 then
            if ent.GetBoneCount and ent:GetBoneCount() <= 0 then return nil end
            id = false
        end
        ids[name] = id
    end

    return id or nil
end

local childBones = {}

local function CollectChildren(ent, bone, out, stop)
    for _, id in ipairs(ent:GetChildBones(bone) or {}) do
        if id ~= stop then
            CollectChildren(ent, id, out, stop)
            out[#out + 1] = id
        end
    end
end

function BONE.Children(ent, bone, stop)
    local model = ent:GetModel() or ""
    local byBone = childBones[model]
    if not byBone then
        byBone = {}
        childBones[model] = byBone
    end

    local byStop = byBone[bone]
    if not byStop then
        byStop = {}
        byBone[bone] = byStop
    end

    local key = stop or -1
    local list = byStop[key]
    if not list then
        list = {}
        CollectChildren(ent, bone, list, stop)
        byStop[key] = list
    end

    return list
end

local setCheck = Matrix()

function BONE.Set(ent, bone, mat)
    if not CopyBone(ent, bone, setCheck) then return false end

    setBoneMatrix(ent, bone, mat)
    return true
end

local deltaInverse, deltaMove, deltaChild, deltaOut = Matrix(), Matrix(), Matrix(), Matrix()

function BONE.ApplyDelta(ent, bone, mat, stop)
    if not CopyBone(ent, bone, deltaInverse) or not deltaInverse:Invert() then return false end

    deltaMove:Set(mat)
    deltaMove:Mul(deltaInverse)

    local children = BONE.Children(ent, bone, stop)
    for i = 1, #children do
        local id = children[i]
        if CopyBone(ent, id, deltaChild) then
            deltaOut:Set(deltaMove)
            deltaOut:Mul(deltaChild)
            setBoneMatrix(ent, id, deltaOut)
        end
    end

    setBoneMatrix(ent, bone, mat)
    return true
end
