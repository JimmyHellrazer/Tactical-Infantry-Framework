local BENCH = rtxlib.bench
local gc, sformat, tsort = collectgarbage, string.format, table.sort
local min, max, floor, huge = math.min, math.max, math.floor, math.huge

local function RunLoop(fn, n)
    for _ = 1, n do fn() end
end

function BENCH.Measure(fn, iterations, warmup)
    iterations = iterations or 1000
    warmup = warmup or 200
    if warmup > 0 then RunLoop(fn, warmup) end

    gc("collect")
    gc("stop")
    local memBefore = gc("count")
    local t0 = SysTime()
    RunLoop(fn, iterations)
    local elapsed = SysTime() - t0
    local memAfter = gc("count")
    gc("restart")

    local totalMs = elapsed * 1000
    local avgUs = (elapsed * 1e6) / iterations
    local allocKB = max(0, memAfter - memBefore)
    local allocBytes = (allocKB * 1024) / iterations
    return avgUs, allocBytes, totalMs, allocKB
end

function BENCH.Run(fn, iterations, warmup)
    iterations = iterations or 1000
    local avgUs, allocBytes, totalMs, allocKB = BENCH.Measure(fn, iterations, warmup)
    return {
        iterations = iterations,
        totalMs = totalMs,
        avgUs = avgUs,
        allocKB = allocKB,
        allocBytes = allocBytes,
    }
end

