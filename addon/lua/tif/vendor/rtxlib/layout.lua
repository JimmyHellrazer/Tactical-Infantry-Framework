local LAYOUT = rtxlib.layout
local LRU = rtxlib.ds.LRU
local floor, min, max, huge = math.floor, math.min, math.max, math.huge
local sbyte, ssub, sfind, sgmatch, sformat = string.byte, string.sub, string.find, string.gmatch, string.format
local band = bit.band

local GROW = { kind = "grow", min = 0, max = huge, p = 0 }
local FIT = { kind = "fit", min = 0, max = huge, p = 0 }
local EMPTY_CFG = {}

local sizingPool, sizingCount, inFrame = {}, 0, false

local function AllocSizing(kind, minSize, maxSize, p)
    if not inFrame then
        return { kind = kind, min = minSize or 0, max = maxSize or huge, p = p or 0 }
    end
    sizingCount = sizingCount + 1
    local s = sizingPool[sizingCount]
    if not s then
        s = {}
        sizingPool[sizingCount] = s
    end
    s.kind = kind
    s.min = minSize or 0
    s.max = maxSize or huge
    s.p = p or 0
    return s
end

function LAYOUT.Grow(minSize, maxSize)
    if not minSize and not maxSize then return GROW end
    return AllocSizing("grow", minSize, maxSize, 0)
end

function LAYOUT.Fit(minSize, maxSize)
    if not minSize and not maxSize then return FIT end
    return AllocSizing("fit", minSize, maxSize, 0)
end

function LAYOUT.Percent(fraction, minSize, maxSize)
    return AllocSizing("percent", minSize, maxSize, fraction)
end

local function DefaultMeasure(text, font)
    surface.SetFont(font)
    return surface.GetTextSize(text)
end

local Measure = DefaultMeasure

function LAYOUT.SetMeasure(fn)
    Measure = fn or DefaultMeasure
end

local fonts = {}

function LAYOUT.SetFont(name, fn)
    fonts[name] = fn
end

local function MeasureText(text, font)
    local fn = fonts[font]
    if fn then return fn(text) end
    return Measure(text, font)
end

local cacheLimit = 512
local wordCache = {}

function LAYOUT.SetCacheSize(limit)
    cacheLimit = max(16, limit or 512)
    wordCache = {}
end

function LAYOUT.ClearCache()
    wordCache = {}
end

local function Words(text, font)
    local byFont = wordCache[font]
    if not byFont then
        byFont = LRU(cacheLimit)
        wordCache[font] = byFont
    end

    local entry = byFont:Get(text)
    if entry then return entry end

    entry = { words = {}, widths = {}, breaks = {}, lines = LRU(16) }
    local _, lineH = MeasureText("Ay", font)
    entry.space = MeasureText(" ", font)
    entry.lineH = lineH

    local longest, n = 0, 0
    if sfind(text, "\n", 1, true) then
        local pos, len = 1, #text
        while pos <= len + 1 do
            local nl = sfind(text, "\n", pos, true)
            local line = nl and ssub(text, pos, nl - 1) or ssub(text, pos)
            for word in sgmatch(line, "%S+") do
                n = n + 1
                local w = MeasureText(word, font)
                entry.words[n], entry.widths[n], entry.breaks[n] = word, w, false
                if w > longest then longest = w end
            end
            if n > 0 then entry.breaks[n] = true end
            if not nl then break end
            pos = nl + 1
        end
    else
        for word in sgmatch(text, "%S+") do
            n = n + 1
            local w = MeasureText(word, font)
            entry.words[n], entry.widths[n], entry.breaks[n] = word, w, false
            if w > longest then longest = w end
        end
    end

    entry.n = n
    entry.longest = longest
    entry.full = MeasureText(text, font)

    byFont:Set(text, entry)
    return entry
end

local function Truncate(text, font, width, suffix)
    local sw = MeasureText(suffix, font)
    if sw >= width then return suffix, sw end

    local lo, hi = 0, #text
    local best, bestW = suffix, sw
    while lo <= hi do
        local mid = floor((lo + hi) * 0.5)
        while mid > 0 and band(sbyte(text, mid + 1) or 0, 0xC0) == 0x80 do
            mid = mid - 1
        end
        local candidate = ssub(text, 1, mid) .. suffix
        local cw = MeasureText(candidate, font)
        if cw <= width then
            best, bestW = candidate, cw
            lo = mid + 1
            while lo <= hi and band(sbyte(text, lo + 1) or 0, 0xC0) == 0x80 do
                lo = lo + 1
            end
        else
            hi = mid - 1
        end
    end
    return best, bestW
end

local function Wrap(entry, text, font, width, wrap, ellipsis)
    local cache = entry.lines
    local key
    if wrap then
        key = floor(width)
    elseif ellipsis and entry.full > width then
        key = -2 - floor(width)
    else
        key = -1
    end

    local lines = cache:Get(key)
    if lines then return lines end

    lines = { widths = {} }
    local lineWidths = lines.widths
    if not wrap and ellipsis and entry.full > width then
        local suffix = type(ellipsis) == "string" and ellipsis or "..."
        local s, w = Truncate(text, font, width, suffix)
        lines[1], lineWidths[1] = s, w
        cache:Set(key, lines)
        return lines
    end

    local words, widths, breaks, space = entry.words, entry.widths, entry.breaks, entry.space
    local current, currentW = nil, 0
    local ln = 0
    for i = 1, entry.n do
        local word, w = words[i], widths[i]
        if current and wrap and currentW + space + w > width then
            ln = ln + 1
            lines[ln], lineWidths[ln] = current, currentW
            current, currentW = nil, 0
        end
        if current then
            current, currentW = current .. " " .. word, currentW + space + w
        else
            current, currentW = word, w
        end
        if breaks[i] then
            ln = ln + 1
            lines[ln], lineWidths[ln] = current, currentW
            current, currentW = nil, 0
        end
    end
    if current then
        ln = ln + 1
        lines[ln], lineWidths[ln] = current, currentW
    end
    if ln == 0 then lines[1], lineWidths[1] = "", 0 end

    cache:Set(key, lines)
    return lines
