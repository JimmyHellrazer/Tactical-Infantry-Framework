local EASE = rtxlib.ease
local exp, min, max, sin, cos, sqrt, pi = math.exp, math.min, math.max, math.sin, math.cos, math.sqrt, math.pi

function EASE.Delta()
    if FrameTime() <= 0 then return 0 end
    return RealFrameTime() * game.GetTimeScale()
end

function EASE.Lerp(cur, target, time, dt)
    local step = (dt or EASE.Delta()) / max(time, 0.01)
    if cur < target then return min(cur + step, target) end
    return max(cur - step, target)
end

local function DampFactor(speed, dt)
    return 1 - exp(-speed * (dt or EASE.Delta()))
end
EASE.DampFactor = DampFactor

function EASE.Damp(cur, target, speed, dt)
    return cur + (target - cur) * DampFactor(speed, dt)
end

function EASE.InQuad(t) return t * t end
function EASE.OutQuad(t) local u = 1 - t return 1 - u * u end
function EASE.InOutQuad(t)
    if t < 0.5 then return 2 * t * t end
    local u = -2 * t + 2
    return 1 - u * u * 0.5
end

function EASE.InCubic(t) return t * t * t end
function EASE.OutCubic(t) local u = 1 - t return 1 - u * u * u end
function EASE.InOutCubic(t)
    if t < 0.5 then return 4 * t * t * t end
    local u = -2 * t + 2
    return 1 - u * u * u * 0.5
end

function EASE.InSine(t) return 1 - cos(t * pi / 2) end
function EASE.OutSine(t) return sin(t * pi / 2) end
function EASE.InOutSine(t) return -(cos(pi * t) - 1) / 2 end

function EASE.InExpo(t) return t <= 0 and 0 or 2 ^ (10 * t - 10) end
function EASE.OutExpo(t) return t >= 1 and 1 or 1 - 2 ^ (-10 * t) end

function EASE.InCirc(t) return 1 - sqrt(1 - t * t) end
function EASE.OutCirc(t) local u = t - 1 return sqrt(1 - u * u) end

local BACK = 1.70158

function EASE.InBack(t) return (BACK + 1) * t * t * t - BACK * t * t end
function EASE.OutBack(t) local u = t - 1 return 1 + (BACK + 1) * u * u * u + BACK * u * u end

function EASE.InElastic(t)
    if t <= 0 or t >= 1 then return t <= 0 and 0 or 1 end
    return -(2 ^ (10 * t - 10)) * sin((t * 10 - 10.75) * (2 * pi / 3))
end

function EASE.OutElastic(t)
    if t <= 0 or t >= 1 then return t <= 0 and 0 or 1 end
    return 2 ^ (-10 * t) * sin((t * 10 - 0.75) * (2 * pi / 3)) + 1
end

local function OutBounce(t)
    if t < 1 / 2.75 then return 7.5625 * t * t end
    if t < 2 / 2.75 then t = t - 1.5 / 2.75 return 7.5625 * t * t + 0.75 end
    if t < 2.5 / 2.75 then t = t - 2.25 / 2.75 return 7.5625 * t * t + 0.9375 end
    t = t - 2.625 / 2.75
    return 7.5625 * t * t + 0.984375
end
EASE.OutBounce = OutBounce

function EASE.InBounce(t) return 1 - OutBounce(1 - t) end
function EASE.InOutBounce(t) return t < 0.5 and (1 - OutBounce(1 - 2 * t)) / 2 or (1 + OutBounce(2 * t - 1)) / 2 end