function BENCH.Compare(cases, iterations, warmup)
    local results = {}
    if #cases > 0 then
        for i = 1, #cases do
            local entry = cases[i]
            local res = BENCH.Run(entry[2], iterations, warmup)
            res.name = entry[1]
            results[#results + 1] = res
        end
    else
        for name, fn in pairs(cases) do
            local res = BENCH.Run(fn, iterations, warmup)
            res.name = name
            results[#results + 1] = res
        end
    end

    tsort(results, function(a, b) return a.avgUs < b.avgUs end)
    local fastest = results[1] and results[1].avgUs or 0
    for i = 1, #results do
        local r = results[i]
        r.ratio = fastest > 0 and (r.avgUs / fastest) or 1
    end
    return results
end

function BENCH.Format(name, res)
    if res.ratio then
        return sformat("%s: %.3f us/op  %.2f B/op  (%.2fx, %d iters)", name or res.name or "?", res.avgUs, res.allocBytes, res.ratio, res.iterations)
    end
    return sformat("%s: %.3f us/op  %.2f B/op  (%d iters)", name or res.name or "?", res.avgUs, res.allocBytes, res.iterations)
end

local windowSize = 120
local trackAllocs = false
local scopes = {}
local scopeList, scopeCount = {}, 0
local counts = {}
local countList, countTotal = {}, 0

local stackScope, stackTime, stackMem, stackDepth = {}, {}, {}, 0

function BENCH.SetWindow(frames)
    windowSize = max(1, floor(frames or 120))
    for i = 1, scopeCount do
        local s = scopeList[i]
        s.head, s.count, s.sumMs, s.sumAlloc = 0, 0, 0, 0
    end
    for i = 1, countTotal do
        local c = countList[i]
        c.head, c.count, c.sum = 0, 0, 0
    end
end

function BENCH.TrackAllocs(enabled)
    trackAllocs = enabled == true
end

local function GetScope(name)
    local s = scopes[name]
    if s then return s end

    s = {
        name = name,
        depth = 0,
        samples = {},
        allocs = {},
        head = 0,
        count = 0,
        sumMs = 0,
        sumAlloc = 0,
        curMs = 0,
        curMaxMs = 0,
        curAlloc = 0,
        curCalls = 0,
        lastMs = 0,
        lastMaxMs = 0,
        lastAlloc = 0,
        lastCalls = 0,
        avgMs = 0,
        maxMs = 0,
        minMs = 0,
        avgAlloc = 0,
    }
    scopes[name] = s
    scopeCount = scopeCount + 1
    scopeList[scopeCount] = s
    return s
end

function BENCH.Begin(name)
    local s = GetScope(name)
    stackDepth = stackDepth + 1
    s.depth = stackDepth - 1
    stackScope[stackDepth] = s
    if trackAllocs then stackMem[stackDepth] = gc("count") end
    stackTime[stackDepth] = SysTime()
end

function BENCH.End()
    local d = stackDepth
    if d == 0 then return end

    local elapsed = (SysTime() - stackTime[d]) * 1000
    local alloc = trackAllocs and max(0, gc("count") - stackMem[d]) or 0
    local s = stackScope[d]
    stackScope[d] = nil
    stackDepth = d - 1

    s.curMs = s.curMs + elapsed
    if elapsed > s.curMaxMs then s.curMaxMs = elapsed end
    s.curAlloc = s.curAlloc + alloc
    s.curCalls = s.curCalls + 1
    return elapsed, alloc
end

local function GetCounter(name)
    local c = counts[name]
    if c then return c end

    c = {
        name = name,
        samples = {},
        head = 0,
        count = 0,
        sum = 0,
        cur = 0,
        last = 0,
        avg = 0,
    }
    counts[name] = c
    countTotal = countTotal + 1
    countList[countTotal] = c
    return c
end

function BENCH.Count(name, delta)
    local c = GetCounter(name)
    c.cur = c.cur + (delta or 1)
end

function BENCH.Wrap(name, fn)
    return function(...)
        BENCH.Begin(name)
        local r1, r2, r3, r4 = fn(...)
        BENCH.End()
        return r1, r2, r3, r4
    end
end

function BENCH.Frame()
    local win = windowSize
    for i = 1, scopeCount do
        local s = scopeList[i]
        local ms, maxCall, alloc, calls = s.curMs, s.curMaxMs, s.curAlloc, s.curCalls
        s.lastMs, s.lastMaxMs, s.lastAlloc, s.lastCalls = ms, maxCall, alloc, calls
        s.curMs, s.curMaxMs, s.curAlloc, s.curCalls = 0, 0, 0, 0

        local samples, allocs = s.samples, s.allocs
        local head = s.head % win + 1
        s.head = head

        if s.count == win then
            s.sumMs = s.sumMs - samples[head] + ms
            s.sumAlloc = s.sumAlloc - allocs[head] + alloc
        else
            s.count = s.count + 1
            s.sumMs = s.sumMs + ms
            s.sumAlloc = s.sumAlloc + alloc
        end
        samples[head] = ms
        allocs[head] = alloc

        local cnt = s.count
        s.avgMs = s.sumMs / cnt
        s.avgAlloc = s.sumAlloc / cnt

        local hi, lo = 0, huge
        for k = 1, cnt do
            local v = samples[k]
            if v > hi then hi = v end
            if v < lo then lo = v end
        end
        s.maxMs = hi
        s.minMs = lo < huge and lo or 0
    end

    for i = 1, countTotal do
        local c = countList[i]
        local v = c.cur
        c.last, c.cur = v, 0

        local samples = c.samples
        local head = c.head % win + 1
        c.head = head

        if c.count == win then
            c.sum = c.sum - samples[head] + v
        else
            c.count = c.count + 1
            c.sum = c.sum + v
        end
        samples[head] = v
        c.avg = c.sum / c.count
    end
end

function BENCH.Get(name)
    local s = scopes[name]
    if not s then return 0, 0, 0, 0, 0 end
    return s.lastMs, s.avgMs, s.maxMs, s.lastCalls, s.avgAlloc
end

function BENCH.GetCount(name)
    local c = counts[name]
    if not c then return 0, 0 end
    return c.last, c.avg
end

function BENCH.Scopes()
    return scopeList, scopeCount
end

function BENCH.Counts()
    return countList, countTotal
end

function BENCH.Reset(name)
    if name then
        local s = scopes[name]
        if s then
            s.head, s.count, s.sumMs, s.sumAlloc = 0, 0, 0, 0
            s.curMs, s.curMaxMs, s.curAlloc, s.curCalls = 0, 0, 0, 0
            s.lastMs, s.lastMaxMs, s.lastAlloc, s.lastCalls = 0, 0, 0, 0
            s.avgMs, s.maxMs, s.minMs, s.avgAlloc = 0, 0, 0, 0
        end
        local c = counts[name]
        if c then
            c.head, c.count, c.sum, c.cur, c.last, c.avg = 0, 0, 0, 0, 0, 0
        end
        return
    end
    for i = 1, scopeCount do
        scopes[scopeList[i].name] = nil
        scopeList[i] = nil
    end
    for i = 1, countTotal do
        counts[countList[i].name] = nil
        countList[i] = nil
    end
    scopeCount, countTotal, stackDepth = 0, 0, 0
end

local autoHook

function BENCH.AutoFrame(enabled, hookName)
    if autoHook then
        hook.Remove(autoHook, "rtxlib.bench.Frame")
        autoHook = nil
    end
    if enabled then
        autoHook = hookName or (CLIENT and "PostRender" or "Think")
        hook.Add(autoHook, "rtxlib.bench.Frame", BENCH.Frame)
    end
end

function BENCH.Draw(x, y, width, budgetMs)
    x, y = x or 12, y or 12
    width = width or 340
    budgetMs = budgetMs or 16.67

    surface.SetFont("DermaDefault")
    local _, lineH = surface.GetTextSize("Ay")
    local rowH = lineH + 4
    local h = rowH * (scopeCount + 1) + 8

    surface.SetDrawColor(15, 17, 20, 225)
    surface.DrawRect(x, y, width, h)

    surface.SetTextColor(255, 255, 255, 255)
    surface.SetTextPos(x + 8, y + 4)
    surface.DrawText(trackAllocs and "rtxlib.bench (avg / max ms, calls, KB)" or "rtxlib.bench (avg / max ms, calls)")

    local cy = y + 4 + rowH
    local barMax = width - 16
    for i = 1, scopeCount do
        local s = scopeList[i]
        local frac = min(s.avgMs / budgetMs, 1)
        if frac > 0 then
            local r = frac > 0.5 and 235 or floor(90 + frac * 290)
            local g = frac < 0.5 and 210 or floor(210 * (1 - (frac - 0.5) * 2))
            surface.SetDrawColor(r, max(g, 60), 70, 55)
            surface.DrawRect(x + 8, cy, floor(barMax * frac), rowH - 2)
        end

        local indent = s.depth * 10
        surface.SetTextColor(225, 225, 225, 255)
        surface.SetTextPos(x + 10 + indent, cy + 1)
        surface.DrawText(s.name)

        local stats
        if trackAllocs then
            stats = sformat("%.2f / %.2f  x%d  %.1fK", s.avgMs, s.maxMs, s.lastCalls, s.avgAlloc)
        else
            stats = sformat("%.2f / %.2f  x%d", s.avgMs, s.maxMs, s.lastCalls)
        end
        local sw = surface.GetTextSize(stats)
        surface.SetTextColor(175, 185, 195, 255)
        surface.SetTextPos(x + width - 10 - sw, cy + 1)
        surface.DrawText(stats)

        cy = cy + rowH
    end

    return width, h
end