end

local elements, count = {}, 0
local stack, depth = {}, 0
local floats, floatCount = {}, 0
local commands, commandPool, commandCount, prevCommandCount = {}, {}, 0, 0
local byId = {}
local rootW, rootH = 0, 0

local wlStart, wlEnd, wlW, wlH, wlCount = {}, {}, {}, {}, 0

local ALIGN = { left = 0, top = 0, start = 0, center = 0.5, right = 1, bottom = 1, ["end"] = 1 }

local function Pad(cfg)
    local p = cfg.padding
    if not p then return 0, 0, 0, 0 end
    if type(p) == "number" then return p, p, p, p end
    return p[1] or 0, p[2] or 0, p[3] or 0, p[4] or 0
end

local function ResolveSizing(value)
    if value == nil then return "fit", 0, huge, 0 end
    if type(value) == "number" then return "fixed", value, value, 0 end
    return value.kind, value.min or 0, value.max or huge, value.p or 0
end

local function Clamp(v, lo, hi)
    return v < lo and lo or (v > hi and hi or v)
end

local function Element(cfg, kind)
    count = count + 1
    local e = elements[count]
    if not e then
        e = { children = {} }
        elements[count] = e
    end

    e.cfg = cfg
    e.kind = kind
    e.n = 0
    e.parent = nil
    e.anchorParent = nil
    e.floating = cfg.floating or nil
    e.floatRoot = nil
    e.floatOrder = 0
    e.w, e.h, e.minW, e.minH, e.x, e.y = 0, 0, 0, 0, 0, 0
    e.contentW, e.contentH = 0, 0
    e.clipX, e.clipY, e.clipW, e.clipH = 0, 0, 0, 0
    e.text, e.entry, e.lines = nil, nil, nil
    e.wlFrom, e.wlTo = 0, 0

    e.pl, e.pt, e.pr, e.pb = Pad(cfg)
    e.row = cfg.direction ~= "column"
    e.gap = cfg.gap or 0
    e.lineGap = cfg.lineGap or e.gap
    e.flexWrap = kind == "box" and cfg.wrap == true
    e.textWrap = cfg.wrap ~= false
    e.aspect = cfg.aspectRatio

    local kw, loW, hiW, pw = ResolveSizing(cfg.w)
    local kh, loH, hiH, ph = ResolveSizing(cfg.h)
    e.kw, e.loW, e.hiW, e.pw = kw, loW, hiW, pw
    e.kh, e.loH, e.hiH, e.ph = kh, loH, hiH, ph

    local clip = cfg.clip
    e.clip = clip ~= nil and clip ~= false
    if type(clip) == "table" then
        e.scrollX = cfg.scrollX or clip.x or 0
        e.scrollY = cfg.scrollY or clip.y or 0
    else
        e.scrollX = cfg.scrollX or 0
        e.scrollY = cfg.scrollY or 0
    end

    e.alignX = ALIGN[cfg.alignX or "left"] or 0
    e.alignY = ALIGN[cfg.alignY or "top"] or 0
    e.alignSelf = cfg.alignSelf
    e.justify = cfg.justify

    local parent = stack[depth]
    if e.floating then
        e.anchorParent = parent
        floatCount = floatCount + 1
        floats[floatCount] = e
        e.z = type(e.floating) == "table" and (e.floating.z or 0) or 0
    elseif parent then
        local pn = parent.n + 1
        parent.n = pn
        parent.children[pn] = e
        e.parent = parent
    end

    if cfg.id then byId[cfg.id] = e end
    return e
end

function LAYOUT.Begin(width, height)
    count, depth, floatCount, sizingCount, wlCount = 0, 0, 0, 0, 0
    inFrame = true
    rootW, rootH = width, height
    for k in pairs(byId) do byId[k] = nil end
end

function LAYOUT.Open(cfg)
    local e = Element(cfg or EMPTY_CFG, "box")
    depth = depth + 1
    stack[depth] = e
    return e
end

function LAYOUT.Text(text, cfg)
    local e = Element(cfg or EMPTY_CFG, "text")
    e.text = text
    return e
end

function LAYOUT.Image(material, cfg)
    local e = Element(cfg or EMPTY_CFG, "image")
    e.material = material
    return e
end

function LAYOUT.Close()
    stack[depth] = nil
    depth = depth - 1
end

local function FitX(e)
    local kw, lo, hi = e.kw, e.loW, e.hiW

    if e.kind == "text" then
        local entry = e.entry
        if kw == "fixed" then
            e.w, e.minW = lo, lo
        else
            e.w = Clamp(entry.full, lo, hi)
            local minBase = (not e.textWrap and not e.cfg.ellipsis) and entry.full or (e.textWrap and entry.longest or 0)
            e.minW = Clamp(minBase, lo, hi)
        end
        return
    end

    if e.kind == "image" then
        if kw == "fixed" then
            e.w, e.minW = lo, lo
        elseif e.aspect and e.kh == "fixed" then
            local w = Clamp(e.loH * e.aspect, lo, hi)
            e.w, e.minW = w, w
        elseif kw == "percent" then
            e.w, e.minW = 0, 0
        else
            e.w, e.minW = lo, lo
        end
        return
    end

    local pad = e.pl + e.pr
    local row = e.row
    local gap = e.gap
    local n, children = e.n, e.children

    local content, minContent = 0, 0
    if row then
        if e.flexWrap then
            for i = 1, n do
                local c = children[i]
                content = content + c.w
                if c.minW > minContent then minContent = c.minW end
            end
            if n > 1 then content = content + gap * (n - 1) end
        else
            for i = 1, n do
                local c = children[i]
                content = content + c.w
                minContent = minContent + c.minW
            end
            if n > 1 then
                local g = gap * (n - 1)
                content, minContent = content + g, minContent + g
            end
        end
    else
        for i = 1, n do
            local c = children[i]
            if c.w > content then content = c.w end
            if c.minW > minContent then minContent = c.minW end
        end
    end

    content, minContent = content + pad, minContent + pad
    e.contentW = content

    if kw == "fixed" then
        e.w, e.minW = lo, lo
    elseif kw == "percent" then
        e.w, e.minW = 0, 0
    elseif e.aspect and e.kh == "fixed" and kw == "fit" then
        local w = Clamp(e.loH * e.aspect, lo, hi)
        e.w, e.minW = w, w
    else
        e.w = Clamp(content, lo, hi)
        e.minW = Clamp(e.clip and lo or minContent, lo, hi)
    end
