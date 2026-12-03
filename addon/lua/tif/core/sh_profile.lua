TIF.Profiler = TIF.Profiler or {}
local PR = TIF.Profiler

local SysTime, gcCount, running = SysTime, collectgarbage, coroutine.running

PR.ENTITY_CLASSES = { "tif_soldier", "tif_civilian", "tif_director", "tif_survival" }
PR.SKIP = { Profiler = true, Prof = true, Rig = true, Factions = true, BuiltinFactions = true, Soldiers = true, NPCs = true }

local session
local depth, childTime, childKb = 0, {}, {}

local function stat_of(name)
	local s = session.stats[name]
	if not s then
		s = { name = name, calls = 0, total = 0, self = 0, worst = 0, kb = 0, bytes = 0 }
		session.stats[name] = s
	end

	return s
end

local function finish(s, outer, t0, kb0, ...)
	local took = SysTime() - t0
	local kb = math.max(gcCount("count") - kb0, 0)
	local inner = outer + 1

	s.calls = s.calls + 1
	s.total = s.total + took
	s.self = s.self + math.max(took - childTime[inner], 0)
	s.kb = s.kb + math.max(kb - childKb[inner], 0)

	if took > s.worst then
		s.worst = took
	end

	depth = outer
	if outer > 0 then
		childTime[outer] = childTime[outer] + took
		childKb[outer] = childKb[outer] + kb
	end

	return ...
end

local function timed(name, fn)
	local s = stat_of(name)

	return function(...)
		if running() then return fn(...) end

		local outer = depth
		depth = outer + 1
		childTime[outer + 1], childKb[outer + 1] = 0, 0
		return finish(s, outer, SysTime(), gcCount("count"), fn(...))
	end
end

