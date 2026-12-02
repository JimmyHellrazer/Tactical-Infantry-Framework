local pass, fail = 0, 0
local function check(c, what) if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end end
local M = {}
M.__index = M
function M:SetField(r, c, v) self[r * 10 + c] = v end
function M:GetField(r, c) return self[r * 10 + c] end
function M:Unpack() return 1, 0, 0, 5, 0, 1, 0, 6, 0, 0, 1, 7, 0, 0, 0, self[44] end
function M:SetUnpacked() end
function Matrix() return setmetatable({ [44] = 1 }, M) end
local built, garbage, gets = {}, 44, 0
local E = {}
function E:CopyBoneMatrix(bone, out)
	if built[bone] then out[44] = 1 elseif garbage then out[44] = garbage end
end
function E:GetBoneMatrix(bone)
	gets = gets + 1
	return built[bone] and Matrix() or nil
end
function E:SetBoneMatrix() end
function FindMetaTable(n) if n == "Entity" then return E end if n == "VMatrix" then return M end return {} end
CLIENT, SERVER = true, false
local cvVal, cb = "0", nil
function CreateClientConVar(name, def) cvVal = def return { GetBool = function() return cvVal == "1" end } end
cvars = { AddChangeCallback = function(_, fn) cb = fn end }
local counted = 0
TIF = { Prof = { Count = function(k) if k == "cl_bone_rejects" then counted = counted + 1 end end } }
rtxlib = { bone = {} }
assert(loadfile(ROOT .. "tif/vendor/rtxlib/bone.lua"))()
local src = io.open(ROOT .. "tif/sh_core.lua"):read("*a")
local block = src:match("(local ENTITY = FindMetaTable and FindMetaTable%(\"Entity\"%).-\nend\n)\nfunction TIF.SpotInFront")
check(block ~= nil, "found the bone copy block")
assert(load(block))()
local ent = setmetatable({}, { __index = E })
local out = Matrix()
built[3] = true
check(TIF.FAST_BONE_COPY == true, "on by default")
cb(nil, "1", "0")
check(TIF.CopyBone(ent, 3, out) ~= out and gets == 1, "off: the old GetBoneMatrix path (a new matrix)")
cb(nil, "0", "1")
check(TIF.FAST_BONE_COPY == true, "tif_fast_bones 1 switches it on live")
gets = 0
check(TIF.CopyBone(ent, 3, out) == out and gets == 0, "on: copied into the reused matrix, nothing new made")
garbage = 44
check(TIF.CopyBone(ent, 9, out) == nil and counted == 1, "on: a bone that wasn't built and comes back as leftover memory is rejected and counted (the old check let this through)")
garbage = nil
check(TIF.CopyBone(ent, 9, out) == nil and counted == 2, "on: an untouched matrix is rejected too")
cb(nil, "1", "0")
check(TIF.FAST_BONE_COPY == false, "and off again")
local pose = io.open(ROOT .. "tif/gta/playermodel/sh_pose.lua"):read("*a")
check(pose:find("if m16 ~= 1 then", 1, true) ~= nil, "the pose reader uses the same strict check")
print(string.format("passed %d, failed %d", pass, fail))