end

local function FitY(e)
    local kh, lo, hi = e.kh, e.loH, e.hiH

    if e.kind == "text" then
        local h = #e.lines * (e.cfg.lineHeight or e.entry.lineH)
        e.h = kh == "fixed" and lo or Clamp(h, lo, hi)
        e.minH = e.h
        return
    end

    if e.kind == "image" then
        if kh == "fixed" then
            e.h, e.minH = lo, lo
        elseif e.aspect then
            local h = Clamp(e.w / e.aspect, lo, hi)
            e.h, e.minH = h, h
        elseif kh == "percent" then
            e.h, e.minH = 0, 0
        else
            e.h, e.minH = lo, lo
        end
        return
    end

    local pad = e.pt + e.pb
    local row = e.row
    local gap = e.gap
    local n, children = e.n, e.children

    local content, minContent = 0, 0
    if e.flexWrap and row then
        local innerW = max(0, e.w - e.pl - e.pr)
        local from = wlCount + 1
        local startIdx, lineW, lineH, maxLineW = 1, 0, 0, 0
        for i = 1, n do
            local c = children[i]
            local cw, ch = c.w, c.h
            if i > startIdx and lineW + gap + cw > innerW then
                wlCount = wlCount + 1
                wlStart[wlCount], wlEnd[wlCount], wlW[wlCount], wlH[wlCount] = startIdx, i - 1, lineW, lineH
                if lineW > maxLineW then maxLineW = lineW end
                content = content + lineH
                startIdx, lineW, lineH = i, cw, ch
            else
                lineW = i > startIdx and (lineW + gap + cw) or cw
                if ch > lineH then lineH = ch end
            end
        end
        if n > 0 then
            wlCount = wlCount + 1
            wlStart[wlCount], wlEnd[wlCount], wlW[wlCount], wlH[wlCount] = startIdx, n, lineW, lineH
            if lineW > maxLineW then maxLineW = lineW end
            content = content + lineH
            local numLines = wlCount - from + 1
            if numLines > 1 then content = content + e.lineGap * (numLines - 1) end
        end
        e.wlFrom, e.wlTo = from, wlCount
        e.contentW = maxLineW + e.pl + e.pr
        minContent = content
    elseif not row then
        for i = 1, n do
            local c = children[i]
            content = content + c.h
            minContent = minContent + c.minH
        end
        if n > 1 then
            local g = gap * (n - 1)
            content, minContent = content + g, minContent + g
        end
    else
        for i = 1, n do
            local c = children[i]
            if c.h > content then content = c.h end
            if c.minH > minContent then minContent = c.minH end
        end
    end

    content, minContent = content + pad, minContent + pad
    e.contentH = content

    if kh == "fixed" then
        e.h, e.minH = lo, lo
    elseif kh == "percent" then
        e.h, e.minH = 0, 0
    elseif e.aspect then
        local h = Clamp(e.w / e.aspect, lo, hi)
        e.h, e.minH = h, h
    else
        e.h = Clamp(content, lo, hi)
        e.minH = Clamp(e.clip and lo or minContent, lo, hi)
    end
end

local grow, shrink = {}, {}

local function SizeFloating(e, horizontal)
    local f = e.floating
    local useRoot = (type(f) == "table" and f.anchor == "root") or not e.anchorParent
    local avail
    if horizontal then
        avail = useRoot and rootW or e.anchorParent.w
        local kind = e.kw
        if kind == "grow" then e.w = Clamp(avail, e.loW, e.hiW)
        elseif kind == "percent" then e.w = Clamp(avail * e.pw, e.loW, e.hiW)
        elseif kind ~= "fixed" and e.w > avail then e.w = max(e.minW, avail) end
    else
        avail = useRoot and rootH or e.anchorParent.h
        local kind = e.kh
        if kind == "grow" then e.h = Clamp(avail, e.loH, e.hiH)
        elseif kind == "percent" then e.h = Clamp(avail * e.ph, e.loH, e.hiH)
        elseif kind ~= "fixed" and e.h > avail then e.h = max(e.minH, avail) end
    end
end

