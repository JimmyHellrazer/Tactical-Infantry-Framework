local TASK = rtxlib.task
local create, resume, yield, running = coroutine.create, coroutine.resume, coroutine.yield, coroutine.running
local floor, select, unpack = math.floor, select, unpack

local Handle = {}
Handle.__index = Handle

function Handle:Cancel()
    self.cancelled = true
end

Handle.Destroy = Handle.Cancel

local coPool, coPoolN = {}, 0
local coToHandle = setmetatable({}, { __mode = "k" })
local activeHandle
local sliceStart = 0

local function Report(err)
    if ErrorNoHaltWithStack then
        ErrorNoHaltWithStack(err)
    else
        error(err)
    end
end

local function Call(handle, fn, ...)
    fn(...)
    handle.done = true
    coToHandle[handle.co] = nil
end

local function Worker()
    while true do
        Call(yield())
        local co = running()
        coPoolN = coPoolN + 1
        coPool[coPoolN] = co
    end
end

local function AcquireCo()
    if coPoolN > 0 then
        local co = coPool[coPoolN]
        coPool[coPoolN] = nil
        coPoolN = coPoolN - 1
        return co
    end
    local co = create(Worker)
    resume(co)
    return co
end

local function ResumeTask(handle, ...)
    if handle.cancelled or handle.done then return end

    local prevHandle, prevSlice = activeHandle, sliceStart
    activeHandle = handle
    sliceStart = SysTime()
    local ok, err = resume(handle.co, ...)
    activeHandle = prevHandle
    sliceStart = prevSlice

    if not ok then
        handle.done = true
        coToHandle[handle.co] = nil
        Report(err)
    end
end

local function NewHandle(co)
    local handle = setmetatable({ co = co, cancelled = false, done = false }, Handle)
    if co then coToHandle[co] = handle end
    return handle
end

local function CurrentHandle()
    local co = running()
    if not co then error("rtxlib.task: must be called inside a coroutine", 3) end
    local handle = coToHandle[co]
    if not handle then
        handle = NewHandle(co)
    end
    return handle
end

local function HeapPush(heap, entry)
    local n = heap.n + 1
    heap.n = n
    heap[n] = entry
    local at = entry.at
    while n > 1 do
        local parent = floor(n * 0.5)
        if at >= heap[parent].at then break end
        heap[n], heap[parent] = heap[parent], heap[n]
        n = parent
    end
end

local function HeapPop(heap)
    local n = heap.n
    if n == 0 then return end

    local top = heap[1]
    heap[1] = heap[n]
    heap[n] = nil
    n = n - 1
    heap.n = n

    local i = 1
    while true do
        local l, r = i * 2, i * 2 + 1
        local best = i
        if l <= n and heap[l].at < heap[best].at then best = l end
        if r <= n and heap[r].at < heap[best].at then best = r end
        if best == i then break end
        heap[i], heap[best] = heap[best], heap[i]
        i = best
    end
    return top
end

local entryPool, entryPoolN = {}, 0

local function AllocEntry()
    if entryPoolN > 0 then
        local e = entryPool[entryPoolN]
        entryPool[entryPoolN] = nil
        entryPoolN = entryPoolN - 1
        return e
    end
    return {}
end

local function FreeEntry(e)
    e.handle, e.fn, e.a1, e.a2, e.a3, e.args = nil, nil, nil, nil, nil, nil
    entryPoolN = entryPoolN + 1
    entryPool[entryPoolN] = e
end

local gameHeap = { n = 0 }
local realHeap = { n = 0 }
local frameA, frameAN = {}, 0
local frameB = {}

local function QueueEntry(e, nArgs, ...)
    e.nArgs = nArgs
    if nArgs == 1 then
        e.a1 = ...
    elseif nArgs == 2 then
        e.a1, e.a2 = ...
    elseif nArgs == 3 then
        e.a1, e.a2, e.a3 = ...
    elseif nArgs > 3 then
        e.args = { ... }
    end
end

