local DS = rtxlib.ds

local Pool = {}
Pool.__index = Pool

function DS.Pool(create, reset)
    return setmetatable({ create = create, reset = reset, free = {}, n = 0 }, Pool)
end

function Pool:Get()
    local n = self.n
    if n == 0 then return self.create() end

    local obj = self.free[n]
    self.free[n] = nil
    self.n = n - 1
    return obj
end

function Pool:Put(obj)
    if self.reset then self.reset(obj) end
    local n = self.n + 1
    self.free[n] = obj
    self.n = n
end

function Pool:Count()
    return self.n
end

local Ring = {}
Ring.__index = Ring

function DS.Ring(capacity)
    return setmetatable({ items = {}, capacity = capacity, head = 1, n = 0 }, Ring)
end

function Ring:Push(value)
    local cap = self.capacity
    if self.n == cap then
        local dropped = self.items[self.head]
        self.items[self.head] = value
        self.head = self.head % cap + 1
        return dropped
    end

    self.items[(self.head + self.n - 1) % cap + 1] = value
    self.n = self.n + 1
end

function Ring:Pop()
    if self.n == 0 then return end

    local value = self.items[self.head]
    self.items[self.head] = nil
    self.head = self.head % self.capacity + 1
    self.n = self.n - 1
    return value
end

function Ring:Peek()
    if self.n == 0 then return end
    return self.items[self.head]
end

function Ring:At(i)
    if i < 1 or i > self.n then return end
    return self.items[(self.head + i - 2) % self.capacity + 1]
end

function Ring:Count()
    return self.n
end

function Ring:Clear()
    for k in pairs(self.items) do self.items[k] = nil end
    self.head, self.n = 1, 0
end

local Heap = {}
Heap.__index = Heap

local function DefaultLess(a, b)
    return a < b
end

function DS.Heap(less)
    return setmetatable({ items = {}, n = 0, less = less or DefaultLess }, Heap)
end

function Heap:Push(value)
    local items, less = self.items, self.less
    local i = self.n + 1
    self.n = i
    items[i] = value

    while i > 1 do
        local parent = math.floor(i / 2)
        if not less(items[i], items[parent]) then break end
        items[i], items[parent] = items[parent], items[i]
        i = parent
    end
end

function Heap:Pop()
    local n = self.n
    if n == 0 then return end

    local items, less = self.items, self.less
    local top = items[1]
    items[1] = items[n]
    items[n] = nil
    n = n - 1
    self.n = n

    local i = 1
    while true do
        local l, r = i * 2, i * 2 + 1
        local best = i
        if l <= n and less(items[l], items[best]) then best = l end
        if r <= n and less(items[r], items[best]) then best = r end
        if best == i then break end
        items[i], items[best] = items[best], items[i]
        i = best
    end

    return top
end

function Heap:Peek()
    return self.items[1]
end

function Heap:Count()
    return self.n
end

function Heap:Clear()
    for k in pairs(self.items) do self.items[k] = nil end
    self.n = 0
end

local LRU = {}
LRU.__index = LRU

function DS.LRU(capacity)
    local head, tail = {}, {}
    head.next, tail.prev = tail, head
    return setmetatable({ capacity = capacity, nodes = {}, n = 0, head = head, tail = tail, free = {}, freeN = 0 }, LRU)
end

local function Unlink(node)
    node.prev.next, node.next.prev = node.next, node.prev
end

local function PushFront(self, node)
    local first = self.head.next
    node.prev, node.next = self.head, first
    self.head.next, first.prev = node, node
end

function LRU:Get(key)
    local node = self.nodes[key]
    if not node then return end

    Unlink(node)
    PushFront(self, node)
    return node.value
end

function LRU:Set(key, value)
    local node = self.nodes[key]
    if node then
        node.value = value
        Unlink(node)
        PushFront(self, node)
        return
    end

    local evKey, evVal
    if self.n >= self.capacity then
        local last = self.tail.prev
        Unlink(last)
        evKey, evVal = last.key, last.value
        self.nodes[evKey] = nil
        node = last
        node.key, node.value = key, value
    else
        local fn = self.freeN
        if fn > 0 then
            node = self.free[fn]
            self.free[fn] = nil
            self.freeN = fn - 1
            node.key, node.value = key, value
        else
            node = { key = key, value = value }
        end
        self.n = self.n + 1
    end

    self.nodes[key] = node
    PushFront(self, node)
    return evKey, evVal
end

function LRU:Remove(key)
    local node = self.nodes[key]
    if not node then return end

    local val = node.value
    Unlink(node)
    self.nodes[key] = nil
    self.n = self.n - 1
    node.key, node.value, node.prev, node.next = nil, nil, nil, nil
    local fn = self.freeN + 1
    self.free[fn] = node
    self.freeN = fn
    return val
end

function LRU:Clear()
    local node = self.head.next
    local tail, free, fn = self.tail, self.free, self.freeN
    while node ~= tail do
        local nxt = node.next
        node.key, node.value, node.prev, node.next = nil, nil, nil, nil
        fn = fn + 1
        free[fn] = node
        node = nxt
    end
    self.freeN = fn
    self.head.next, tail.prev = tail, self.head
    for k in pairs(self.nodes) do self.nodes[k] = nil end
    self.n = 0
end

function LRU:Count()
    return self.n
end