local function DistributeBoxX(e)
    local inner = e.w - e.pl - e.pr
    local children, n = e.children, e.n
    if n == 0 then return end

    if e.row then
        if e.flexWrap then
            for i = 1, n do
                local c = children[i]
                if c.kw == "percent" then
                    local s = Clamp(inner * c.pw, c.loW, c.hiW)
                    c.w, c.minW = s, s
                elseif c.kw == "grow" then
                    c.w = Clamp(inner, c.loW, c.hiW)
                elseif c.kw ~= "fixed" and c.w > inner then
                    c.w = max(c.minW, inner)
                end
            end
            return
        end

        local avail = inner - (n > 1 and e.gap * (n - 1) or 0)
        local used, gn, sn = 0, 0, 0
        for i = 1, n do
            local c = children[i]
            local kind = c.kw
            if kind == "percent" then
                local s = Clamp(avail * c.pw, c.loW, c.hiW)
                c.w, c.minW = s, s
            end
            used = used + c.w
            if kind == "grow" then gn = gn + 1 grow[gn] = c end
            if kind ~= "fixed" and kind ~= "percent" then sn = sn + 1 shrink[sn] = c end
        end

        local remaining = avail - used
        while remaining > 0.01 and gn > 0 do
            local smallest, second, k = huge, huge, 0
            for i = 1, gn do
                local s = grow[i].w
                if s < smallest then smallest, second = s, smallest
                elseif s > smallest and s < second then second = s end
            end
            for i = 1, gn do if grow[i].w == smallest then k = k + 1 end end

            local add = min(second - smallest, remaining / k)
            local applied, removed = 0, false
            for i = gn, 1, -1 do
                local c = grow[i]
                local s = c.w
                if s == smallest then
                    local hi = c.hiW
                    local new = min(s + add, hi)
                    applied = applied + (new - s)
                    c.w = new
                    if new >= hi then
                        grow[i] = grow[gn]
                        grow[gn] = nil
                        gn = gn - 1
                        removed = true
                    end
                end
            end
            remaining = remaining - applied
            if applied <= 1e-6 and not removed then break end
        end

        while remaining < -0.01 and sn > 0 and not e.clip do
            local largest, second, k = -huge, -huge, 0
            for i = 1, sn do
                local s = shrink[i].w
                if s > largest then largest, second = s, largest
                elseif s < largest and s > second then second = s end
            end
            for i = 1, sn do if shrink[i].w == largest then k = k + 1 end end

            local cut = second == -huge and (-remaining / k) or min(largest - second, -remaining / k)
            local applied, removed = 0, false
            for i = sn, 1, -1 do
                local c = shrink[i]
                local s, minSize = c.w, c.minW
                if s == largest then
                    local new = max(s - cut, minSize)
                    applied = applied + (s - new)
                    c.w = new
                    if new <= minSize then
                        shrink[i] = shrink[sn]
                        shrink[sn] = nil
                        sn = sn - 1
                        removed = true
                    end
                end
            end
            remaining = remaining + applied
            if applied <= 1e-6 and not removed then break end
        end

        for i = 1, gn do grow[i] = nil end
        for i = 1, sn do shrink[i] = nil end
    else
        for i = 1, n do
            local c = children[i]
            local kind = c.kw
            local size = c.w
            if kind == "percent" then
                size = Clamp(inner * c.pw, c.loW, c.hiW)
            elseif kind == "grow" or c.alignSelf == "stretch" then
                size = Clamp(inner, c.loW, c.hiW)
            elseif kind ~= "fixed" and size > inner and not e.clip then
                size = max(c.minW, inner)
            end
            c.w = size
        end
    end
end

local function DistributeBoxY(e)
    local inner = e.h - e.pt - e.pb
    local children, n = e.children, e.n
    if n == 0 then return end

    if not e.row then
        local avail = inner - (n > 1 and e.gap * (n - 1) or 0)
        local used, gn, sn = 0, 0, 0
        for i = 1, n do
            local c = children[i]
            local kind = c.kh
            if kind == "percent" then
                local s = Clamp(avail * c.ph, c.loH, c.hiH)
                c.h, c.minH = s, s
            end
            used = used + c.h
            if kind == "grow" then gn = gn + 1 grow[gn] = c end
            if kind ~= "fixed" and kind ~= "percent" then sn = sn + 1 shrink[sn] = c end
        end

        local remaining = avail - used
        while remaining > 0.01 and gn > 0 do
            local smallest, second, k = huge, huge, 0
            for i = 1, gn do
                local s = grow[i].h
                if s < smallest then smallest, second = s, smallest
                elseif s > smallest and s < second then second = s end
            end
            for i = 1, gn do if grow[i].h == smallest then k = k + 1 end end

            local add = min(second - smallest, remaining / k)
            local applied, removed = 0, false
            for i = gn, 1, -1 do
                local c = grow[i]
                local s = c.h
                if s == smallest then
                    local hi = c.hiH
                    local new = min(s + add, hi)
                    applied = applied + (new - s)
                    c.h = new
                    if new >= hi then
                        grow[i] = grow[gn]
                        grow[gn] = nil
                        gn = gn - 1
                        removed = true
                    end
                end
            end
            remaining = remaining - applied
            if applied <= 1e-6 and not removed then break end
        end

        while remaining < -0.01 and sn > 0 and not e.clip do
            local largest, second, k = -huge, -huge, 0
            for i = 1, sn do
                local s = shrink[i].h
                if s > largest then largest, second = s, largest
                elseif s < largest and s > second then second = s end
            end
            for i = 1, sn do if shrink[i].h == largest then k = k + 1 end end

            local cut = second == -huge and (-remaining / k) or min(largest - second, -remaining / k)
            local applied, removed = 0, false
            for i = sn, 1, -1 do
                local c = shrink[i]
                local s, minSize = c.h, c.minH
                if s == largest then
                    local new = max(s - cut, minSize)
                    applied = applied + (s - new)
                    c.h = new
                    if new <= minSize then
                        shrink[i] = shrink[sn]
                        shrink[sn] = nil
                        sn = sn - 1
                        removed = true
                    end
                end
            end
            remaining = remaining + applied
            if applied <= 1e-6 and not removed then break end
        end

        for i = 1, gn do grow[i] = nil end
        for i = 1, sn do shrink[i] = nil end
    elseif e.flexWrap then
        for l = e.wlFrom, e.wlTo do
            local lh = wlH[l]
            for i = wlStart[l], wlEnd[l] do
                local c = children[i]
                if c.kh == "grow" or c.alignSelf == "stretch" then
                    c.h = Clamp(lh, c.loH, c.hiH)
                end
            end
        end
    else
        for i = 1, n do
            local c = children[i]
            local kind = c.kh
            local size = c.h
            if kind == "percent" then
                size = Clamp(inner * c.ph, c.loH, c.hiH)
            elseif kind == "grow" or c.alignSelf == "stretch" then
                size = Clamp(inner, c.loH, c.hiH)
            elseif kind ~= "fixed" and size > inner and not e.clip then
                size = max(c.minH, inner)
            end
            c.h = size
        end
    end
end

