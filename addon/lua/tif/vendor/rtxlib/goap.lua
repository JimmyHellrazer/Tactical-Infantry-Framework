local GOAP = rtxlib.goap
local Heap = rtxlib.ds.Heap
local tsort, tconcat, tostring, type = table.sort, table.concat, tostring, type

local function NodeLess(a, b)
    return a.f < b.f
end

local function UnsatisfiedCount(need, world)
    local h = 0
    for k, v in pairs(need) do
        if world[k] ~= v then h = h + 1 end
    end
    return h
end

local keyBuf = {}

local function StateKey(need)
    local n = 0
    for k in pairs(need) do
        n = n + 1
        keyBuf[n] = k
    end
    if n == 0 then return "" end
    for i = #keyBuf, n + 1, -1 do keyBuf[i] = nil end
    tsort(keyBuf)

    for i = 1, n do
        local k = keyBuf[i]
        keyBuf[i] = k .. "=" .. tostring(need[k])
    end
    return tconcat(keyBuf, ";", 1, n)
end

local function Regress(need, world, action)
    local eff = action.eff
    local helps = false
    for k, v in pairs(eff) do
        local req = need[k]
        if req ~= nil then
            if req ~= v then return nil end
            if world[k] ~= req then helps = true end
        end
    end
    if not helps then return nil end

    local nextNeed = {}
    for k, v in pairs(need) do
        if eff[k] == nil then nextNeed[k] = v end
    end

    local pre = action.pre
    if pre then
        for k, v in pairs(pre) do
            local existing = nextNeed[k]
            if existing ~= nil and existing ~= v then return nil end
            nextNeed[k] = v
        end
    end

    return nextNeed
end

function GOAP.Action(spec)
    return {
        name = spec.name or "action",
        pre = spec.pre or {},
        eff = spec.eff or {},
        cost = spec.cost or 1,
        check = spec.check,
        enter = spec.enter,
        tick = spec.tick,
        exit = spec.exit,
        data = spec.data,
    }
end

function GOAP.Goal(spec)
    return {
        name = spec.name or "goal",
        desired = spec.desired or {},
        priority = spec.priority or 1,
        data = spec.data,
    }
end

local Planner = {}
Planner.__index = Planner

function GOAP.Planner(actions, maxNodes)
    return setmetatable({
        actions = actions or {},
        maxNodes = maxNodes or 64,
    }, Planner)
end

function Planner:AddAction(action)
    self.actions[#self.actions + 1] = action
    return action
end

function Planner:Plan(world, goal, agent, maxNodes)
    local desired = goal.desired or goal
    local startH = UnsatisfiedCount(desired, world)
    if startH == 0 then return {}, 0, 0 end

    local actions = self.actions
    local actionCount = #actions
    local limit = maxNodes or self.maxNodes

    local open = Heap(NodeLess)
    local bestG = {}
    local startKey = StateKey(desired)
    bestG[startKey] = 0
    open:Push({ need = desired, key = startKey, g = 0, f = startH, action = nil, parent = nil })

    local expanded = 0
    while open:Count() > 0 and expanded < limit do
        local cur = open:Pop()
        if cur.g <= (bestG[cur.key] or math.huge) then
            expanded = expanded + 1

            if UnsatisfiedCount(cur.need, world) == 0 then
                local plan, n = {}, 0
                local node = cur
                while node and node.action do
                    n = n + 1
                    plan[n] = node.action
                    node = node.parent
                end
                return plan, cur.g, expanded
            end

            for i = 1, actionCount do
                local action = actions[i]
                local nextNeed = Regress(cur.need, world, action)
                if nextNeed and (not action.check or action.check(agent, world)) then
                    local stepCost = type(action.cost) == "function" and action.cost(agent, world) or action.cost
                    if stepCost and stepCost >= 0 then
                        local g = cur.g + stepCost
                        local nextKey = StateKey(nextNeed)
                        local prev = bestG[nextKey]
                        if not prev or g < prev then
                            bestG[nextKey] = g
                            local h = UnsatisfiedCount(nextNeed, world)
                            open:Push({ need = nextNeed, key = nextKey, g = g, f = g + h, action = action, parent = cur })
                        end
                    end
                end
            end
        end
    end

    return nil, nil, expanded
end

local scoredBuf = {}

local function GoalMore(a, b)
    return a.priority > b.priority
end

function GOAP.Choose(planner, goals, world, agent, maxNodes)
    local n = 0
    for i = 1, #goals do
        local g = goals[i]
        local prio = type(g.priority) == "function" and g.priority(agent, world) or g.priority
        if prio and prio > 0 and UnsatisfiedCount(g.desired, world) > 0 then
            n = n + 1
            local entry = scoredBuf[n]
            if not entry then
                entry = {}
                scoredBuf[n] = entry
            end
            entry.goal, entry.priority = g, prio
        end
    end
    for i = #scoredBuf, n + 1, -1 do scoredBuf[i] = nil end
    if n == 0 then return nil end

    if n > 1 then tsort(scoredBuf, GoalMore) end

    for i = 1, n do
        local entry = scoredBuf[i]
        local plan, cost, expanded = planner:Plan(world, entry.goal, agent, maxNodes)
        if plan and #plan > 0 then
            return entry.goal, plan, cost, entry.priority, expanded
        end
    end

    return nil
end
