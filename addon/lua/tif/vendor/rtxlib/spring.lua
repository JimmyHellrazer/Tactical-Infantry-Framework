local SPRING, EASE, QUAT = rtxlib.spring, rtxlib.ease, rtxlib.quat
local sqrt, max, min, pi = math.sqrt, math.max, math.min, math.pi

function SPRING.SmoothDamp(current, target, velocity, smoothTime, dt, maxSpeed)
    smoothTime = max(smoothTime, 1e-4)
    if dt <= 0 then return current, velocity end

    local omega = 2 / smoothTime
    local x = omega * dt
    local decay = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)

    local change = current - target
    local goal = target
    if maxSpeed then
        local limit = maxSpeed * smoothTime
        change = change < -limit and -limit or (change > limit and limit or change)
    end
    target = current - change

    local temp = (velocity + omega * change) * dt
    velocity = (velocity - omega * temp) * decay
    local out = target + (change + temp) * decay

    if (goal - current > 0) == (out > goal) then
        out = goal
        velocity = 0
    end

    return out, velocity
end

function SPRING.SmoothDampAngle(current, target, velocity, smoothTime, dt, maxSpeed)
    local delta = (target - current + 180) % 360 - 180
    return SPRING.SmoothDamp(current, current + delta, velocity, smoothTime, dt, maxSpeed)
end

function SPRING.DampQuat(ax, ay, az, aw, bx, by, bz, bw, speed, dt)
    return QUAT.Slerp(ax, ay, az, aw, bx, by, bz, bw, EASE.DampFactor(speed, dt))
end

local SPRING_STEP = 1 / 120

function SPRING.Step(current, target, velocity, stiffness, damping, dt)
    local steps = max(1, math.ceil(dt / SPRING_STEP))
    local h = dt / steps
    for _ = 1, steps do
        velocity = velocity + ((target - current) * stiffness - velocity * damping) * h
        current = current + velocity * h
    end

    return current, velocity
end

local SecondOrder = {}
SecondOrder.__index = SecondOrder

function SPRING.SecondOrder(frequency, damping, response, x1, x2, x3, x4)
    local self = setmetatable({}, SecondOrder)
    self:SetParams(frequency, damping, response)
    self:Reset(x1, x2, x3, x4)
    return self
end

function SecondOrder:SetParams(frequency, damping, response)
    frequency = max(frequency, 1e-4)
    self.k1 = damping / (pi * frequency)
    self.k2 = 1 / ((2 * pi * frequency) ^ 2)
    self.k3 = response * damping / (2 * pi * frequency)
end

function SecondOrder:Reset(x1, x2, x3, x4)
    self.n = (x4 and 4) or (x3 and 3) or (x2 and 2) or 1
    x1, x2, x3, x4 = x1 or 0, x2 or 0, x3 or 0, x4 or 0
    self.p1, self.p2, self.p3, self.p4 = x1, x2, x3, x4
    self.y1, self.y2, self.y3, self.y4 = x1, x2, x3, x4
    self.v1, self.v2, self.v3, self.v4 = 0, 0, 0, 0
end

local function Axis(self, dt, k2, x, p, y, v)
    local xd = (x - p) / dt
    y = y + dt * v
    v = v + dt * (x + self.k3 * xd - y - self.k1 * v) / k2
    return y, v
end

function SecondOrder:Update(dt, x1, x2, x3, x4)
    if dt <= 0 then return self.y1, self.y2, self.y3, self.y4 end

    local k1 = self.k1
    local k2 = max(self.k2, dt * dt / 2 + dt * k1 / 2, dt * k1)
    local n = self.n

    self.y1, self.v1 = Axis(self, dt, k2, x1, self.p1, self.y1, self.v1)
    self.p1 = x1
    if n >= 2 then self.y2, self.v2 = Axis(self, dt, k2, x2, self.p2, self.y2, self.v2) self.p2 = x2 end
    if n >= 3 then self.y3, self.v3 = Axis(self, dt, k2, x3, self.p3, self.y3, self.v3) self.p3 = x3 end
    if n >= 4 then self.y4, self.v4 = Axis(self, dt, k2, x4, self.p4, self.y4, self.v4) self.p4 = x4 end

    if n == 1 then return self.y1 end
    if n == 2 then return self.y1, self.y2 end
    if n == 3 then return self.y1, self.y2, self.y3 end
    return self.y1, self.y2, self.y3, self.y4
end