local function RootSize(root, horizontal)
    if horizontal then
        local kind = root.kw
        if kind == "grow" then root.w = Clamp(rootW, root.loW, root.hiW)
        elseif kind == "percent" then root.w = Clamp(rootW * root.pw, root.loW, root.hiW)
        elseif kind ~= "fixed" and root.w > rootW then root.w = max(root.minW, rootW) end
    else
        local kind = root.kh
        if kind == "grow" then root.h = Clamp(rootH, root.loH, root.hiH)
        elseif kind == "percent" then root.h = Clamp(rootH * root.ph, root.loH, root.hiH)
        elseif kind ~= "fixed" and root.h > rootH then root.h = max(root.minH, rootH) end
    end
end

local function PlaceFloating(e)
    local f = e.floating
    local ax, ay, aw, ah
    local useRoot = (type(f) == "table" and f.anchor == "root") or not e.anchorParent
    if useRoot then
        ax, ay, aw, ah = 0, 0, rootW, rootH
    else
        local p = e.anchorParent
        ax, ay, aw, ah = p.x, p.y, p.w, p.h
    end

    if type(f) == "table" then
        local atX = ALIGN[f.attachX or "left"] or 0
        local atY = ALIGN[f.attachY or "top"] or 0
        local sfX = ALIGN[f.selfX or "left"] or 0
        local sfY = ALIGN[f.selfY or "top"] or 0
        e.x = ax + aw * atX - e.w * sfX + (f.x or 0)
        e.y = ay + ah * atY - e.h * sfY + (f.y or 0)
    else
        e.x = ax + (e.cfg.x or 0)
        e.y = ay + (e.cfg.y or 0)
    end
end

local function JustifyLayout(justify, alignFallback, inner, total, gap, n)
    local extra = inner - total
    if justify == "between" then
        if n > 1 and extra > 0 then return 0, gap + extra / (n - 1) end
        return 0, gap
    elseif justify == "around" then
        if n > 0 and extra > 0 then
            local step = extra / n
            return step * 0.5, gap + step
        end
        return 0, gap
    elseif justify == "evenly" then
        if n > 0 and extra > 0 then
            local step = extra / (n + 1)
            return step, gap + step
        end
        return 0, gap
    end
    local factor = justify and ALIGN[justify] or alignFallback
    return extra * factor, gap
end

local function PlaceBox(e)
    local n = e.n
    if n == 0 then return end

    local children = e.children
    local pl, pt, pr, pb = e.pl, e.pt, e.pr, e.pb
    local innerW, innerH = e.w - pl - pr, e.h - pt - pb
    local ox, oy = e.x + pl - e.scrollX, e.y + pt - e.scrollY
    local gap = e.gap
    local alignX, alignY = e.alignX, e.alignY
    local justify = e.justify

    if e.flexWrap and e.row then
        local numLines = e.wlTo - e.wlFrom + 1
        local totalH = 0
        for l = e.wlFrom, e.wlTo do totalH = totalH + wlH[l] end
        if numLines > 1 then totalH = totalH + e.lineGap * (numLines - 1) end

        local cy = oy + (innerH - totalH) * alignY
        for l = e.wlFrom, e.wlTo do
            local s, en, lw, lh = wlStart[l], wlEnd[l], wlW[l], wlH[l]
            local lineN = en - s + 1
            local lead, stepGap = JustifyLayout(justify, alignX, innerW, lw, gap, lineN)
            local cx = ox + lead
            for i = s, en do
                local c = children[i]
                local ca = c.alignSelf and ALIGN[c.alignSelf] or alignY
                c.x = cx
                c.y = cy + (lh - c.h) * ca
                cx = cx + c.w + stepGap
            end
            cy = cy + lh + e.lineGap
        end
        return
    end

    local row = e.row
    local total = 0
    if row then
        for i = 1, n do total = total + children[i].w end
    else
        for i = 1, n do total = total + children[i].h end
    end
    if n > 1 then total = total + gap * (n - 1) end

    if row then
        local lead, stepGap = JustifyLayout(justify, alignX, innerW, total, gap, n)
        local cursor = ox + lead
        for i = 1, n do
            local c = children[i]
            local ca = c.alignSelf and ALIGN[c.alignSelf] or alignY
            c.x = cursor
            c.y = oy + (innerH - c.h) * ca
            cursor = cursor + c.w + stepGap
        end
    else
        local lead, stepGap = JustifyLayout(justify, alignY, innerH, total, gap, n)
        local cursor = oy + lead
        for i = 1, n do
            local c = children[i]
            local ca = c.alignSelf and ALIGN[c.alignSelf] or alignX
            c.y = cursor
            c.x = ox + (innerW - c.w) * ca
            cursor = cursor + c.h + stepGap
        end
    end
end

local function Command(kind, e)
    commandCount = commandCount + 1
    local cmd = commandPool[commandCount]
    if not cmd then
        cmd = {}
        commandPool[commandCount] = cmd
    end
    commands[commandCount] = cmd
    cmd.kind, cmd.x, cmd.y, cmd.w, cmd.h, cmd.id = kind, e.x, e.y, e.w, e.h, e.cfg.id
    return cmd
end

local clipStackX, clipStackY, clipStackR, clipStackB, clipDepth = {}, {}, {}, {}, 0
local emitOrder, emitCount = {}, 0

local function IntersectClip(x, y, w, h)
    if clipDepth == 0 then return x, y, w, h end
    local px, py, pr, pb = clipStackX[clipDepth], clipStackY[clipDepth], clipStackR[clipDepth], clipStackB[clipDepth]
    local nx = x > px and x or px
    local ny = y > py and y or py
    local nr = (x + w) < pr and (x + w) or pr
    local nb = (y + h) < pb and (y + h) or pb
    return nx, ny, max(0, nr - nx), max(0, nb - ny)
end

local function EmitRectBorder(e, cfg, x, y, w, h, color)
    local cmd = Command("rect", e)
    cmd.x, cmd.y, cmd.w, cmd.h = x, y, w, h
    cmd.color, cmd.radius = color, 0