local function wrap_hooks(restore)
	for event, hooks in pairs(hook.GetTable()) do
		local ids = {}
		for id, fn in pairs(hooks) do
			if isfunction(fn) then
				ids[#ids + 1] = id
			end
		end

		for _, id in ipairs(ids) do
			local fn = hooks[id]
			local wrapped = timed("hook " .. event .. " / " .. tostring(id), fn)
			hook.Add(event, id, wrapped)
			restore[#restore + 1] = function()
				local now = hook.GetTable()[event]
				if now and now[id] == wrapped then
					hook.Add(event, id, fn)
				end
			end
		end
	end
end

local function wrap_table(tbl, prefix, restore, level, seen)
	if seen[tbl] then return end
	seen[tbl] = true

	local keys = {}
	for k in pairs(tbl) do
		if isstring(k) and not PR.SKIP[k] then
			keys[#keys + 1] = k
		end
	end

	for _, k in ipairs(keys) do
		local v = rawget(tbl, k)
		if isfunction(v) then
			tbl[k] = timed(prefix .. k, v)
			restore[#restore + 1] = function() tbl[k] = v end
		elseif istable(v) and level < 2 and getmetatable(v) == nil and table.Count(v) <= 96 then
			wrap_table(v, prefix .. k .. ".", restore, level + 1, seen)
		end
	end
end

local function wrap_entities(restore)
	for _, class in ipairs(PR.ENTITY_CLASSES) do
		local stored = scripted_ents.GetStored(class)
		local t = stored and stored.t
		if t then
			for k, fn in pairs(t) do
				if isstring(k) and isfunction(fn) then
					t[k] = timed(class .. ":" .. k, fn)
					restore[#restore + 1] = function() t[k] = fn end
				end
			end
		end
	end
end

local function wrap_net(restore)
	for msg, fn in pairs(net.Receivers) do
		local name = "net " .. msg
		net.Receivers[msg] = function(len, sender)
			local s = stat_of(name)
			s.bytes = s.bytes + math.ceil(len / 8)
			local t0 = SysTime()
			fn(len, sender)
			local took = SysTime() - t0
			s.calls, s.total, s.self = s.calls + 1, s.total + took, s.self + took

			if took > s.worst then
				s.worst = took
			end
		end

		restore[#restore + 1] = function() net.Receivers[msg] = fn end
	end
end

local function soldier_count()
	local n = 0
	for _, s in ipairs(TIF.Soldiers or {}) do
		if IsValid(s) then
			n = n + 1
		end
	end

	if CLIENT then
		n = #ents.FindByClass("tif_soldier")
	end

	return n
end

local function frame_summary(frames)
	local sum, worst, slow = 0, 0, 0
	for _, ft in ipairs(frames) do
		sum = sum + ft
		worst = math.max(worst, ft)
	end

	local avg = sum / #frames
	for _, ft in ipairs(frames) do
		if ft > avg * 2 then
			slow = slow + 1
		end
	end

	return string.format("frames: %d, average %.2f ms (%.0f fps), worst %.2f ms, %d over twice the average", #frames, avg * 1000, 1 / avg, worst * 1000, slow)
end

local function report(realm, duration, stats, frames, soldiers)
	local list = {}
	for _, s in pairs(stats) do
		if s.calls > 0 then
			list[#list + 1] = s
		end
	end

	local out = {}
	local function line(fmt, ...)
		out[#out + 1] = string.format(fmt, ...)
	end

	line("[TIF] %s profile, %d s, %d soldiers, TIF %s, map %s", realm, duration, soldiers, tostring(TIF.Version), game.GetMap())

	if #frames > 0 then
		line("%s", frame_summary(frames))
	end

	local totalSelf = 0
	for _, s in ipairs(list) do
		if string.find(s.name, "tif", 1, true) or string.find(s.name, "TIF", 1, true) then
			totalSelf = totalSelf + s.self
		end
	end

	line("TIF self time: %.2f ms per second%s", totalSelf * 1000 / duration,
		soldiers > 0 and string.format(", %.3f ms per soldier per second", totalSelf * 1000 / duration / soldiers) or "")

	local perFrame = #frames > 0 and #frames or nil
	local function section(title, key, limit)
		table.sort(list, function(a, b) return a[key] > b[key] end)
		line("")
		line(title)
		line("  %8s %9s %9s %9s %9s %9s %8s  %s", "calls", "self ms", "total ms", "worst ms", perFrame and "self/frm" or "us/call", "self KB", "bytes", "name")

		for i = 1, math.min(#list, limit) do
			local s = list[i]
			local rate = perFrame and s.self * 1000 / perFrame or s.self * 1e6 / s.calls
			line("  %8d %9.2f %9.2f %9.3f %9.4f %9.1f %8s  %s", s.calls, s.self * 1000, s.total * 1000, s.worst * 1000, rate, s.kb,
				s.bytes > 0 and s.bytes or "", s.name)
		end
	end

	section("by self time:", "self", 50)
	section("by total time (includes nested calls):", "total", 25)
	section("by allocation:", "kb", 20)
	section("by worst single call:", "worst", 15)

	local scopes = TIF.Prof and TIF.Prof.Last
	if scopes and next(scopes.times or {}) then
		line("")
		line("built-in scopes (last second):")
		for name, t in SortedPairsByMemberValue(scopes.times, "ms", true) do
			line("  %-24s %8.2f ms/s  %8.1f calls/s  worst %.2f ms", name, t.ms, t.calls, t.max)
		end

		for name, v in SortedPairsByValue(scopes.counts or {}, true) do
			line("  %-24s %10.1f /s", name, v)
		end
	end

	local text = table.concat(out, "\n")
	print(text)

	file.CreateDir("tif")
	local path = "tif/profile_" .. realm .. ".txt"
	file.Write(path, text .. "\n")
	print("[TIF] profile written to data/" .. path)
end

function PR.Run(duration, realm)
	if session then
		print("[TIF] a profile is already running")
		return
	end

	session = { stats = {} }
	depth = 0
	local restore, frames = {}, {}

	wrap_hooks(restore)
	wrap_entities(restore)
	wrap_table(TIF, "TIF.", restore, 1, {})
	wrap_net(restore)

	if CLIENT then
		hook.Add("Think", "tif_profile_frames", function() frames[#frames + 1] = RealFrameTime() end)
		restore[#restore + 1] = function() hook.Remove("Think", "tif_profile_frames") end
	end

	local soldiers = soldier_count()
	print(string.format("[TIF] profiling the %s for %d seconds...", realm, duration))

	timer.Simple(duration, function()
		for i = #restore, 1, -1 do
			restore[i]()
		end

		local stats = session.stats
		session = nil
		depth = 0
		report(realm, duration, stats, frames, math.max(soldiers, soldier_count()))
	end)
end

function PR.Running()
	return session ~= nil
end

local function seconds(args)
	return math.Clamp(tonumber(args[1]) or 10, 1, 60)
end

if CLIENT then
	concommand.Add("tif_profile", function(_, _, args)
		local n = seconds(args)
		PR.Run(n, "client")
		RunConsoleCommand("tif_profile_sv", tostring(n))
	end, nil, "Profile TIF (hooks, TIF functions, soldier entities, net) on client and server; reports go to data/tif/profile_*.txt")

	local cvHud = CreateClientConVar("tif_prof_hud", "0", false, false, "Live overlay of TIF's client timing scopes")

	hook.Add("HUDPaint", "tif_prof_hud", function()
		if cvHud:GetBool() and rtxlib and rtxlib.bench then
			rtxlib.bench.Draw(ScrW() - 372, 120, 360)
		end
	end)
else
	concommand.Add("tif_profile_sv", function(ply, _, args)
		if IsValid(ply) and not (game.SinglePlayer() or ply:IsListenServerHost() or ply:IsSuperAdmin()) then return end

		PR.Run(seconds(args), "server")
	end, nil, "Profile TIF on the server; report goes to data/tif/profile_server.txt")
end
