--!nocheck
-- Slap Dome (volleyball) hub · BrN Hub (Rayfield UI) + Drawing overlay
-- Plays through the game's own client modules (BallView, Controls, Aim, BallSim). No remotes are spammed,
-- nothing is sent anywhere, and no files are written when ConfigurationSaving is disabled.
-- Hotkeys: F1 auto-move · F2 auto-hit · F3 smart shots · F4 info panel · F5 auto-serve · F6 wander
--          F7 auto-dive · F8 cycle role · F9 read their attack · RightShift = menu

if not (getgenv and Drawing and Drawing.new and loadstring and game.HttpGet) then
	warn("[BrN Hub] your executor is missing getgenv / Drawing / loadstring / HttpGet, so this hub can't run")
	return
end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local Client = LP.PlayerScripts:WaitForChild("Client", 15)
if not (Client and Client:FindFirstChild("BallView") and Client:FindFirstChild("Controls")) then
	warn("[BrN Hub] not in a match server yet: run it again once you're on the court")
	return
end

local BV = require(Client.BallView)
local BallSim = require(RS.Shared.BallSim)
local Aim = require(RS.Shared.Aim)
local CT = require(Client.Controls)
local CC = require(Client.CameraCtl)
local Net = require(RS.Shared.Net)
local Config = require(RS.Shared.Config)
local MS = RS:WaitForChild("MatchState")
local Remotes = RS:WaitForChild("Remotes")

local genv = getgenv()
-- running the script again shuts the older copy down first
local _cleanups, _alive = {}, true
local function onCleanup(f) table.insert(_cleanups, f) end
local function shutdown()
	if not _alive then return end
	_alive = false
	for i = #_cleanups, 1, -1 do pcall(_cleanups[i]) end
end
if genv.__sd_kill then pcall(genv.__sd_kill) end
genv.__sd_kill = shutdown
local function connect(sig, f) local c = sig:Connect(f) onCleanup(function() c:Disconnect() end) return c end
local function override(t, k, v)
	local old = t[k]
	t[k] = v
	onCleanup(function() if t[k] == v then t[k] = old end end)
end
genv.__sd_cfg = genv.__sd_cfg or {}
local CFG = genv.__sd_cfg
local DEFAULTS = {
	role = "All-rounder",
	autoMove = false, autoSlap = false, autoDive = true, combos = true, smartShots = true,
	letOutsGo = true, readDefense = true, doubleJump = true, selfSet = true, adaptive = true, shareTeammate = true,
	autoServe = false, serveDelay = 1.2, serveArcs = true,
	wander = false, wanderRange = 6, wanderSpeed = 0.45,
	powerUps = true, antiAfk = true, afkPulse = true,
	landing = true, path = true, info = true, shotPreview = true,
}
for k, v in pairs(DEFAULTS) do if CFG[k] == nil then CFG[k] = v end end

local function extractOption(v, fallback)
	if type(v) == "table" then
		return v[1] or fallback
	end
	return v or fallback
end

-- roles ("picking"): how the hub plays
local ROLES = {
	["All-rounder"] = { depth = 0.45, spike = true, setFirst = true, jumpZone = true, diveMargin = 0.12, powers = { -1, 0, 1 }, margin = 2 },
	["Defender"] = { depth = 0.65, spike = false, setFirst = true, jumpZone = false, diveMargin = 0.2, powers = { -1, 0 }, margin = 3.5 },
	["Attacker"] = { depth = 0.25, spike = true, setFirst = false, jumpZone = true, diveMargin = 0.05, powers = { 0, 1 }, margin = 1.5, aggressive = true },
	["Blocker"] = { depth = 0.08, spike = true, setFirst = false, jumpZone = true, diveMargin = 0.05, powers = { 0, 1 }, margin = 1.5, aggressive = true, block = true },
}
local function role() return ROLES[CFG.role] or ROLES["All-rounder"] end

local P = Config.Player
local WALK = P.WalkSpeed
local FLOOR = Config.Court.FloorY
local NET_TOP = BallSim.NetTopY
local HALF_L, HALF_W = Config.Court.HalfLength, Config.Court.HalfWidth
local ROOT_Y = FLOOR + P.RootHeight
local JUMP_V, GRAV = P.JumpVelocity, P.Gravity
local JUMP_APEX = JUMP_V ^ 2 / (2 * GRAV)
local T_APEX = JUMP_V / GRAV
local DJ_V = JUMP_V * (P.DoubleJumpMultiplier or 1)
local DJ_APEX = JUMP_APEX + DJ_V ^ 2 / (2 * GRAV)
local function riseTime(rise, allowDJ)
	if rise <= JUMP_APEX - 0.3 then
		return (JUMP_V - math.sqrt(math.max(JUMP_V ^ 2 - 2 * GRAV * rise, 0))) / GRAV, false
	end
	if allowDJ and rise <= DJ_APEX - 0.4 then
		local r2 = rise - JUMP_APEX
		return T_APEX + (DJ_V - math.sqrt(math.max(DJ_V ^ 2 - 2 * GRAV * r2, 0))) / GRAV, true
	end
	return nil
end

local function char() return CT.character() or LP.Character end
local function root() local c = char() return c and c:FindFirstChild("HumanoidRootPart") end
local function myTeam() local c = char() return c and c:GetAttribute("Team") end
local function sideOf(team) local t = team and Config.Teams[team] return t and t.Side or -1 end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function otherTeam(t) return t == "Home" and "Away" or "Home" end
local function inCourt(p, side, margin)
	return math.sign(p.X) == side and math.abs(p.X) <= HALF_L - margin and math.abs(p.X) >= 1 and math.abs(p.Z) <= HALF_W - margin
