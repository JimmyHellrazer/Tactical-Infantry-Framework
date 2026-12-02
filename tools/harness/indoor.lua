local pass, fail = 0, 0
local function check(c, what) if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end end
local V = {}
V.__index = V
function Vector(x, y, z) return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, V) end
V.__sub = function(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
function V:LengthSqr() return self.x ^ 2 + self.y ^ 2 + self.z ^ 2 end
math.Rand = function(a, b) return (a + b) / 2 end
FCVAR_ARCHIVE, FCVAR_NOTIFY = 1, 2
local on = "1"
function CreateConVar() return { GetBool = function() return on ~= "0" end } end
local inside = true
local checks = 0
TIF = {
	AWARE = { UNAWARE = 0, SUSPICIOUS = 1, ALERTED = 2, ENGAGED = 3, SEARCHING = 4 },
	Building = { Indoor = function() checks = checks + 1 return inside, {} end },
}
assert(loadfile(ROOT .. "tif/tactics/sv_indoor.lua"))()
local I = TIF.Indoor

local s = { p = Vector(0, 0, 0), tifAware = 3 }
function s:GetPos() return self.p end

check(I.Update(s, 10) == true and I.Is(s), "a soldier on an indoor nav area is indoors")
check(I.Update(s, 10.5) == true and checks == 1, "checked about once a second, not every think")
inside = false
check(I.Update(s, 11.1) == false and not I.Is(s), "stepping outside clears it")
inside = true
I.Update(s, 12.2)

check(I.Cap(s, "sprint", "maneuver", Vector(300, 0, 0)) == "tactical", "indoors a short dash becomes the aimed walk")
check(I.Cap(s, "sprint", "advance", Vector(900, 0, 0)) == "aimrun", "a long one becomes the gun-up jog, never a sprint")
check(I.Cap(s, "run", "cover", Vector(100, 0, 0)) == "aimrun", "runs become the aimed jog")
check(I.Cap(s, "tactical", "cover", Vector(100, 0, 0)) == "tactical" and I.Cap(s, "walk", "patrol", Vector(100, 0, 0)) == "walk", "walks are left alone")
for _, tag in ipairs({ "flee", "bomber", "board", "heli", "rvb", "cqb" }) do
	check(I.Cap(s, "sprint", tag, Vector(900, 0, 0)) == "sprint", "not capped: " .. tag)
end

check(I.Posture(s), "engaged indoors: CQB posture")
s.tifAware = 2
check(I.Posture(s), "alerted indoors: CQB posture")
s.tifAware = 4
check(I.Posture(s), "searching indoors: CQB posture")
s.tifAware = 0
check(not I.Posture(s), "calm indoors: his normal posture")
s.tifAware = 3

local o = I.CoverOpts(s)
check(o and o.radius == I.COVER_RADIUS and o.maxTravel == I.COVER_TRAVEL and I.COVER_TRAVEL < 900, "indoor cover search stays in the room (" .. I.COVER_TRAVEL .. " u travel, 900 outdoors)")
check(I.SearchDelay(s) == 5, "and he looks for new cover less often (4-6 s, 2.5-4 outdoors)")

local out = { p = Vector(), tifAware = 3 }
function out:GetPos() return self.p end
inside = false
I.Update(out, 20)
check(I.Cap(out, "sprint", "maneuver", Vector(900, 0, 0)) == "sprint" and not I.Posture(out) and I.CoverOpts(out) == nil and I.SearchDelay(out) == nil, "outdoors: nothing changes")

on = "0"
check(I.Cap(s, "sprint", "maneuver", Vector(900, 0, 0)) == "sprint" and not I.Posture(s), "tif_indoor_cqb 0: off")
on = "1"

local mv = io.open(ROOT .. "tif/npc/sv_move.lua"):read("*a")
check(mv:find("speed = TIF.Indoor.Cap(npc, speed, tag, pos)", 1, true) ~= nil, "every move goal goes through the cap")
local br = io.open(ROOT .. "tif/npc/sv_brain.lua"):read("*a")
check(br:find("TIF.Indoor.Update(npc, now)", 1, true) and br:find("local inCqb = npc.tifCQB ~= nil or (TIF.Indoor and TIF.Indoor.Posture(npc)) or false", 1, true), "brain: indoor check each think, CQB posture flag")
local cb = io.open(ROOT .. "tif/tactics/sv_cover_behave.lua"):read("*a")
check(cb:find("opts = opts or (I and I.CoverOpts(npc)) or { radius = 650, maxTravel = 900 }", 1, true) and cb:find("I.SearchDelay(npc)", 1, true), "cover: room-local search, less often")

function V:Angle() return { y = math.deg(math.atan2(self.y, self.x)) } end
math.AngleDifference = function(a, b) local d = (a - b + 180) % 360 - 180 return d end
local w = { p = Vector(0, 0, 0), v = Vector(90, 0, 0) }
function w:GetPos() return self.p end
w.loco = { GetVelocity = function() return Vector(w.v.x, w.v.y, w.v.z) end }
local m = { goal = Vector(500, 0, 0) }
w.tifFace = Vector(-400, 0, 40)
check(I.Backwards(w, m), "walking out while aimed at something behind him: backwards")
w.tifFace = Vector(400, 100, 40)
check(not I.Backwards(w, m), "aimed roughly where he's going: fine")
w.tifFace = Vector(0, 400, 40)
check(not I.Backwards(w, m), "aimed off to the side (strafing past): fine")
w.v = Vector(0, 0, 0)
w.tifFace = Vector(-400, 0, 40)
check(I.Backwards(w, m), "standing still: judged from the way to the goal")
w.tifFace = nil
check(not I.Backwards(w, m), "nothing to face: nothing to fix")
local mv2 = io.open(ROOT .. "tif/npc/sv_move.lua"):read("*a")
check(mv2:find("m.capFrom = speed ~= was and was or nil", 1, true) ~= nil, "a capped move remembers it was a sprint or run")
local br2 = io.open(ROOT .. "tif/npc/sv_brain.lua"):read("*a")
check(br2:find("if mv.goal and mv.capFrom and not npc.tifFire.want and not coverFire and not exiting and TIF.Indoor\n\t\tand TIF.Indoor.Backwards(npc, mv) then\n\t\tnpc.tifFace = nil", 1, true) ~= nil,
	"not firing on a capped move with the aim point behind: he faces the way he's going, gun still up")
local wsrc = io.open(ROOT .. "tif/npc/sv_weapon.lua"):read("*a")
check(wsrc:find('return npc.tifAct ~= nil and not npc:GetNW2Bool("tif_caim", false) and npc:GetNW2String("tif_act_base", "") == ""', 1, true)
	and wsrc:find("if not (CBm and CBm.SwitchClip and CBm.SwitchClip(npc, slot)) then return false end", 1, true),
	"no weapon switch during a full-body clip (the client can't layer the draw over it), except the cover's own switch clip")
local csrc = io.open(ROOT .. "tif/tactics/sv_cover_mw.lua"):read("*a")
check(csrc:find("function MW.SwitchClip(npc, slot)", 1, true) and csrc:find("local name = MW.SwitchClip(npc, slot)", 1, true), "the cover switch check has no side effects; playing it uses the same check")
print(string.format("passed %d, failed %d", pass, fail))
