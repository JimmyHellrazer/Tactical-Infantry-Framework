local SIGNAL = rtxlib.signal

local Connection = {}
Connection.__index = Connection

function Connection:Disconnect()
    if not self.Connected then return end
    self.Connected = false

    local signal = self.signal
    if self.prev then self.prev.next = self.next else signal.head = self.next end
    if self.next then self.next.prev = self.prev else signal.tail = self.prev end
    self.signal, self.fn, self.prev, self.next = nil, nil, nil, nil
end

local Signal = {}
Signal.__index = Signal

function SIGNAL.New()
    return setmetatable({}, Signal)
end

function SIGNAL.Is(value)
    return getmetatable(value) == Signal
end

local function AddConn(self, fn, once)
    local conn = setmetatable({ Connected = true, signal = self, fn = fn, prev = self.tail, once = once }, Connection)
    if self.tail then self.tail.next = conn else self.head = conn end
    self.tail = conn
    return conn
end

function Signal:Connect(fn)
    return AddConn(self, fn, false)
end

function Signal:Once(fn)
    return AddConn(self, fn, true)
end

local function Report(err)
    ErrorNoHaltWithStack(err)
end

function Signal:Fire(...)
    local conn, last = self.head, self.tail
    while conn do
        local nextConn = conn.next
        if conn.Connected then
            local fn = conn.fn
            if conn.once then conn:Disconnect() end
            xpcall(fn, Report, ...)
        end
        if conn == last then break end
        conn = nextConn
    end
end

function Signal:FireFast(...)
    local conn, last = self.head, self.tail
    while conn do
        local nextConn = conn.next
        if conn.Connected then
            local fn = conn.fn
            if conn.once then conn:Disconnect() end
            fn(...)
        end
        if conn == last then break end
        conn = nextConn
    end
end

function Signal:Wait()
    local co = coroutine.running()
    if not co then error("rtxlib.signal: Wait must be called inside a coroutine", 2) end

    self:Once(function(...) coroutine.resume(co, ...) end)
    return coroutine.yield()
end

function Signal:DisconnectAll()
    local conn = self.head
    while conn do
        local nextConn = conn.next
        conn.Connected = false
        conn.signal, conn.fn, conn.prev, conn.next = nil, nil, nil, nil
        conn = nextConn
    end
    self.head, self.tail = nil, nil
end

Signal.Destroy = Signal.DisconnectAll