end
local function people(team)
	local out = {}
	for _, b in ipairs(workspace.Bots:GetChildren()) do
		if not team or b:GetAttribute("Team") == team then
			local ok, p = pcall(function() return b:GetPivot().Position end)
			if ok then out[#out + 1] = { model = b, name = b.Name, pos = p } end
		end
	end
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= LP and pl.Character and (not team or pl.Character:GetAttribute("Team") == team) then
			local r = pl.Character:FindFirstChild("HumanoidRootPart")
			if r then out[#out + 1] = { model = pl.Character, name = pl.Name, pos = r.Position } end
		end
	end
	return out
end
local function mate(team) for _, m in ipairs(people(team)) do if m.model ~= char() then return m end end end
local function teamOfName(name)
	if not name then return nil end
	if name == LP.Name then return myTeam() end
	local b = workspace.Bots:FindFirstChild(name)
	if b then return b:GetAttribute("Team") end
	local pl = Players:FindFirstChild(name)
	return pl and pl.Character and pl.Character:GetAttribute("Team")
end

------------------------------------------------------------------ adaptive layer: learns during the match (in memory, resets when you rejoin)
local learn = genv.__sd_learn
if not learn then
	learn = { arms = {}, win = 0.18, zones = {}, foeAir = 0, foeHits = 0 }
	genv.__sd_learn = learn
end
local function saveLearn() end
local function armKey(airborne, power, land)
	local d = math.abs(land.X)
	local depth = d < HALF_L * 0.35 and "short" or d < HALF_L * 0.7 and "mid" or "deep"
	local lane = math.abs(land.Z) < HALF_W * 0.35 and "middle" or "line"
	return (airborne and "spike" or "slap") .. ":" .. tostring(power) .. ":" .. depth .. ":" .. lane
end
local function armBonus(key)
	if not CFG.adaptive then return 0 end
	local a = learn.arms[key]
	if not a then return 0 end
	local rate = (a.k + 1) / (a.n + 2)
	local err = (a.e or 0) / (a.n + 2)
	return (rate - 0.35) * 8 - err * 10
end
local function zoneOf(p, side)
	local d = math.abs(p.X) / HALF_L
	local zi = d < 0.34 and 1 or d < 0.67 and 2 or 3
	local zz = p.Z * side < -HALF_W / 3 and 1 or p.Z * side > HALF_W / 3 and 3 or 2
	return zi * 10 + zz
end
local function zoneWeight(p, side)
	if not CFG.adaptive then return 1 end
	local total = 0
	for _, c in pairs(learn.zones) do total += c end
	if total < 4 then return 1 end
	return (1 + (learn.zones[zoneOf(p, side)] or 0)) / (1 + total / 9)
end
local pendingHit, pendingShot

------------------------------------------------------------------ drawing
local all, pools = {}, {}
local function get(kind)
	local p = pools[kind]
	if not p then p = { list = {}, used = 0 } pools[kind] = p end
	p.used += 1
	local d = p.list[p.used]
	if not d then
		d = Drawing.new(kind)
		if kind == "Text" then d.Outline = true d.Font = 2 d.Center = true end
		p.list[p.used] = d
		all[#all + 1] = d
	end
	d.Visible = true
	d.Transparency = 1
	return d
end
onCleanup(function() for _, d in ipairs(all) do pcall(d.Remove, d) end end)
local function proj(p)
	local v, on = workspace.CurrentCamera:WorldToViewportPoint(p)
	return Vector2.new(v.X, v.Y), on and v.Z > 0
end
local function text(s, pos, col, size, center)
	local t = get("Text")
	t.Text, t.Position, t.Color, t.Size = s, pos, col, size or 15
	t.Center = center ~= false
	return t
end
local function ring(center, radius, col, segs)
	segs = segs or 20
	local prev
	for i = 0, segs do
		local a = i / segs * math.pi * 2
		local p, on = proj(center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius))
		if prev and on and prev.on then
			local l = get("Line")
			l.From, l.To, l.Color, l.Thickness = prev.p, p, col, 2
		end
		prev = { p = p, on = on }
	end
end

------------------------------------------------------------------ inputs we drive: aim (CameraCtl.aimDir) and power/move (touch-move vector)
local aimOverride, aimUntil = nil, 0
local origAimDir = CC.aimDir
override(CC, "aimDir", function(...)
	if aimOverride and os.clock() < aimUntil then return aimOverride end
	return origAimDir(...)
end)

local moveVec = Vector2.zero
local powerHold, powerUntil = 0, 0
local status = "idle"
local lastAction = os.clock()
local function userMoving()
	for _, k in ipairs({ Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right }) do
		if UIS:IsKeyDown(k) then return true end
	end
	return false
end
local function camBasis()
	local fwd = flat(workspace.CurrentCamera.CFrame.LookVector)
	if fwd.Magnitude < 1e-3 then fwd = Vector3.new(0, 0, -1) end
	fwd = fwd.Unit
	return fwd, Vector3.new(-fwd.Z, 0, fwd.X)
end
local function setMoveWorld(dir, speed)
	if not dir or dir.Magnitude < 1e-3 or not speed or speed <= 0 then moveVec = Vector2.zero return end
	local fwd, right = camBasis()
	local u = flat(dir).Unit
	moveVec = Vector2.new(u:Dot(right), u:Dot(fwd)) * speed
	lastAction = os.clock()
end
local function flushInput()
	local v = moveVec
	if os.clock() < powerUntil then v = Vector2.new(0, powerHold) end
	pcall(CT.setTouchMove, v)
end
onCleanup(function() pcall(CT.setTouchMove, Vector2.zero) end)
local function moveToward(target, speed, stopAt)
	local r = root()
	if not r then return false end
	local d = flat(target - r.Position)
	if d.Magnitude < stopAt then setMoveWorld(nil) return true end
	setMoveWorld(d, speed or math.clamp(d.Magnitude / 3, 0.35, 1))
	return false
end

------------------------------------------------------------------ ball state
local function prediction()
	local ok, p = pcall(BV.prediction)
	if ok and type(p) == "table" and p.landPos then return p end
	return nil
end
local touches = { seq = -1, team = nil, count = 0, lastName = nil }
local function trackTouches()
	local ok, seq = pcall(BV.seq)
	if not ok or seq == touches.seq then return end
	touches.seq = seq
	local okL, by = pcall(BV.lastBy)
	local name = okL and (typeof(by) == "Instance" and by.Name or by) or nil
	local t = teamOfName(name)
	if t and t == touches.team then touches.count += 1 else touches.team, touches.count = t, 1 end
	touches.lastName = name
	touches.changed = true
end

------------------------------------------------------------------ shot planner: exact outcome of every aim/power with the game's own physics
local shotPreview
local function landingOf(pos, vel)
	local ok, pr = pcall(function() return BallSim.predict(BallSim.start(pos, vel, 0), 4, 3) end)
	if ok and pr and pr.landPos then return pr.landPos, pr.landTime end
end
local function planShot(contact, airborne, kind, fromPos)
	local team = myTeam()
	if not team then return nil end
	local side, opp = sideOf(team), sideOf(otherTeam(team))
	local foes = people(otherTeam(team))
	local R = role()
	local c = char()
	local powered = c and c:GetAttribute("Powered") == true
	local best
	for deg = -60, 60, 5 do
		local a = math.rad(deg)
		local dir = Vector3.new(opp * math.cos(a), 0, math.sin(a))
		if fromPos then
			local okR, inR = pcall(Aim.inReach, "slap", fromPos, dir, contact, 0.6)
			if okR and inR == false then continue end
		end
		for _, pw in ipairs(R.powers) do
			local ok, v = pcall(Aim.velocity, kind or "slap", contact, dir, { side = side, power = pw, airborne = airborne, soft = false, powered = powered, boost = 1 })
			if ok and typeof(v) == "Vector3" then
				local clears = true
				pcall(function() clears = Aim.clearsNet(contact, v, side) end)
				if clears then
					local land, flight = landingOf(contact, v)
					if land and flight and inCourt(land, opp, R.margin) then
						local open = math.huge
						for _, f in ipairs(foes) do
							local cover = WALK * math.max(flight - 0.25, 0) + 4
							open = math.min(open, (flat(f.pos) - flat(land)).Magnitude - cover)
						end
						if #foes == 0 then open = 10 end
						local score = open - flight * 2 + (v.Y < 0 and 3 or 0) + armBonus(armKey(airborne, pw, land))
						if not best or score > best.score then best = { score = score, dir = dir.Unit, power = pw, land = land, flight = flight } end
					end
				end
			end
		end
	end
	return best
end

------------------------------------------------------------------ who takes the ball, where to meet it
local function ballIsOut(pred)
	return math.abs(pred.landPos.X) > HALF_L + (Config.Court.TableOverhangX or 0) + 0.8 or math.abs(pred.landPos.Z) > HALF_W + (Config.Court.TableOverhangZ or 0) + 0.8
end
local function shouldTake(pred, team)
	if not pred or not team then return false end
	if math.sign(pred.landPos.X) ~= sideOf(team) and not (touches.team == team and touches.count < 3) then return false end
	if CFG.letOutsGo and ballIsOut(pred) and touches.team ~= team then return false, "out" end
	local r = root()
	if not r then return false end
	if not CFG.shareTeammate then return true end
	local mine = (flat(pred.landPos) - flat(r.Position)).Magnitude
	local m = mate(team)
	if m then
		local theirs = (flat(pred.landPos) - flat(m.pos)).Magnitude
		local left = pred.landTime - Net.now()
		if theirs + 5 < mine and theirs / WALK < left - 0.2 then return false end
	end
	return true
end

local function groundIntercept(pred, team)
	local r = root()
	if not r then return nil end
	local now, side = Net.now(), sideOf(team)
	for _, s in ipairs(pred.samples or {}) do
		local dt = s.t - now
		local h = s.p.Y - ROOT_Y
		if dt > 0.05 and math.sign(s.p.X) == side and h <= 5 and h >= -2.5 then
			local need = math.max(0, flat(s.p - r.Position).Magnitude - 2.3)
			if need / WALK + 0.06 <= dt then return { s = s, dt = dt } end
		end
	end
	return nil
end

local stats = genv.__sd_stats or {}
genv.__sd_stats = stats
local function spikeIntercept(pred, team)
	local r = root()
	if not r then return nil end
	local now, side = Net.now(), sideOf(team)
	local best
	for _, s in ipairs(pred.samples or {}) do
		local dt = s.t - now
		if dt > 0.3 and dt < 2.2 and s.p.X * side > 0.5 and math.abs(s.p.X) < 23 and s.p.Y >= NET_TOP + 1 then
			local rise = s.p.Y - 2.0 - ROOT_Y
			local tUp, dj
			if rise > 0.5 then tUp, dj = riseTime(rise, CFG.doubleJump) end
			if tUp then
				local need = math.max(0, flat(s.p - r.Position).Magnitude - 1.5)
				if need / WALK + 0.05 <= dt - tUp then
					local steep = 0
					local okV, sv = pcall(Aim.velocity, "slap", s.p, Vector3.new(-side, 0, 0), { side = side, power = 1, airborne = true, boost = 1 })
					if okV and typeof(sv) == "Vector3" and sv.Y < -8 then steep = 3 end
					local score = steep + (s.v.Y < 0 and 2 or 0) + rise * 0.5 - (role().aggressive and dt * 2 or math.abs(dt - 0.8) * 0.5)
					if not best or score > best.score then best = { s = s, dt = dt, tUp = tUp, dj = dj, score = score } end
				end
			end
		end
	end
	return best
end

------------------------------------------------------------------ actions
local READ_REACT = 0.25
local function shotThreats(contact, air, side)
	local list = {}
	for deg = -54, 54, 18 do
		local a = math.rad(deg)
		local dir = Vector3.new(side * math.cos(a), 0, math.sin(a))
		for _, pw in ipairs({ -1, 0, 1 }) do
			local ok, v = pcall(Aim.velocity, "slap", contact, dir, { side = -side, power = pw, airborne = air, boost = 1 })
			if ok and typeof(v) == "Vector3" then
				local ok2, pr = pcall(function() return BallSim.predict(BallSim.start(contact, v, 0), 4, 3) end)
				if ok2 and pr and pr.landPos and pr.samples and inCourt(pr.landPos, side, 0) then list[#list + 1] = pr end
			end
		end
	end
	return list
end
local function coversShot(pos, pr, react, side)
	local smp = pr.samples
	for i = 1, #smp, 2 do
		local s = smp[i]
		local h = s.p.Y - ROOT_Y
		if s.p.X * side > 0 and h <= 5 and h >= -2.5 then
			if math.max(0, flat(s.p - pos).Magnitude - 2.3) / WALK + react <= s.t then return 1 end
		end
	end
	local d = flat(pr.landPos - pos).Magnitude
	if d < P.DiveAssistRange and d / P.GroundDiveSpeed + react + 0.12 <= pr.landTime then return 0.6 end
	return 0
end
local function foeContact(pred, team)
	local side = sideOf(team)
	local foes = people(otherTeam(team))
	if #foes == 0 or not pred.samples then return nil end
	local now = Net.now()
	local air, ground
	for _, s in ipairs(pred.samples) do
		local dt = s.t - now
		if dt > 0.05 and s.p.X * side < -0.5 then
			for _, f in ipairs(foes) do
				local need = math.max(0, flat(s.p - f.pos).Magnitude - 2.3) / WALK
				if need <= dt then
					local rise = s.p.Y - 2 - ROOT_Y
					if not air and s.p.Y >= NET_TOP + 2 and math.abs(s.p.X) < 20 and rise <= JUMP_APEX and need <= dt - 0.2 then air = { p = s.p, dt = dt } end
					local h = s.p.Y - ROOT_Y
					if not ground and h <= 5 and h >= -2.5 then ground = { p = s.p, dt = dt } end
				end
			end
		end
		if air and ground then break end
	end
	return air, ground
end
local function bestCover(sets, matePos, cur, side, keep)
	local mateHas = {}
	local total = 0
	for _, set in ipairs(sets) do
		for _, pr in ipairs(set.list) do
			pr.zw = pr.zw or zoneWeight(pr.landPos, side)
			total += set.w * pr.zw
			mateHas[pr] = matePos and coversShot(matePos, pr, READ_REACT, side) or 0
		end
	end
	if total == 0 then return nil end
	local function eval(pos)
		local travel = flat(pos - cur).Magnitude / WALK
		local score = 0
		for _, set in ipairs(sets) do
			local late = math.max(0, travel - set.lead)
			for _, pr in ipairs(set.list) do
				local c = coversShot(pos, pr, READ_REACT + late, side)
				score += math.max(c, mateHas[pr]) * set.w * pr.zw
			end
		end
		return score / total, travel
	end
	local best
	for x = 5, HALF_L - 3, 3 do
		for z = -HALF_W + 3, HALF_W - 3, 3 do
			local pos = Vector3.new(side * x, FLOOR, z)
			local cov, travel = eval(pos)
			local sc = cov - travel * 0.01
			if not best or sc > best.sc then best = { sc = sc, pos = pos, cov = cov } end
		end
	end
	if keep then
		local cov, travel = eval(keep)
		if cov - travel * 0.01 >= best.sc - 0.03 then return keep, cov end
	end
	return best.pos, best.cov
end
local readCache = { at = 0 }
local function readSpot(pred, team)
	if os.clock() - readCache.at < 0.25 then
		if readCache.spot then return readCache.spot, readCache.cov, readCache.kind end
		return nil
	end
	readCache.at = os.clock()
	local r = root()
	if not r then return nil end
	local side = sideOf(team)
	local air, ground = foeContact(pred, team)
	local sets = {}
	local wAir, wGround = 2, 1
	if CFG.adaptive and learn.foeHits >= 4 then
		local rate = (learn.foeAir + 1) / (learn.foeHits + 2)
		wAir, wGround = 3 * rate, 3 * (1 - rate)
	end
	if air then sets[#sets + 1] = { list = shotThreats(air.p, true, side), w = wAir, lead = air.dt } end
	if ground then sets[#sets + 1] = { list = shotThreats(ground.p, false, side), w = wGround, lead = ground.dt } end
	if #sets == 0 then readCache.spot = nil return nil end
	local m = mate(team)
	local spot, cov = bestCover(sets, m and m.pos, r.Position, side, readCache.spot)
	readCache.spot, readCache.cov, readCache.kind = spot, cov, air and "spike" or "slap"
	stats.reads = (stats.reads or 0) + 1
	return spot, cov, readCache.kind
end

local lastSlap, lastJump, lastDive, lastSet = 0, 0, 0, 0
local function doHit(kind, contact, airborne, fromPos)
	local plan = (CFG.smartShots and kind == "slap") and planShot(contact, airborne, "slap", fromPos) or nil
	if plan then
		aimOverride, aimUntil = plan.dir, os.clock() + 0.7
		powerHold, powerUntil = plan.power, os.clock() + 0.7
		shotPreview = plan.land
		pendingHit = armKey(airborne, plan.power, plan.land)
	else
		pendingHit = nil
	end
	if kind == "set" then pcall(CT.slapBack) lastSet = os.clock() else pcall(CT.slapForward) end
	lastSlap = os.clock()
	lastAction = os.clock()
	return plan
end

local function tryDive(pred, team)
	if not CFG.autoDive or os.clock() - lastDive < P.DiveCooldown + 0.1 then return false end
	if ballIsOut(pred) then return false end
	local r = root()
	if not r then return false end
	local lp = pred.landPos
	if not inCourt(lp, sideOf(team), 1) then return false end
	local left = pred.landTime - Net.now()
	local d = flat(lp - r.Position)
	local runT = math.max(0, d.Magnitude - 2.3) / WALK
	if runT > left - role().diveMargin and d.Magnitude > 4 and d.Magnitude < P.DiveAssistRange - 2 and left < 0.5 and left > 0.1 then
		local stop = r.Position + d.Unit * math.min(d.Magnitude + 4, 16)
		if math.abs(stop.X) > HALF_L + 1 or math.abs(stop.Z) > HALF_W + 1 then return false end
		setMoveWorld(d, 1)
		flushInput()
		lastDive = os.clock()
		pcall(CT.dive)
		stats.dives = (stats.dives or 0) + 1
		status = string.format("diving (%.1f studs, %.2fs left)", d.Magnitude, left)
		return true
	end
	return false
end

------------------------------------------------------------------ serving
local function serveLanding(pos, dir, side)
	local ok, v, a2, _, a4 = pcall(CT.serveVelocity, pos, dir, side)
	if not ok or typeof(v) ~= "Vector3" then return nil end
	local ok2, pr = pcall(function() return BallSim.predict(BallSim.start(pos, v, 0, a2, a4), 4, 3) end)
	if ok2 and pr then return pr.landPos, pr.landTime end
end
local function planServe()
	local c, team = char(), myTeam()
	if not (c and team) then return nil end
	local pos = BV.hoverPosFor(c)
	if not pos then return nil end
	local side, opp = sideOf(team), sideOf(otherTeam(team))
	local foes = people(otherTeam(team))
	local original = CT.serveArc
	local arcs = CFG.serveArcs and { 0, 1, 2 } or { CT.serveArc }
	local best
	for _, arc in ipairs(arcs) do
		CT.serveArc = arc
		for deg = -40, 40, 3 do
			local a = math.rad(deg)
			local dir = Vector3.new(opp * math.cos(a), 0, math.sin(a)).Unit
			local land, flight = serveLanding(pos, dir, side)
			if land and inCourt(land, opp, 3) then
				local open = 20
				for _, f in ipairs(foes) do open = math.min(open, (flat(f.pos) - flat(land)).Magnitude - WALK * math.max((flight or 1) - 0.3, 0)) end
				local score = open - (flight or 1) + math.random()
				if not best or score > best.score then best = { score = score, dir = dir, arc = arc, land = land } end
			end
		end
	end
	CT.serveArc = original
	return best
end
local serveState = { at = nil, done = false }
local function handleServe()
	local serving = false
	pcall(function() serving = CT.isServing() end)
	if not serving then serveState.at = nil serveState.done = false return false end
	if not CFG.autoServe then status = "your serve" return true end
	if not serveState.at then serveState.at = os.clock() + CFG.serveDelay + math.random() * 0.6 end
	if serveState.done then return true end
	if os.clock() < serveState.at then status = string.format("serving in %.1fs", serveState.at - os.clock()) return true end
	serveState.done = true
	local plan = planServe()
	if plan then
		if plan.arc ~= CT.serveArc then
			CT.serveArc = plan.arc
			pcall(function() Remotes.Act:FireServer("arc", plan.arc) end)
		end
		aimOverride, aimUntil = plan.dir, os.clock() + 0.6
		shotPreview = plan.land
	end
	task.delay(plan and 0.15 or 0, function() pcall(CT.slapForward) end)
	lastAction = os.clock()
	status = plan and string.format("served (arc %d) into the open", plan.arc) or "served (default aim)"
	return true
end

------------------------------------------------------------------ power-ups, wandering, anti-AFK
local function nearestPowerUp(team)
	local r = root()
	if not r then return nil end
	local side = sideOf(team)
	local best, bestD
	for _, p in ipairs(CS:GetTagged("PowerUp")) do
		if p:IsA("BasePart") and p.Parent and math.sign(p.Position.X) == side and math.abs(p.Position.X) > 1.5 then
			local d = flat(p.Position - r.Position).Magnitude
			if not bestD or d < bestD then best, bestD = p, d end
		end
	end
	return best, bestD
end
local wanderOffset, wanderNext = Vector3.zero, 0
local function homeSpot(team, withWander)
	local side = sideOf(team)
	local m = mate(team)
	local z = 0
	if m then z = m.pos.Z > 0 and -HALF_W * 0.4 or HALF_W * 0.4 end
	local off = Vector3.zero
	if withWander then
		if os.clock() > wanderNext then
			wanderNext = os.clock() + 1.5 + math.random() * 2.5
			local a = math.random() * math.pi * 2
			local rr = math.random() * CFG.wanderRange
			wanderOffset = Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
		end
		off = wanderOffset
	end
	return Vector3.new(side * HALF_L * role().depth, FLOOR, z) + off
end
local origAfk = Config.Afk.After
onCleanup(function() Config.Afk.After = origAfk end)
local nextPulse, pulseUntil, lastBack = os.clock() + 2, 0, 0
local function afkTick(idle)
	Config.Afk.After = CFG.antiAfk and math.huge or origAfk
	if not CFG.antiAfk then return end
	if LP:GetAttribute("Afk") ~= nil and os.clock() - lastBack > 3 then
		lastBack = os.clock()
		pcall(function() Remotes.Lobby:FireServer("back") end)
	end
	if CFG.afkPulse and idle and os.clock() >= nextPulse then
		nextPulse = os.clock() + 2 + math.random()
		if os.clock() - lastAction > 1.5 then
			local a = math.random() * math.pi * 2
			setMoveWorld(Vector3.new(math.cos(a), 0, math.sin(a)), 0.3)
			pulseUntil = os.clock() + 0.12
		end
	end
end

------------------------------------------------------------------ learning hooks
local function onTouch(team, pred)
	local okM, md = pcall(BV.mode)
	if okM and md ~= "free" then return end
	if pendingShot and pendingShot.seq ~= touches.seq then
		local a = learn.arms[pendingShot.key] or { n = 0, k = 0, e = 0 }
		a.n += 1
		learn.arms[pendingShot.key] = a
		pendingShot = nil
	end
	local recent = os.clock() - lastSlap < 0.9
	if recent and (not pred or not team or math.sign(pred.landPos.X) ~= sideOf(team) or os.clock() - lastSet < 0.9) then
		if pendingHit then pendingShot = { key = pendingHit, seq = touches.seq } pendingHit = nil end
		return
	end
	if pred and team and math.sign(pred.landPos.X) == sideOf(team) then
		local z = zoneOf(pred.landPos, sideOf(team))
		learn.zones[z] = (learn.zones[z] or 0) + 1
		learn.foeHits += 1
		local s1 = pred.samples and pred.samples[1]
		if s1 and s1.v.Y < -8 and s1.v.Magnitude > 40 then learn.foeAir += 1 end
	end
end
local sPrevH, sPrevA
local function onScore(team)
	local h, a = MS:GetAttribute("HomeScore") or 0, MS:GetAttribute("AwayScore") or 0
	if sPrevH and (h ~= sPrevH or a ~= sPrevA) then
		if h >= sPrevH and a >= sPrevA and pendingShot then
			local won = (team == "Home" and h > sPrevH) or (team == "Away" and a > sPrevA)
			local ar = learn.arms[pendingShot.key] or { n = 0, k = 0, e = 0 }
			ar.n += 1
			if won then ar.k += 1 else ar.e = (ar.e or 0) + 1 end
			learn.arms[pendingShot.key] = ar
			stats.learned = (stats.learned or 0) + 1
		end
		pendingShot = nil
		saveLearn()
	end
	sPrevH, sPrevA = h, a
end
connect(CT.onWhiff.Event, function(info)
	if not (CFG.adaptive and CFG.autoSlap) then return end
	local why = type(info) == "table" and tostring(info.reason or info.why or info.kind) or ""
	if why == "late" then learn.win = math.min(0.28, learn.win + 0.01) elseif why == "early" then learn.win = math.max(0.12, learn.win - 0.01) end
	stats.whiffs = (stats.whiffs or 0) + 1
end)

------------------------------------------------------------------ blocker
local blockPlan
local function planBlock(pred, team)
	local side = sideOf(team)
	local air = foeContact(pred, team)
	if not air or math.abs(air.p.X) > 14 then return nil end
	local list = shotThreats(air.p, true, side)
	if #list == 0 then return nil end
	local pts = {}
	for _, pr in ipairs(list) do
		for _, s in ipairs(pr.samples) do
			if s.p.X * side >= 2 then pts[#pts + 1] = { p = s.p, t = s.t } break end
		end
	end
	if #pts < 3 then return nil end
	local best, bestN
	for _, c in ipairs(pts) do
		local n = 0
		for _, q in ipairs(pts) do if math.abs(q.p.Z - c.p.Z) <= 4.2 and math.abs(q.p.Y - c.p.Y) <= 4 then n += 1 end end
		if not bestN or n > bestN then best, bestN = c, n end
	end
	local rise = math.clamp(best.p.Y - 2 - ROOT_Y, 0.5, DJ_APEX - 0.5)
	local tUp, dj = riseTime(rise, CFG.doubleJump)
	if not tUp then return nil end
	return { seq = touches.seq, at = os.clock(), T = Net.now() + air.dt + best.t, pos = Vector3.new(side * 2.2, FLOOR, best.p.Z), y = best.p.Y, rise = rise, tUp = tUp, dj = dj, cov = bestN / #pts }
end
local function runBlock(r, pred, team, canMove)
	local bp = blockPlan
	local side = sideOf(team)
	local now = Net.now()
	if bp.seq ~= touches.seq and not bp.refined and pred and pred.samples then
		for _, s in ipairs(pred.samples) do
			if s.t > now and s.p.X * side >= 1.5 then
				if s.p.X * side <= 9 then
					bp.T, bp.y = s.t, s.p.Y
					bp.pos = Vector3.new(side * 2.2, FLOOR, s.p.Z)
					if not bp.jumped then
						bp.rise = math.clamp(s.p.Y - 2 - ROOT_Y, 0.5, DJ_APEX - 0.5)
						bp.tUp, bp.dj = riseTime(bp.rise, CFG.doubleJump)
						if not bp.tUp then blockPlan = nil return end
					end
				end
				bp.refined = true
				break
			end
		end
	end
	if canMove then moveToward(bp.pos, 1, 0.5) end
	local rise = r.Position.Y - ROOT_Y
	local vy = r.AssemblyLinearVelocity.Y
	if not bp.jumped then
		if now >= bp.T - 0.12 - bp.tUp then
			bp.jumped = os.clock()
			lastJump, lastAction = os.clock(), os.clock()
			pcall(CT.jump)
			stats.blocks = (stats.blocks or 0) + 1
		end
	else
		if rise < 0.5 and not bp.retried and os.clock() - bp.jumped > 0.12 and os.clock() - bp.jumped < 0.4 then
			bp.retried = true
			bp.jumped = os.clock()
			pcall(CT.jump)
		end
		if bp.dj and not bp.djDone and rise > 0.8 and vy <= 3 and os.clock() - bp.jumped > 0.2 then
			bp.djDone = true
			pcall(CT.jump)
		end
		if not bp.floated and rise > 0.8 and rise >= bp.rise - 0.5 and (not bp.dj or bp.djDone) and os.clock() - bp.jumped > 0.1 then
			bp.floated = true
			pcall(CT.softStop)
			stats.floats = (stats.floats or 0) + 1
		end
	end
end

local function receivingServe(team)
	if MS:GetAttribute("State") ~= "Serving" then return false end
	local okM, mode = pcall(BV.mode)
	if not okM or mode ~= "free" then return false end
	local okB, by = pcall(BV.servedBy)
	return okB and by ~= nil and by ~= team
end

------------------------------------------------------------------ main brain
local intercept, spikeAt, readAt, blockAt
local spikeLock
local function step()
	trackTouches()
	intercept, spikeAt, readAt = nil, nil, nil
	local team = myTeam()
	local mstate = MS:GetAttribute("State")
	local okMd, bmode = pcall(BV.mode)
	local inPlay = team ~= nil and (mstate == "InPlay" or (mstate == "Serving" and okMd and bmode == "free"))
	local userHas = userMoving()
	if os.clock() > pulseUntil then setMoveWorld(nil) end

	blockAt = nil
	onScore(team)
	if team and handleServe() then afkTick(false) return end
	if not inPlay then afkTick(true) status = "waiting for a rally" blockPlan = nil return end

	local pred = prediction()
	local R = role()
	local take, why = false, nil
	if pred then take, why = shouldTake(pred, team) end
	local now = Net.now()
	if touches.changed then touches.changed = false onTouch(team, pred) end
	local receiving = receivingServe(team)
	local r0 = root()
	if blockPlan and (now > blockPlan.T + 0.7 or not R.block or receiving) then blockPlan = nil end
	if blockPlan and r0 and CFG.autoSlap then runBlock(r0, pred, team, CFG.autoMove and not userHas) end

	if not take then
		readAt = nil
		local theirBall = pred and math.sign(pred.landPos.X) ~= sideOf(team)
		local spot, cov, kind
		if CFG.readDefense and theirBall then spot, cov, kind = readSpot(pred, team) end
		if R.block and theirBall and pred and CFG.autoSlap then
			if not blockPlan or (not blockPlan.jumped and os.clock() - blockPlan.at > 0.25) then
				local bp = planBlock(pred, team)
				if bp and bp.cov >= 0.3 then blockPlan = bp elseif not (blockPlan and blockPlan.jumped) then blockPlan = nil end
			end
			if blockPlan then
				blockAt = Vector3.new(blockPlan.pos.X, blockPlan.y, blockPlan.pos.Z)
				status = string.format("BLOCK%s: in the path of %d%% of their spikes", blockPlan.floated and " (floating)" or blockPlan.jumped and " (up)" or "", math.floor(blockPlan.cov * 100 + 0.5))
				afkTick(false)
				return
			end
		end
		local idleLong = not pred or (pred.landTime - now) > 2.2 or theirBall
		if CFG.powerUps and idleLong and not userHas then
			local pu, d = nearestPowerUp(team)
			if pu and (not spot or flat(pu.Position - spot).Magnitude < 7) then moveToward(pu.Position, 1, 0.4) status = string.format("grabbing power-up (%.0f studs)", d) afkTick(false) return end
		end
		if spot then
			readAt = spot
			if CFG.autoMove and not userHas then moveToward(spot, 1, 0.8) end
			status = string.format("reading their %s: covering %d%% of their shots", kind, math.floor(cov * 100 + 0.5))
			afkTick(false)
			return
		end
		if CFG.autoMove and not userHas then
			moveToward(homeSpot(team, CFG.wander), CFG.wander and CFG.wanderSpeed or 0.7, 1.5)
		end
		status = why == "out" and "letting it go: landing OUT" or (pred and "not our ball" or "ball not in flight")
		afkTick(not pred)
		return
	end
	afkTick(false)

	local r = root()
	if not r then return end
	local setForMe = MS:GetAttribute("SetFor") == LP.UserId and MS:GetAttribute("SetSeq") == touches.seq
	local ground = groundIntercept(pred, team)
	local spike
	if spikeLock and spikeLock.seq == touches.seq and spikeLock.t - now > -0.15 then
		spike = { s = { p = spikeLock.p, t = spikeLock.t }, dt = spikeLock.t - now, tUp = spikeLock.tUp, dj = spikeLock.dj }
	else
		spikeLock = nil
		local airborneNow = r.Position.Y - ROOT_Y > 1.2
		spike = R.spike and CFG.combos and (setForMe or R.jumpZone) and not airborneNow and not receiving and not blockPlan and spikeIntercept(pred, team) or nil
		if spike and ground and ground.dt < spike.dt - spike.tUp - 0.15 and not setForMe and not R.aggressive then spike = nil end
		if spike then
			spikeLock = { seq = touches.seq, t = spike.s.t, p = spike.s.p, tUp = spike.tUp, dj = spike.dj }
			stats.spikeChances = (stats.spikeChances or 0) + 1
		end
	end

	if spike then
		spikeAt = spike.s.p
		if CFG.autoMove and not userHas then moveToward(spike.s.p, nil, 0.8) end
		if CFG.autoSlap and spikeLock then
			local rise = r.Position.Y - ROOT_Y
			local vy = r.AssemblyLinearVelocity.Y
			local airborne = rise > 0.8
			if not spikeLock.jumpedAt then
				if spike.dt - spike.tUp <= 0.03 and os.clock() - lastJump > 0.35 then
					lastJump = os.clock()
					pcall(CT.jump)
					stats.jumps = (stats.jumps or 0) + 1
					lastAction = os.clock()
					spikeLock.jumpedAt = os.clock()
				end
			elseif not airborne and not spikeLock.retried and os.clock() - spikeLock.jumpedAt > 0.12 and os.clock() - spikeLock.jumpedAt < 0.4 then
				spikeLock.retried = true
				spikeLock.jumpedAt = os.clock()
				lastJump = os.clock()
				pcall(CT.jump)
				stats.jumpRetries = (stats.jumpRetries or 0) + 1
			end
			if spike.dj and spikeLock.jumpedAt and not spikeLock.djDone and airborne and vy <= 3 and os.clock() - spikeLock.jumpedAt > 0.2 then
				spikeLock.djDone = true
				pcall(CT.jump)
				stats.djumps = (stats.djumps or 0) + 1
			end
			if spike.dt <= 0.16 and os.clock() - lastSlap > P.SlapCooldown + 0.05 then
				local plan = doHit("slap", spike.s.p, true, r.Position)
				stats.spikes = (stats.spikes or 0) + 1
				if spike.dj then stats.djSpikes = (stats.djSpikes or 0) + 1 end
				spikeLock = nil
				status = string.format("SPIKE%s", plan and string.format(" -> %s", plan.power > 0 and "hard" or plan.power < 0 and "lob" or "drive") or "")
				return
			end
		end
		status = string.format("%s%s in %.2fs", setForMe and "set for you, going up" or "spike chance", spike.dj and " (double jump)" or "", spike.dt)
		return
	end

	if ground then
		intercept = ground.s.p
		if CFG.autoMove and not userHas then
			moveToward(ground.s.p + Vector3.new(sideOf(team) * 0.8, 0, 0), nil, 0.9)
		end
		status = string.format("getting under it (%.2fs)", ground.dt)
	else
		if CFG.autoMove and not userHas then moveToward(pred.landPos, 1, 0.5) end
		status = "late: sprinting"
		if not blockPlan then tryDive(pred, team) end
	end

	if not CFG.autoSlap then return end
	if receiving then
		for _, s in ipairs(pred.samples or {}) do
			local dt = s.t - now
			if dt >= 0 and dt <= 0.35 then
				local rel = s.p - r.Position
				if flat(rel).Magnitude <= 5.5 and rel.Y > -3 and rel.Y <= 6 and os.clock() - lastSlap > 0.6 then
					lastSlap, lastAction = os.clock(), os.clock()
					pcall(CT.slapForward)
					stats.digs = (stats.digs or 0) + 1
					status = "digging their serve"
					return
				end
			elseif dt > 0.35 then
				break
			end
		end
		status = "receiving serve (dig)"
		return
	end
	local win = CFG.adaptive and learn.win or 0.18
	local selfVy = r.AssemblyLinearVelocity.Y
	local inAir = r.Position.Y - ROOT_Y > 0.8
	for _, s in ipairs(pred.samples or {}) do
		local dt = s.t - now
		if dt >= 0 and dt <= win then
			local myY = r.Position.Y
			if inAir and math.abs(selfVy) >= 1.5 then myY = math.max(ROOT_Y, r.Position.Y + selfVy * dt - 0.5 * GRAV * dt * dt) end
			local myPos = Vector3.new(r.Position.X, myY, r.Position.Z)
			local rel = s.p - myPos
			if flat(rel).Magnitude <= 4.3 and rel.Y > -2.8 and rel.Y <= 5.5 then
				if os.clock() - lastSlap > P.SlapCooldown + 0.05 then
					local ourCount = (touches.team == team) and touches.count or 0
					local m = mate(team)
					local selfSet = CFG.selfSet and R.spike and m == nil
					local wantSet = CFG.combos and ((R.setFirst and m ~= nil) or selfSet) and ourCount == 0 and math.abs(s.p.X) > 6
						and s.v.Magnitude < 50 and rel.Y <= 4.5
					if wantSet and dt > 0.1 then
						if selfSet then aimOverride, aimUntil = Vector3.new(-sideOf(team), 0, 0), os.clock() + 0.5 end
						status = selfSet and "lining up a self-set" or "lining up a set"
						return
					end
					local useSet = wantSet and flat(rel).Magnitude <= 3.5
					if useSet and selfSet then aimOverride, aimUntil = Vector3.new(-sideOf(team), 0, 0), os.clock() + 0.5 end
					local plan = doHit(useSet and "set" or "slap", s.p, inAir, myPos)
					if useSet and selfSet then stats.selfSets = (stats.selfSets or 0) + 1 end
					status = useSet and "SET (combo)" or string.format("slap%s", plan and string.format(" -> %s", plan.power > 0 and "hard" or plan.power < 0 and "lob" or "drive") or "")
				end
				return
			end
		elseif dt > win then
			break
		end
	end
end

------------------------------------------------------------------ overlay
local function drawOverlay()
	local team = myTeam()
	local pred = prediction()
	if pred then
		local now = Net.now()
		local mine = team and math.sign(pred.landPos.X) == sideOf(team)
		local out = ballIsOut(pred)
		local col = out and Color3.fromRGB(200, 200, 200) or mine and Color3.fromRGB(255, 90, 90) or Color3.fromRGB(90, 220, 120)
		if CFG.landing then
			local lp = Vector3.new(pred.landPos.X, FLOOR + 0.2, pred.landPos.Z)
			ring(lp, 2.5, col)
			ring(lp, 0.8, col, 10)
			local p, on = proj(lp + Vector3.new(0, 3, 0))
			if on then text(string.format("%s %.2fs", out and "OUT" or mine and "YOUR SIDE" or "their side", math.max(0, pred.landTime - now)), p, col, 16) end
		end
		if CFG.path and pred.samples then
			local prev
			for _, s in ipairs(pred.samples) do
				if s.t >= now then
					local p, on = proj(s.p)
					if prev and on and prev.on then
						local l = get("Line")
						l.From, l.To, l.Color, l.Thickness = prev.p, p, Color3.fromRGB(255, 230, 120), 1
						l.Transparency = 0.7
					end
					prev = { p = p, on = on }
				end
			end
		end
	end
	for _, pt in ipairs({ { intercept, Color3.new(1, 1, 1) }, { spikeAt, Color3.fromRGB(255, 120, 255) }, { readAt and readAt + Vector3.new(0, 0.3, 0), Color3.fromRGB(255, 220, 60) }, { blockAt, Color3.fromRGB(80, 220, 255) } }) do
		if pt[1] then
			local p, on = proj(pt[1])
			if on then local c = get("Circle") c.Position, c.Radius, c.Color, c.Filled, c.Thickness = p, 7, pt[2], false, 2 end
		end
	end
	if blockAt then
		local p, on = proj(blockAt + Vector3.new(0, 2.5, 0))
		if on then text("BLOCK", p, Color3.fromRGB(80, 220, 255), 13) end
	end
	if readAt then
		local p, on = proj(readAt + Vector3.new(0, 2.5, 0))
		if on then text("READ", p, Color3.fromRGB(255, 220, 60), 13) end
	end
	if CFG.shotPreview and shotPreview then
		ring(shotPreview + Vector3.new(0, 0.2, 0), 2, Color3.fromRGB(120, 180, 255), 16)
		local p, on = proj(shotPreview + Vector3.new(0, 2.5, 0))
		if on then text("shot", p, Color3.fromRGB(120, 180, 255), 13) end
	end
	for _, pu in ipairs(CS:GetTagged("PowerUp")) do
		if pu:IsA("BasePart") then
			local p, on = proj(pu.Position + Vector3.new(0, 2.5, 0))
			if on then text("POWER-UP", p, Color3.fromRGB(255, 140, 40), 14) end
		end
	end
	if CFG.info then
		local lines = {
			string.format("%s %s - %s %s   (first to %s)", MS:GetAttribute("HomeName") or "Home", tostring(MS:GetAttribute("HomeScore")), tostring(MS:GetAttribute("AwayScore")), MS:GetAttribute("AwayName") or "Away", tostring(MS:GetAttribute("WinningScore"))),
			string.format("You: %s · role %s · spikes %d (double-jump %d) · self-sets %d · dives %d", team or "-", CFG.role, stats.spikes or 0, stats.djSpikes or 0, stats.selfSets or 0, stats.dives or 0),
			string.format("Touches: %s x%d · shot clock %s · serving %s", tostring(touches.team), touches.count, tostring(MS:GetAttribute("ClockVal")), tostring(MS:GetAttribute("ServingTeam"))),
			string.format("Move %s · hit %s · read %s · combos %s · shots %s · dive %s · serve %s", CFG.autoMove and "ON" or "off", CFG.autoSlap and "ON" or "off", CFG.readDefense and "ON" or "off", CFG.combos and "ON" or "off", CFG.smartShots and "ON" or "off", CFG.autoDive and "ON" or "off", CFG.autoServe and "ON" or "off"),
			string.format("Blocks %d · floats %d · digs %d · learning: window %.2fs, %d shot results, %d of their hits seen", stats.blocks or 0, stats.floats or 0, stats.digs or 0, learn.win, stats.learned or 0, learn.foeHits),
			"Now: " .. status,
		}
		local bg = get("Square")
		bg.Filled, bg.Color, bg.Transparency, bg.Thickness = true, Color3.new(0, 0, 0), 0.5, 1
		bg.Position, bg.Size = Vector2.new(12, 230), Vector2.new(520, #lines * 17 + 10)
		for i, l in ipairs(lines) do text(l, Vector2.new(18, 230 + (i - 1) * 17 + 5), Color3.new(1, 1, 1), 14, false) end
	end
end

local errCount = 0
connect(RunService.RenderStepped, function()
	if not _alive then return end
	for _, p in pairs(pools) do p.used = 0 end
	local ok, err = pcall(function()
		step()
		flushInput()
		drawOverlay()
	end)
	for _, p in pairs(pools) do for i = p.used + 1, #p.list do p.list[i].Visible = false end end
	if not ok then
		errCount += 1
		stats.errors = errCount
		if errCount <= 5 or errCount % 200 == 0 then warn("[BrN Hub] (" .. errCount .. ") " .. tostring(err)) end
	end
end)

------------------------------------------------------------------ menu (Rayfield)
local RAYFIELD_URL = "https://sirius.menu/rayfield"
if genv.__brnSlapDomeUI and type(genv.__brnSlapDomeUI.Destroy) == "function" then
	pcall(function() genv.__brnSlapDomeUI:Destroy() end)
end
local Rayfield = loadstring(game:HttpGet(RAYFIELD_URL))()
genv.__brnSlapDomeUI = Rayfield
onCleanup(function() pcall(function() Rayfield:Destroy() end) end)

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub",
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "Slap Dome Hub",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = false,
		FolderName = "BrNHub",
		FileName = "SlapDomeConfig",
	},
	KeySystem = false,
})

local Tabs = {
	Play = Window:CreateTab("Play", 0),
	Serve = Window:CreateTab("Serve", 0),
	Extra = Window:CreateTab("Extras", 0),
	Visual = Window:CreateTab("Visual", 0),
	Keys = Window:CreateTab("Hotkeys", 0),
}

local uiElements = {}
local function tg(tab, id, title, key, desc)
	local t = tab:CreateToggle({
		Name = title,
		CurrentValue = CFG[key],
		Flag = id,
		Callback = function(v)
			CFG[key] = v
		end,
	})
	uiElements[id] = { kind = "toggle", obj = t, key = key }
	return t
end
local function sl(tab, id, title, key, mn, mx, inc, suf)
	local s = tab:CreateSlider({
		Name = title,
		Range = { mn, mx },
		Increment = inc or 0.1,
		Suffix = suf or "",
		CurrentValue = CFG[key],
		Flag = id,
		Callback = function(v)
			CFG[key] = v
		end,
	})
	uiElements[id] = { kind = "slider", obj = s, key = key }
	return s
end
local function dd(tab, id, title, key, values)
	local d = tab:CreateDropdown({
		Name = title,
		Options = values,
		CurrentOption = { CFG[key] },
		MultipleOptions = false,
		Flag = id,
		Callback = function(v)
			CFG[key] = extractOption(v, CFG[key])
		end,
	})
	uiElements[id] = { kind = "dropdown", obj = d, key = key }
	return d
end
local function syncElement(id, newVal)
	local item = uiElements[id]
	if not item then return end
	if item.kind == "toggle" then
		pcall(function() item.obj:Set(newVal) end)
	elseif item.kind == "dropdown" then
		pcall(function() item.obj:Set({ newVal }) end)
	end
end

Tabs.Play:CreateSection("Role & Movement")
dd(Tabs.Play, "sd_role", "Role", "role", { "All-rounder", "Defender", "Attacker", "Blocker" })
Tabs.Play:CreateParagraph({
	Title = "Roles",
	Content = "All-rounder (strongest): reads their attack and stands where most of their spikes are reachable, sets on the first touch, spikes from as high as it can, picks the best shot of all.\nDefender: plays deep, never jumps, sets for your teammate, safe lobs and drives with wide margins.\nAttacker: plays at the net, goes up for every spike chance as early as it can, hard hits only.\nBlocker (aggressive): waits at the net, jumps (double jump) into their spike's path, floats there and slaps it straight back; every ball it gets goes over at once.",
})
tg(Tabs.Play, "sd_move", "Auto-move", "autoMove", "Gets under the ball where it'll be at slap height. WASD always takes over.")
tg(Tabs.Play, "sd_slap", "Auto-hit", "autoSlap", "Slaps/sets as the ball reaches you; jumps only for real spikes")
tg(Tabs.Play, "sd_combos", "Combos (set + spike)", "combos", "First touch is a set when your teammate is there; goes up to spike sets near the net")
tg(Tabs.Play, "sd_shots", "Smart shots", "smartShots", "Simulates every aim and power (hard / normal / lob) with the game's physics and takes the shot they can't reach")
tg(Tabs.Play, "sd_outs", "Let out-balls go", "letOutsGo", "Doesn't touch an opponent's hit that will land out")
tg(Tabs.Play, "sd_share", "Share with teammate", "shareTeammate", "Leaves the ball only when your teammate is clearly closer and can get there")
tg(Tabs.Play, "sd_dj", "Double-jump spikes", "doubleJump", "Jumps again at the top of the jump to hit from about 2x higher: much steeper, faster spikes")
tg(Tabs.Play, "sd_selfset", "Self-set (1v1)", "selfSet", "With no teammate: sets the first touch toward the net, then goes up to spike it")
tg(Tabs.Play, "sd_adapt", "Adaptive (learns as it plays)", "adaptive", "Tracks which of its shots win points, where this opponent hits, how much they spike, and tunes its slap timing from early/late misses")
tg(Tabs.Play, "sd_read", "Read their attack (smart defense)", "readDefense", "Simulates every spike and slap the next opposing hitter can make and stands where you + your teammate cover the most")
tg(Tabs.Play, "sd_dive", "Auto-dive (last resort)", "autoDive", "Only when running can't make it, the ball lands in, and the dive won't take you off the court")
tg(Tabs.Play, "sd_wander", "Wander", "wander", "Drift around your spot when the ball isn't yours")
sl(Tabs.Play, "sd_wRange", "Wander range (studs)", "wanderRange", 0, 15, 1, " studs")
sl(Tabs.Play, "sd_wSpeed", "Wander walk speed", "wanderSpeed", 0.2, 1, 0.05, "x")

Tabs.Serve:CreateSection("Serve")
tg(Tabs.Serve, "sd_serve", "Auto-serve", "autoServe", "Tests every aim and arc with the game's own serve physics and serves where they can't reach")
sl(Tabs.Serve, "sd_serveDelay", "Serve delay (s)", "serveDelay", 0.3, 5, 0.1, " s")
tg(Tabs.Serve, "sd_serveArcs", "Pick the best arc too", "serveArcs", "Off = keep the arc you chose")

Tabs.Extra:CreateSection("Extras")
tg(Tabs.Extra, "sd_pu", "Grab power-ups", "powerUps", "Walks into power-ups on your side when the ball isn't coming to you")
tg(Tabs.Extra, "sd_afk", "Anti-AFK", "antiAfk", "Turns off the game's AFK timer and rejoins if it marks you AFK")
tg(Tabs.Extra, "sd_afkPulse", "Activity pulse every 2-3 s", "afkPulse", "A tiny step when nothing's happening")

Tabs.Visual:CreateSection("Overlay")
tg(Tabs.Visual, "sd_land", "Landing marker (+ OUT)", "landing", "Show landing ring and timer")
tg(Tabs.Visual, "sd_path", "Ball path", "path", "Show predicted ball trajectory")
tg(Tabs.Visual, "sd_preview", "Where your shot will land", "shotPreview", "Preview target landing spot")
tg(Tabs.Visual, "sd_info", "Match info panel", "info", "Show live match overlay")

Tabs.Keys:CreateSection("Hotkeys")
local function hot(id, title, def, optKey, cfgKey)
	tab_keys = Tabs.Keys
	tab_keys:CreateKeybind({
		Name = title,
		CurrentKeybind = def,
		HoldToInteract = false,
		Flag = id,
		Callback = function()
			local nxt = not CFG[cfgKey]
			CFG[cfgKey] = nxt
			syncElement(optKey, nxt)
		end,
	})
end
hot("sd_kMove", "Auto-move", "F1", "sd_move", "autoMove")
hot("sd_kSlap", "Auto-hit", "F2", "sd_slap", "autoSlap")
hot("sd_kShots", "Smart shots", "F3", "sd_shots", "smartShots")
hot("sd_kInfo", "Info panel", "F4", "sd_info", "info")
hot("sd_kServe", "Auto-serve", "F5", "sd_serve", "autoServe")
hot("sd_kWander", "Wander", "F6", "sd_wander", "wander")
hot("sd_kDive", "Auto-dive", "F7", "sd_dive", "autoDive")
hot("sd_kRead", "Read their attack", "F9", "sd_read", "readDefense")
Tabs.Keys:CreateKeybind({
	Name = "Cycle role",
	CurrentKeybind = "F8",
	HoldToInteract = false,
	Flag = "sd_kRole",
	Callback = function()
		local order = { "All-rounder", "Defender", "Attacker", "Blocker" }
		local i = table.find(order, CFG.role) or 1
		local nxt = order[i % #order + 1]
		CFG.role = nxt
		syncElement("sd_role", nxt)
	end,
})

Rayfield:Notify({
	Title = "BrN Hub",
	Content = "Slap Dome Hub · F1 move · F2 hit · F5 serve · F8 role · F9 read · RightShift menu",
	Duration = 5,
	Image = 0,
})
