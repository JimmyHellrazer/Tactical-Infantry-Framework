local TROVE = rtxlib.trove

local Trove = {}
Trove.__index = Trove

local counter = 0

local function UniqueName(prefix)
    counter = counter + 1
    return "rtxlib.trove." .. prefix .. "." .. counter
end

function TROVE.New()
    return setmetatable({ items = {}, cleaning = false }, Trove)
end

local function CleanItem(item)
    local kind, obj, extra = item[1], item[2], item[3]

    if kind == "function" then
        obj()
    elseif kind == "hook" then
        hook.Remove(obj, extra)
    elseif kind == "timer" then
        timer.Remove(obj)
    elseif kind == "receive" then
        if net.Receivers[obj] == extra then net.Receivers[obj] = nil end
    elseif kind == "callback" then
        if IsValid(obj) then obj:RemoveCallback(extra[1], extra[2]) end
    elseif kind == "valid" then
        if IsValid(obj) then obj:Remove() end
    elseif kind == "method" then
        obj[extra](obj)
    end
end

local function Classify(obj, method)
    local t = type(obj)
    if t == "function" then return "function" end
    if method then return "method", method end

    if t == "table" then
        if obj.Destroy then return "method", "Destroy" end
        if obj.Disconnect then return "method", "Disconnect" end
        if obj.Clean then return "method", "Clean" end
        if obj.Remove then return "method", "Remove" end
    end
    if IsValid(obj) then return "valid" end

    error("rtxlib.trove: don't know how to clean up a " .. t, 3)
end

function Trove:Add(obj, method)
    local kind, extra = Classify(obj, method)
    self.items[#self.items + 1] = { kind, obj, extra }
    return obj
end

function Trove:Hook(event, fn, name)
    name = name or UniqueName("hook")
    hook.Add(event, name, fn)
    self.items[#self.items + 1] = { "hook", event, name }
    return name
end

function Trove:Timer(delay, repetitions, fn)
    local name = UniqueName("timer")
    timer.Create(name, delay, repetitions, fn)
    self.items[#self.items + 1] = { "timer", name }
    return name
end

function Trove:Receive(name, fn)
    net.Receive(name, fn)
    self.items[#self.items + 1] = { "receive", string.lower(name), fn }
    return fn
end

function Trove:Callback(ent, event, fn)
    local id = ent:AddCallback(event, fn)
    self.items[#self.items + 1] = { "callback", ent, { event, id } }
    return id
end

function Trove:Connect(signal, fn)
    return self:Add(signal:Connect(fn), "Disconnect")
end

function Trove:Task(fn, ...)
    return self:Add(rtxlib.task.Spawn(fn, ...), "Cancel")
end

function Trove:Delay(seconds, fn, ...)
    return self:Add(rtxlib.task.Delay(seconds, fn, ...), "Cancel")
end

function Trove:Model(model, renderGroup)
    local ent = ClientsideModel(model, renderGroup or RENDERGROUP_OPAQUE)
    if IsValid(ent) then self.items[#self.items + 1] = { "valid", ent } end
    return ent
end

function Trove:Extend()
    return self:Add(TROVE.New(), "Clean")
end

function Trove:Remove(obj)
    local items = self.items
    for i = #items, 1, -1 do
        if items[i][2] == obj then
            local item = table.remove(items, i)
            CleanItem(item)
            return true
        end
    end
    return false
end

function Trove:AttachToEntity(ent)
    if not IsValid(ent) then
        self:Clean()
        return
    end

    local name = UniqueName("attach")
    ent:CallOnRemove(name, function() self:Clean() end)
    self.items[#self.items + 1] = { "function", function() if IsValid(ent) then ent:RemoveCallOnRemove(name) end end }
end

function Trove:Clean()
    if self.cleaning then return end
    self.cleaning = true

    local items = self.items
    while #items > 0 do
        local item = table.remove(items)
        local ok, err = pcall(CleanItem, item)
        if not ok then ErrorNoHaltWithStack(err) end
    end

    self.cleaning = false
end

Trove.Destroy = Trove.Clean