local function RunEntry(e, now)
    local handle = e.handle
    if handle.cancelled or handle.done then return end

    local fn = e.fn
    if fn then
        local co = AcquireCo()
        handle.co = co
        coToHandle[co] = handle
        local nArgs = e.nArgs
        if nArgs == 0 then
            ResumeTask(handle, handle, fn)
        elseif nArgs == 1 then
            ResumeTask(handle, handle, fn, e.a1)
        elseif nArgs == 2 then
            ResumeTask(handle, handle, fn, e.a1, e.a2)
        elseif nArgs == 3 then
            ResumeTask(handle, handle, fn, e.a1, e.a2, e.a3)
        else
            ResumeTask(handle, handle, fn, unpack(e.args, 1, nArgs))
        end
    else
        ResumeTask(handle, now - e.started)
    end
end

function TASK.Spawn(fn, ...)
    local co = AcquireCo()
    local handle = NewHandle(co)
    ResumeTask(handle, handle, fn, ...)
    return handle
end

function TASK.Defer(fn, ...)
    local handle = NewHandle(nil)
    local e = AllocEntry()
    e.handle = handle
    e.fn = fn
    e.started = CurTime()
    QueueEntry(e, select("#", ...), ...)
    frameAN = frameAN + 1
    frameA[frameAN] = e
    return handle
end

local function ScheduleDelay(heap, now, seconds, fn, ...)
    local handle = NewHandle(nil)
    local e = AllocEntry()
    e.handle = handle
    e.fn = fn
    e.started = now
    e.at = now + (seconds or 0)
    QueueEntry(e, select("#", ...), ...)
    HeapPush(heap, e)
    return handle
end

function TASK.Delay(seconds, fn, ...)
    return ScheduleDelay(gameHeap, CurTime(), seconds, fn, ...)
end

function TASK.DelayReal(seconds, fn, ...)
    return ScheduleDelay(realHeap, RealTime(), seconds, fn, ...)
end

function TASK.NextFrame()
    local handle = CurrentHandle()
    local e = AllocEntry()
    e.handle = handle
    e.fn = nil
    e.started = CurTime()
    frameAN = frameAN + 1
    frameA[frameAN] = e
    return yield()
end

function TASK.Wait(seconds)
    if not seconds or seconds <= 0 then return TASK.NextFrame() end

    local handle = CurrentHandle()
    local now = CurTime()
    local e = AllocEntry()
    e.handle = handle
    e.fn = nil
    e.started = now
    e.at = now + seconds
    HeapPush(gameHeap, e)
    return yield()
end

function TASK.WaitReal(seconds)
    if not seconds or seconds <= 0 then return TASK.NextFrame() end

    local handle = CurrentHandle()
    local now = RealTime()
    local e = AllocEntry()
    e.handle = handle
    e.fn = nil
    e.started = now
    e.at = now + seconds
    HeapPush(realHeap, e)
    return yield()
end

function TASK.YieldIfOver(budgetMs)
    if (SysTime() - sliceStart) * 1000 < (budgetMs or 1) then return false end
    TASK.NextFrame()
    return true
end

function TASK.Cancel(handle)
    if handle then handle.cancelled = true end
end

function TASK.Running()
    return activeHandle or coToHandle[running()]
end

function TASK.Count()
    return gameHeap.n + realHeap.n + frameAN
end

function TASK.Step(now, realNow)
    now = now or CurTime()
    realNow = realNow or RealTime()

    if frameAN > 0 then
        local queue, n = frameA, frameAN
        frameA, frameAN = frameB, 0
        frameB = queue
        for i = 1, n do
            local e = queue[i]
            queue[i] = nil
            RunEntry(e, now)
            FreeEntry(e)
        end
    end

    while gameHeap.n > 0 and gameHeap[1].at <= now do
        local e = HeapPop(gameHeap)
        RunEntry(e, now)
        FreeEntry(e)
    end

    while realHeap.n > 0 and realHeap[1].at <= realNow do
        local e = HeapPop(realHeap)
        RunEntry(e, realNow)
        FreeEntry(e)
    end
end

hook.Add("Think", "rtxlib.task.Step", function()
    TASK.Step()
end)