end

local function Emit(e, floatRoot, floatOrder)
    local cfg = e.cfg
    e.floatRoot = floatRoot
    e.floatOrder = floatOrder
    e.clipX, e.clipY, e.clipW, e.clipH = IntersectClip(e.x, e.y, e.w, e.h)
    emitCount = emitCount + 1
    emitOrder[emitCount] = e

    if e.kind == "text" then
        local lineH = cfg.lineHeight or e.entry.lineH
        local align = ALIGN[cfg.align or "left"] or 0
        local lines = e.lines
        local font = cfg.font or "DermaDefault"
        local color = cfg.color
        for i = 1, #lines do
            local line, lw = lines[i], lines.widths[i]
            local cmd = Command("text", e)
            cmd.x = e.x + (e.w - lw) * align
            cmd.y = e.y + (i - 1) * lineH
            cmd.w, cmd.h = lw, lineH
            cmd.text, cmd.font, cmd.color = line, font, color
        end
        return
    end

    if e.kind == "image" then
        local cmd = Command("image", e)
        cmd.material = e.material
        cmd.color = cfg.color
        cmd.u0, cmd.v0, cmd.u1, cmd.v1 = cfg.u0, cfg.v0, cfg.u1, cfg.v1
        return
    end

    if cfg.color then
        local cmd = Command("rect", e)
        cmd.color, cmd.radius = cfg.color, cfg.radius or 0
    end

    if cfg.custom then
        local cmd = Command("custom", e)
        cmd.custom = cfg.custom
    end

    local pushedClip = false
    if e.clip then
        local cx, cy, cw, ch = e.clipX, e.clipY, e.clipW, e.clipH
        clipDepth = clipDepth + 1
        clipStackX[clipDepth], clipStackY[clipDepth], clipStackR[clipDepth], clipStackB[clipDepth] = cx, cy, cx + cw, cy + ch
        local cmd = Command("scissor_push", e)
        cmd.x, cmd.y, cmd.w, cmd.h = cx, cy, cw, ch
        pushedClip = true
    end

    local n, children = e.n, e.children
    for i = 1, n do Emit(children[i], floatRoot, floatOrder) end

    local border = cfg.border
    if border and border.betweenChildren and border.betweenChildren > 0 and n > 1 then
        local bw = border.betweenChildren
        local col = border.color
        if e.row then
            local by, bh = e.y + e.pt, e.h - e.pt - e.pb
            for i = 2, n do
                local prev, c = children[i - 1], children[i]
                local gx = (prev.x + prev.w + c.x - bw) * 0.5
                EmitRectBorder(e, cfg, gx, by, bw, bh, col)
            end
        else
            local bx, bwid = e.x + e.pl, e.w - e.pl - e.pr
            for i = 2, n do
                local prev, c = children[i - 1], children[i]
                local gy = (prev.y + prev.h + c.y - bw) * 0.5
                EmitRectBorder(e, cfg, bx, gy, bwid, bw, col)
            end
        end
    end

    if pushedClip then
        clipDepth = clipDepth - 1
        local cmd = Command("scissor_pop", e)
        if clipDepth > 0 then
            local px, py = clipStackX[clipDepth], clipStackY[clipDepth]
            cmd.x, cmd.y, cmd.w, cmd.h, cmd.restore = px, py, clipStackR[clipDepth] - px, clipStackB[clipDepth] - py, true
        else
            cmd.x, cmd.y, cmd.w, cmd.h, cmd.restore = 0, 0, 0, 0, false
        end
    end

    if border then
        local col = border.color
        if border.l or border.t or border.r or border.b then
            local bl, bt, br, bb = border.l or 0, border.t or 0, border.r or 0, border.b or 0
            if bt > 0 then EmitRectBorder(e, cfg, e.x, e.y, e.w, bt, col) end
            if bb > 0 then EmitRectBorder(e, cfg, e.x, e.y + e.h - bb, e.w, bb, col) end
            if bl > 0 then EmitRectBorder(e, cfg, e.x, e.y + bt, bl, e.h - bt - bb, col) end
            if br > 0 then EmitRectBorder(e, cfg, e.x + e.w - br, e.y + bt, br, e.h - bt - bb, col) end
        elseif border.width == nil or border.width > 0 then
            local cmd = Command("border", e)
            cmd.color, cmd.width = col, border.width or 1
        end
    end
end

local function SortFloats()
    for i = 2, floatCount do
        local f = floats[i]
        local z = f.z
        local j = i - 1
        while j >= 1 and floats[j].z > z do
            floats[j + 1] = floats[j]
            j = j - 1
        end
        floats[j + 1] = f
    end
end

function LAYOUT.End()
    inFrame = false
    if count == 0 then
        for i = 1, prevCommandCount do commands[i] = nil end
        prevCommandCount, commandCount, emitCount = 0, 0, 0
        return commands, 0
    end

    local root = elements[1]

    for i = 1, count do
        local e = elements[i]
        if e.kind == "text" then
            e.entry = Words(e.text, e.cfg.font or "DermaDefault")
            e.lines = nil
        end
    end

    for i = count, 1, -1 do FitX(elements[i]) end
    RootSize(root, true)
    for i = 1, count do
        local e = elements[i]
        if e.floating then SizeFloating(e, true) end
        if e.kind == "box" then DistributeBoxX(e) end
    end

    for i = count, 1, -1 do
        local e = elements[i]
        if e.kind == "text" then
            e.lines = Wrap(e.entry, e.text, e.cfg.font or "DermaDefault", e.w, e.textWrap, e.cfg.ellipsis)
        end
        FitY(e)
    end
    RootSize(root, false)
    for i = 1, count do
        local e = elements[i]
        if e.floating then SizeFloating(e, false) end
        if e.kind == "box" then DistributeBoxY(e) end
    end

    root.x, root.y = root.cfg.x or 0, root.cfg.y or 0
    for i = 1, count do
        local e = elements[i]
        if e.floating then PlaceFloating(e) end
        if e.kind == "box" then PlaceBox(e) end
    end

    commandCount, clipDepth, emitCount = 0, 0, 0
    if not root.floating then Emit(root, nil, 0) end

    if floatCount > 0 then
        if floatCount > 1 then SortFloats() end
        for i = 1, floatCount do
            clipDepth = 0
            Emit(floats[i], floats[i], i)
        end
    end

    for i = commandCount + 1, prevCommandCount do commands[i] = nil end
    prevCommandCount = commandCount

    return commands, commandCount
end

function LAYOUT.Get(id)
    local e = byId[id]
    if not e then return end
    return e.x, e.y, e.w, e.h
end

function LAYOUT.ClipRect(id)
    local e = byId[id]
    if not e then return end
    return e.clipX, e.clipY, e.clipW, e.clipH
end

function LAYOUT.ContentSize(id)
    local e = byId[id]
    if not e then return end
    return e.contentW, e.contentH
end

local function PointInRect(mx, my, x, y, w, h)
    return w > 0 and h > 0 and mx >= x and my >= y and mx < x + w and my < y + h
end

function LAYOUT.PointerOver(id, mx, my)
    local e = byId[id]
    if not e then return false end
    if not PointInRect(mx, my, e.clipX, e.clipY, e.clipW, e.clipH) then return false end

    local order = e.floatOrder
    for i = floatCount, 1, -1 do
        local f = floats[i]
        if f.floatOrder <= order then break end
        if not (type(f.floating) == "table" and f.floating.passThrough) then
            if PointInRect(mx, my, f.clipX, f.clipY, f.clipW, f.clipH) then return false end
        end
    end
    return true
end

function LAYOUT.Hovered(mx, my)
    for i = emitCount, 1, -1 do
        local e = emitOrder[i]
        if PointInRect(mx, my, e.clipX, e.clipY, e.clipW, e.clipH) then
            if e.cfg.id then return e.cfg.id end
            if e.floating and not (type(e.floating) == "table" and e.floating.passThrough) then return nil end
        end
    end
end

function LAYOUT.Draw(cmds, n)
    n = n or #cmds
    local lastFont
    for i = 1, n do
        local cmd = cmds[i]
        local kind = cmd.kind
        if kind == "rect" then
            if cmd.radius > 0 then
                draw.RoundedBox(cmd.radius, cmd.x, cmd.y, cmd.w, cmd.h, cmd.color)
            else
                surface.SetDrawColor(cmd.color)
                surface.DrawRect(cmd.x, cmd.y, cmd.w, cmd.h)
            end
        elseif kind == "border" then
            surface.SetDrawColor(cmd.color)
            surface.DrawOutlinedRect(cmd.x, cmd.y, cmd.w, cmd.h, cmd.width)
        elseif kind == "text" then
            if cmd.font ~= lastFont then
                surface.SetFont(cmd.font)
                lastFont = cmd.font
            end
            surface.SetTextColor(cmd.color or color_white)
            surface.SetTextPos(cmd.x, cmd.y)
            surface.DrawText(cmd.text)
        elseif kind == "image" then
            surface.SetDrawColor(cmd.color or color_white)
            surface.SetMaterial(cmd.material)
            if cmd.u0 then
                surface.DrawTexturedRectUV(cmd.x, cmd.y, cmd.w, cmd.h, cmd.u0, cmd.v0, cmd.u1, cmd.v1)
            else
                surface.DrawTexturedRect(cmd.x, cmd.y, cmd.w, cmd.h)
            end
        elseif kind == "scissor_push" then
            render.SetScissorRect(cmd.x, cmd.y, cmd.x + cmd.w, cmd.y + cmd.h, true)
        elseif kind == "scissor_pop" then
            if cmd.restore then
                render.SetScissorRect(cmd.x, cmd.y, cmd.x + cmd.w, cmd.y + cmd.h, true)
            else
                render.SetScissorRect(0, 0, 0, 0, false)
            end
        elseif kind == "custom" then
            if type(cmd.custom) == "function" then
                cmd.custom(cmd.x, cmd.y, cmd.w, cmd.h, cmd)
                lastFont = nil
            end
        end
    end
end

local function Describe(kind, lo, hi, p)
    if kind == "fixed" then return tostring(lo) end
    if kind == "percent" then return floor(p * 100 + 0.5) .. "%" end
    local s = kind
    if lo > 0 or hi < huge then
        s = s .. "(" .. lo .. (hi < huge and ", " .. hi or "") .. ")"
    end
    return s
end

function LAYOUT.Snapshot()
    local out, index = {}, {}
    for i = 1, count do
        local e = elements[i]
        local cfg = e.cfg
        local parent = (e.parent or e.anchorParent) and index[e.parent or e.anchorParent]
        local s = {
            id = cfg.id, kind = e.kind, parent = parent, depth = parent and out[parent].depth + 1 or 0,
            x = e.x, y = e.y, w = e.w, h = e.h,
            pad = { e.pl, e.pt, e.pr, e.pb }, gap = e.gap,
            direction = e.kind == "box" and (cfg.direction or "row") or nil,
            sizeW = Describe(e.kw, e.loW, e.hiW, e.pw), sizeH = Describe(e.kh, e.loH, e.hiH, e.ph),
            text = e.text, gaps = {},
        }
        index[e] = i
        out[i] = s

        local gap = e.gap
        if e.kind == "box" and gap > 0 and not e.flexWrap then
            local row, gaps = e.row, s.gaps
            for k = 2, e.n do
                local prev, c = e.children[k - 1], e.children[k]
                local gn = #gaps
                if row then
                    local gx = prev.x + prev.w
                    gaps[gn + 1], gaps[gn + 2], gaps[gn + 3], gaps[gn + 4] = gx, e.y + e.pt, c.x - gx, e.h - e.pt - e.pb
                else
                    local gy = prev.y + prev.h
                    gaps[gn + 1], gaps[gn + 2], gaps[gn + 3], gaps[gn + 4] = e.x + e.pl, gy, e.w - e.pl - e.pr, c.y - gy
                end
            end
        end
    end
    return out
end

local DEBUG_COLORS = {
    { 255, 90, 90 }, { 255, 180, 60 }, { 240, 240, 80 }, { 90, 230, 120 },
    { 70, 200, 255 }, { 150, 120, 255 }, { 255, 110, 220 },
}

local function DebugColor(d)
    local c = DEBUG_COLORS[d % #DEBUG_COLORS + 1]
    return c[1], c[2], c[3]
end

local function Label(s)
    if s.id then return s.id end
    if s.kind == "text" then return '"' .. ssub(s.text, 1, 24) .. '"' end
    return s.kind
end

function LAYOUT.DrawDebug(snap, ox, oy, scale, mx, my)
    scale, ox, oy = scale or 1, ox or 0, oy or 0
    local hovered
    draw.NoTexture()

    for i = 1, #snap do
        local s = snap[i]
        local x, y, w, h = ox + s.x * scale, oy + s.y * scale, s.w * scale, s.h * scale
        local l, t, r, b = s.pad[1] * scale, s.pad[2] * scale, s.pad[3] * scale, s.pad[4] * scale

        surface.SetDrawColor(90, 230, 120, 40)
        if t > 0 then surface.DrawRect(x, y, w, t) end
        if b > 0 then surface.DrawRect(x, y + h - b, w, b) end
        if l > 0 then surface.DrawRect(x, y + t, l, h - t - b) end
        if r > 0 then surface.DrawRect(x + w - r, y + t, r, h - t - b) end

        local gaps = s.gaps
        surface.SetDrawColor(170, 90, 255, 55)
        for k = 1, #gaps, 4 do
            surface.DrawRect(ox + gaps[k] * scale, oy + gaps[k + 1] * scale, gaps[k + 2] * scale, gaps[k + 3] * scale)
        end

        local cr, cg, cb = DebugColor(s.depth)
        surface.SetDrawColor(cr, cg, cb, 200)
        surface.DrawOutlinedRect(x, y, max(w, 1), max(h, 1), 1)

        if mx and mx >= x and my >= y and mx < x + max(w, 1) and my < y + max(h, 1) then
            if not hovered or s.depth >= snap[hovered].depth then hovered = i end
        end
    end

    if hovered then
        local s = snap[hovered]
        local x, y, w, h = ox + s.x * scale, oy + s.y * scale, s.w * scale, s.h * scale
        surface.SetDrawColor(255, 255, 255, 45)
        surface.DrawRect(x, y, w, h)
        surface.SetDrawColor(255, 255, 255, 255)
        surface.DrawOutlinedRect(x - 1, y - 1, w + 2, h + 2, 1)
    end
    return hovered
end

function LAYOUT.DrawDebugInfo(snap, i, ox, oy, scale)
    local s = snap[i]
    if not s then return end
    scale, ox, oy = scale or 1, ox or 0, oy or 0
    local x, y, h = ox + s.x * scale, oy + s.y * scale, s.h * scale

    local info = sformat("%s  %gx%g at %g, %g  w %s  h %s", Label(s), s.w, s.h, s.x, s.y, s.sizeW, s.sizeH)
    if s.kind == "box" then
        local p = s.pad
        info = info .. sformat("  %s  pad %g %g %g %g  gap %g", s.direction, p[1], p[2], p[3], p[4], s.gap)
    end
    surface.SetFont("DermaDefault")
    local tw, th = surface.GetTextSize(info)
    local tx, ty = max(4, min(x, ScrW() - tw - 8)), y - th - 6
    if ty < 2 then ty = y + h + 4 end
    surface.SetDrawColor(15, 17, 20, 235)
    surface.DrawRect(tx - 4, ty - 2, tw + 8, th + 4)
    surface.SetTextColor(255, 255, 255, 255)
    surface.SetTextPos(tx, ty)
    surface.DrawText(info)
end

function LAYOUT.DebugTreeSize(snap, title)
    surface.SetFont("DermaDefault")
    local _, lineH = surface.GetTextSize("Ay")
    local width = title and surface.GetTextSize(title) or 0
    for i = 1, #snap do
        local s = snap[i]
        local tw = surface.GetTextSize(Label(s)) + s.depth * 12 + 70
        if tw > width then width = tw end
    end
    return width + 16, (#snap + (title and 1 or 0)) * lineH + 8, lineH
end

function LAYOUT.DrawDebugTree(snap, x, y, hovered, title)
    local width, height, lineH = LAYOUT.DebugTreeSize(snap, title)

    surface.SetDrawColor(15, 17, 20, 225)
    surface.DrawRect(x, y, width, height)

    local cy = y + 4
    if title then
        surface.SetTextColor(255, 255, 255, 255)
        surface.SetTextPos(x + 8, cy)
        surface.DrawText(title)
        cy = cy + lineH
    end
    for i = 1, #snap do
        local s = snap[i]
        if i == hovered then
            surface.SetDrawColor(255, 255, 255, 40)
            surface.DrawRect(x, cy, width, lineH)
        end
        local cr, cg, cb = DebugColor(s.depth)
        surface.SetDrawColor(cr, cg, cb, 255)
        surface.DrawRect(x + 8 + s.depth * 12, cy + floor(lineH / 2) - 2, 4, 4)
        local v = i == hovered and 255 or 200
        surface.SetTextColor(v, v, v, 255)
        surface.SetTextPos(x + 16 + s.depth * 12, cy)
        surface.DrawText(Label(s))
        local size = sformat("%gx%g", floor(s.w * 10 + 0.5) / 10, floor(s.h * 10 + 0.5) / 10)
        local sw = surface.GetTextSize(size)
        surface.SetTextColor(140, 140, 140, 255)
        surface.SetTextPos(x + width - 8 - sw, cy)
        surface.DrawText(size)
        cy = cy + lineH
    end
    return width, height
end
