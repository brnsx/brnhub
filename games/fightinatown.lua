local VERSION = "1.5.0"

local G = getgenv()
local TOKEN = {}
G.BrNFiatToken = TOKEN
if G.BrNFiat and G.BrNFiat.Unload then pcall(G.BrNFiat.Unload) end
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Http = game:GetService("HttpService")
local LP = Players.LocalPlayer

local function req(m)
	local ok, r = pcall(require, m)
	pcall(setthreadidentity, 8)
	return ok and r or nil
end

local Shared = RS:WaitForChild("Shared")
local Ctl = LP:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("Controllers")
local Config = req(Shared:WaitForChild("Config"))
local Styles = req(Shared:WaitForChild("Styles"))
local Packets = req(Shared:WaitForChild("Packets"))
local PlayerData = req(Shared:WaitForChild("PlayerData"))
local Combat = req(Ctl:WaitForChild("CombatController"))
local Rep = req(Ctl:WaitForChild("CharacterReplicationController"))
local Move = req(Ctl:WaitForChild("MovementController"))
if not (Config and Styles and Packets and Combat and Rep) then
	warn("[BrN Hub] Fight in a Town modules not found")
	return
end

local C = Config.Combat
local WEAVE_IFRAMES = C.Weave.Time or 0.34
local WEAVE_EVERY = C.Weave.Every or 0.7
local SLIP_STUN = C.Weave.Stun or 0.8
local REACH = C.Reach or 5.6
local function setCombat(reach, radius)
	if C.Reach == reach and C.Radius == radius then return true end
	return pcall(function()
		local frozen = table.isfrozen(C)
		if frozen then setreadonly(C, false) end
		C.Reach, C.Radius = reach, radius
		if frozen then setreadonly(C, true) end
	end)
end
if G.BrNFiatBase then setCombat(G.BrNFiatBase[1], G.BrNFiatBase[2]) else G.BrNFiatBase = { C.Reach, C.Radius } end
REACH = G.BrNFiatBase[1]
local PROT_TAG = Config.Protection and Config.Protection.Tag

local CFG_FILE = "brn_fightinatown.json"
local cfg = {
	dodge = false, dodgeM1 = true, dodgeHeavy = true, dodgeGrab = true,
	dodgeDir = "Smart", dodgeRange = 12, dodgeOffset = 0, facingOnly = true,
	antiGrabCounter = true, weavePunish = true, fastPunish = true,
	punish = false, punishMove = "Heavy",
	dashPunish = false, dashMove = "M1", dashRange = 8,
	autoFists = false,
	hitbox = false, hitReach = 1, hitWidth = 0.5,
	parkour = false, parkourReach = 3, climbUp = 3,
	wallNoLoss = false, wallInf = false,
	noCooldowns = false, noLandLock = false, longSlide = false, noFallRagdoll = false,
	esp = false, espInfo = true, espMax = 300,
	autoGrab = false, grabRange = 5,
	vaultEsp = false, vaultAuto = false,
}
pcall(function()
	if isfile and isfile(CFG_FILE) then
		for k, v in pairs(Http:JSONDecode(readfile(CFG_FILE))) do
			if cfg[k] ~= nil and type(cfg[k]) == type(v) then cfg[k] = v end
		end
	end
end)
local function save()
	pcall(function() writefile(CFG_FILE, Http:JSONEncode(cfg)) end)
end

local S = { conns = {}, unlisten = {}, cfg = cfg, unloaded = false }
G.BrNFiat = S
local function alive() return G.BrNFiat == S and G.BrNFiatToken == TOKEN and not S.unloaded end

local function ping()
	local ok, v = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
	return (ok and type(v) == "number") and v / 1000 or 0.1
end

local function myRoot()
	local c = LP.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function myId()
	local ok, l = pcall(Rep.getLocal)
	return ok and l and l.id or nil
end

local function modelOf(id)
	local ok, m = pcall(Rep.getModel, id)
	return ok and m or nil
end

local function posOf(id)
	local ok, r = pcall(Rep.getRemote, id)
	if ok and r and r.x then return Vector3.new(r.x, r.y, r.z) end
	local m = modelOf(id)
	local hrp = m and m:FindFirstChild("HumanoidRootPart")
	return hrp and hrp.Position or nil
end

local function distTo(id)
	local me, p = myRoot(), posOf(id)
	if not me or not p then return math.huge end
	return (Vector3.new(p.X, me.Position.Y, p.Z) - me.Position).Magnitude
end

local function facingMe(id, minDot)
	local m = modelOf(id)
	local hrp = m and m:FindFirstChild("HumanoidRootPart")
	local me, p = myRoot(), posOf(id)
	if not hrp or not me or not p then return false end
	local d = me.Position - p
	d = Vector3.new(d.X, 0, d.Z)
	if d.Magnitude < 1 then return true end
	local look = hrp.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.01 then return true end
	return look.Unit:Dot(d.Unit) >= minDot
end

S.diag = {}
local function note(msg)
	table.insert(S.diag, string.format("%.2f %s", os.clock(), msg))
	if #S.diag > 80 then table.remove(S.diag, 1) end
end

local function threatened(id, mv, ignoreFacing)
	local me, p = myRoot(), posOf(id)
	if not me or not p then return false, "no pos" end
	if math.abs(p.Y - me.Position.Y) > 6 then return false, "height" end
	local hit = mv and mv.hit
	local reach = REACH + 5.5 + (hit and hit.longer or 0)
	local l = mv and mv.lunge
	if l then reach += (l.speed or 0) * (l.time or 0) end
	local dist = distTo(id)
	if dist > math.min(reach, cfg.dodgeRange) then return false, string.format("far %.1f>%.1f", dist, math.min(reach, cfg.dodgeRange)) end
	if cfg.facingOnly and not ignoreFacing and not facingMe(id, 0.25) then return false, "not facing" end
	return true
end

local function protected(id)
	local m = modelOf(id)
	return PROT_TAG and m and m:HasTag(PROT_TAG) or false
end

local function styleOf(id)
	local m = modelOf(id)
	local plr = m and Players:GetPlayerFromCharacter(m)
	local name = plr and PlayerData and select(2, pcall(PlayerData.get, plr, "Style"))
	if type(name) == "string" and Styles.exists(name) then return name end
	return Styles.Default
end

local function state()
	local ok, s = pcall(Combat.inspect)
	return ok and s or {}
end

local function windowStarts(style, kind, index)
	local e = Styles.get(style) or Styles.get(Styles.Default)
	local list = e.windows[kind]
	local w = list and (list[index] or list[#list])
	local spd = math.max(e.stats.Speed or 1, 0.2)
	local out = {}
	if w then for i = 1, #w, 2 do table.insert(out, w[i] / spd) end end
	return out
end

local function dodgeWay(id, mv)
	local mode = cfg.dodgeDir
	if mode == "Left" then return 1 elseif mode == "Right" then return 2 elseif mode == "Back" then return 3 end
	local me, p = myRoot(), posOf(id)
	if not me or not p then return 1 end
	local away = Vector3.new(me.Position.X - p.X, 0, me.Position.Z - p.Z)
	away = away.Magnitude > 0.01 and away.Unit or -me.CFrame.LookVector
	local cf = me.CFrame
	local dirs = { -cf.RightVector, cf.RightVector, -cf.LookVector }
	local straight = mv and (mv.lunge or mv.finish)
	local best, score = 1, -math.huge
	for way, v in ipairs(dirs) do
		v = Vector3.new(v.X, 0, v.Z).Unit
		local a = v:Dot(away)
		local s = straight and a or (1 - math.abs(a)) + a * 0.5
		if s > score then best, score = way, s end
	end
	return best
end

local function blockReason()
	if not Combat.isFighting() then return "fists away" end
	local mode = Move and select(2, pcall(Move.getMode))
	if type(mode) == "string" and mode ~= "Normal" then return "mode " .. mode end
	if Move and not select(2, pcall(Move.isGrounded)) then return "in air" end
	local st = state().stunned
	if st == true or (type(st) == "number" and st > 0) then return "stunned" end
	if not Combat.canAct() then return "menu/other" end
	return nil
end

local function weave(way)
	if not Combat.canAct() then return false end
	return pcall(Combat.weave, way)
end

local faceTarget, faceUntil = nil, 0
table.insert(S.conns, RunService.RenderStepped:Connect(function()
	if not faceTarget or os.clock() > faceUntil then faceTarget = nil return end
	local me, p = myRoot(), posOf(faceTarget)
	if not me or not p then return end
	local flat = Vector3.new(p.X, me.Position.Y, p.Z)
	if (flat - me.Position).Magnitude > 0.1 then
		me.CFrame = CFrame.lookAt(me.Position, flat)
	end
end))

local function attack(id, move)
	if not Combat.canAct() or protected(id) then return false end
	local kind = move == "Heavy" and 2 or 1
	local wait = state().ready or 0
	local maxBuf = cfg.fastPunish and ((C.Buffer or 0.22) * 1.35) or (C.Buffer or 0.22)
	if wait > maxBuf then return false end
	faceTarget, faceUntil = id, os.clock() + math.max(wait, 0) + 0.65
	local me, p = myRoot(), posOf(id)
	if me and p then me.CFrame = CFrame.lookAt(me.Position, Vector3.new(p.X, me.Position.Y, p.Z)) end
	return pcall(Combat.punch, kind)
end

local gen = {}
local function bump(id) gen[id] = (gen[id] or 0) + 1 return gen[id] end

local recent = {}
local recentWeavedAt = {}
local function dup(key)
	local now = os.clock()
	local last = recent[key]
	recent[key] = now
	return last and now - last < 0.05
end

local function scheduleDodges(id, starts, mv, ignoreFacing)
	local g = gen[id]
	local rtt = ping()
	local lead = WEAVE_IFRAMES * 0.5 + rtt + cfg.dodgeOffset / 1000
	for _, t in ipairs(starts) do
		local d = t - lead
		local hitAt = os.clock() + t - rtt
		local function go()
			if not alive() or not cfg.dodge then return end
			if gen[id] ~= g then note(id .. " skip: attacker cancelled") return end
			local ok, why = threatened(id, mv, ignoreFacing)
			if not ok then note(id .. " skip at fire: " .. why) return end
			local cd = state().weaveReady or 0
			if cd > 0 then
				if os.clock() + cd < hitAt - 0.02 then task.delay(cd + 0.01, go) note(id .. " wait cooldown " .. string.format("%.2f", cd))
				else note(id .. " skip: cooldown " .. string.format("%.2f", cd)) end
				return
			end
			local blocked = blockReason()
			if blocked then
				if os.clock() < hitAt - 0.03 then task.delay(1 / 60, go) return end
				note(id .. " skip: blocked (" .. blocked .. ")")
				return
			end
			local way = dodgeWay(id, mv)
			weave(way)
			note(id .. " DODGE way " .. way .. string.format(" hitIn %.2f", hitAt - os.clock()))
		end
		if d <= 0 then go() else task.delay(d, go) end
	end
end

local function onSwung(d)
	if not cfg.dodge then return end
	local me = myId()
	if not me or d.entity == me then return end
	local kind = d.kind == 2 and "Heavy" or "M1"
	if (kind == "M1" and not cfg.dodgeM1) or (kind == "Heavy" and not cfg.dodgeHeavy) then return end
	local style = styleOf(d.entity)
	local mv = Styles.moveOf(style, kind, d.index)
	local justWeaved = cfg.antiGrabCounter and (os.clock() - (recentWeavedAt[d.entity] or -math.huge)) <= 1.25
	local ignoreFacing = justWeaved and kind == "Heavy"
	local ok, why = threatened(d.entity, mv, ignoreFacing)
	if distTo(d.entity) < 14 then note(d.entity .. " swung " .. kind .. d.index .. (ok and "" or (" skip: " .. why))) end
	if not ok then return end
	if dup(tostring(d.entity) .. kind .. tostring(d.index)) then return end
	bump(d.entity)
	local starts = windowStarts(style, kind, d.index)
	if cfg.fastPunish and kind == "Heavy" then
		table.insert(starts, 0.05)
	end
	scheduleDodges(d.entity, starts, mv, ignoreFacing)
end

local function onGrab(d)
	if not cfg.dodge or not cfg.dodgeGrab then return end
	local me = myId()
	if not me or d.id == me then return end
	local dive = d.kind == 2 and C.Grab.Dive
	local mv = { lunge = dive and { speed = dive.Speed, time = dive.Slide } or { speed = C.Grab.Lunge.Speed, time = C.Grab.Lunge.Time } }
	local ignoreFacing = cfg.antiGrabCounter and (os.clock() - (recentWeavedAt[d.id] or -math.huge)) <= 1.25
	if not threatened(d.id, mv, ignoreFacing) then return end
	if dup("grab" .. tostring(d.id)) then return end
	bump(d.id)
	local w = dive and dive.Window or C.Grab.Window
	scheduleDodges(d.id, { 0.03, w and w[1] or 0.2 }, mv, ignoreFacing)
end

local function myStart(move)
	local name = state().style or Styles.Default
	local s = windowStarts(name, move == "Heavy" and "Heavy" or "M1", 1)
	return s[1] or 0.2
end

local Ledge, Vault = Config.Movement.Ledge, Config.Movement.Vault
local function setField(t, k, v)
	if t[k] == v then return end
	pcall(function()
		local frozen = table.isfrozen(t)
		if frozen then setreadonly(t, false) end
		t[k] = v
		if frozen then setreadonly(t, true) end
	end)
end
local PK = G.BrNFiatParkour or { Ledge.Range, Ledge.ReachUp, Ledge.ReachUpFalling, Vault.EarlyStart }
G.BrNFiatParkour = PK
local WR = Config.Movement.WallRun
local WB = G.BrNFiatWall or { WR.SpeedLoss, WR.ClimbCost, WR.MaxTime }
G.BrNFiatWall = WB
local function applyWall()
	setField(WR, "SpeedLoss", cfg.wallNoLoss and 0 or WB[1])
	setField(WR, "ClimbCost", cfg.wallNoLoss and 0 or WB[2])
	setField(WR, "MaxTime", cfg.wallInf and 1e6 or WB[3])
end

local MV = Config.Movement
local MOVES = {
	noCooldowns = { { MV.Vault, "Cooldown", 0 }, { MV.Ledge, "Cooldown", 0 }, { MV.WallRun, "Cooldown", 0 }, { MV.Slide, "Cooldown", 0 }, { MV.Jump, "Cooldown", 0 } },
	noLandLock = { { MV.HardLanding, "Lock", 0 }, { MV.HardLanding, "Height", 1e6 } },
	longSlide = { { MV.Slide, "MaxTime", 1e6 }, { MV.Slide, "Friction", 1 } },
	noFallRagdoll = { { MV.FallDamage, "RagdollHeight", 1e6 } },
}
local MB = G.BrNFiatMoves or {}
G.BrNFiatMoves = MB
for key, list in pairs(MOVES) do
	MB[key] = MB[key] or {}
	for i, e in ipairs(list) do
		if MB[key][i] == nil then MB[key][i] = e[1][e[2]] end
	end
end
local function applyMoves()
	for key, list in pairs(MOVES) do
		for i, e in ipairs(list) do setField(e[1], e[2], cfg[key] and e[3] or MB[key][i]) end
	end
end

local function applyParkour()
	local x = cfg.parkour and cfg.parkourReach or 0
	setField(Ledge, "Range", PK[1] + x)
	local up = cfg.parkour and cfg.climbUp or 0
	setField(Ledge, "ReachUp", PK[2] + up)
	setField(Ledge, "ReachUpFalling", PK[3] + up)
	setField(Vault, "EarlyStart", PK[4] + x * 0.12)
end

local BASE_REACH, BASE_RADIUS = G.BrNFiatBase[1], G.BrNFiatBase[2]
local function applyHitbox()
	setCombat(BASE_REACH + (cfg.hitbox and cfg.hitReach or 0), BASE_RADIUS + (cfg.hitbox and cfg.hitWidth or 0))
end
applyHitbox()
applyParkour()
applyWall()
applyMoves()

local function hitReach()
	return REACH + 1.2 + (cfg.fastPunish and 0.6 or 0)
end

local function onWeaved(d)
	bump(d.entity)
	recentWeavedAt[d.entity] = os.clock()
	local me = myId()
	if not me or d.entity == me then return end
	local m = modelOf(d.entity)
	local hrp = m and m:FindFirstChild("HumanoidRootPart")
	local p0 = posOf(d.entity)
	if not hrp or not p0 then return end
	local cf = hrp.CFrame
	local dir = d.way == 1 and -cf.RightVector or d.way == 2 and cf.RightVector or -cf.LookVector
	local land = p0 + Vector3.new(dir.X, 0, dir.Z).Unit * (C.Weave.Speed * C.Weave.Dash)
	local move = cfg.weavePunish and cfg.dashMove or cfg.punishMove
	local speedFactor = cfg.fastPunish and 0.75 or 1
	local at = math.max(0, (WEAVE_IFRAMES + 0.02 - myStart(move) - ping() * 0.5) * speedFactor)

	if cfg.antiGrabCounter and cfg.dodge and cfg.dodgeGrab and distTo(d.entity) <= math.min(cfg.dodgeRange, REACH + 8) then
		local grabDive = C.Grab and C.Grab.Dive
		local grabMv = { lunge = grabDive and { speed = grabDive.Speed, time = grabDive.Slide } or { speed = C.Grab.Lunge.Speed, time = C.Grab.Lunge.Time } }
		local gw = grabDive and grabDive.Window or (C.Grab and C.Grab.Window)
		scheduleDodges(d.entity, { 0.06, (gw and gw[1]) or 0.2 }, grabMv, true)
	end

	if not (cfg.dashPunish or cfg.weavePunish) then return end
	local maxRange = cfg.weavePunish and math.max(cfg.dashRange, REACH + 5) or cfg.dashRange
	if distTo(d.entity) > maxRange then return end

	local function go()
		if not alive() or not (cfg.dashPunish or cfg.weavePunish) then return end
		local mr = myRoot()
		if not mr then return end
		local flat = Vector3.new(land.X, mr.Position.Y, land.Z)
		local extra = cfg.weavePunish and 1.2 or 0.5
		if (flat - mr.Position).Magnitude > hitReach() + extra and distTo(d.entity) > hitReach() + extra then return end
		attack(d.entity, move)
	end
	if at <= 0 then go() else task.delay(at, go) end
end

local GRAB = C.Grab or {}
local lastGrab = -math.huge
local function grabReady()
	return Combat.grab ~= nil and os.clock() - lastGrab >= (GRAB.Every or 30)
end
local function tryGrab(id)
	if not Combat.canAct() or protected(id) or not select(2, pcall(Combat.ready)) then return false end
	local me, p = myRoot(), posOf(id)
	if me and p then me.CFrame = CFrame.lookAt(me.Position, Vector3.new(p.X, me.Position.Y, p.Z)) end
	pcall(Combat.grab)
	if Combat.canAct() and select(2, pcall(Combat.ready)) then return false end
	lastGrab = os.clock()
	return true
end

local function onHit(d)
	local me = myId()
	if not me then return end
	if d.target == me then note(tostring(d.attacker) .. (bit32.band(d.flags or 0, 4) ~= 0 and " >>> PERFECT DODGE" or (" HIT YOU dmg " .. tostring(d.damage)))) end
	if bit32.band(d.flags or 0, 4) ~= 0 then
		bump(d.attacker)
		if (cfg.punish or cfg.autoGrab) and d.target == me and d.attacker ~= me then
			local t0 = os.clock() - ping() * 0.5
			local grabBy = t0 + SLIP_STUN - ((GRAB.Window and GRAB.Window[1]) or 0.25)
			local hitBy = t0 + SLIP_STUN - myStart(cfg.punishMove)
			task.spawn(function()
				while alive() and os.clock() < math.max(grabBy, hitBy) do
					local dist = distTo(d.attacker)
					if cfg.autoGrab and grabReady() and os.clock() < grabBy and dist <= cfg.grabRange then
						if tryGrab(d.attacker) then note("grab punish") return end
					elseif cfg.punish and os.clock() < hitBy and dist <= hitReach() and attack(d.attacker, cfg.punishMove) then
						return
					end
					task.wait(cfg.fastPunish and 0.015 or 0.03)
				end
			end)
		end
	end
end

local VC = Config.Vault
local paperTags, paperSent, vaultTried, keypad = {}, {}, "", nil
local function vaultCode()
	local c = LP:GetAttribute("VaultCode")
	return type(c) == "string" and c or ""
end
local function havePaper(n)
	local bits = LP:GetAttribute("VaultPapers")
	return type(bits) == "number" and bit32.band(bits, bit32.lshift(1, n - 1)) ~= 0
end
local function findKeypad()
	if keypad and keypad.Parent then return keypad end
	local map = workspace:FindFirstChild("Map")
	for _, d in ipairs(map and map:GetDescendants() or {}) do
		if d.Name == VC.Keypad.Model and d:IsA("Model") then keypad = d return d end
	end
end

local guiParent = (gethui and gethui()) or game:GetService("CoreGui")
for _, o in ipairs(guiParent:GetChildren()) do
	if o.Name == "BrNFiatESP" or o.Name == "EzeFiatESP" then o:Destroy() end
end

local espRoot = Instance.new("Folder")
espRoot.Name = "BrNFiatESP"
espRoot.Parent = guiParent
S.espRoot = espRoot
local espItems = {}
local function clearEsp(plr)
	local e = espItems[plr]
	if e then e.hl:Destroy() e.bb:Destroy() espItems[plr] = nil end
end
local function espFor(plr, char)
	local e = espItems[plr]
	if e and e.char == char then return e end
	clearEsp(plr)
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 0.75
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Adornee = char
	hl.Parent = espRoot
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(200, 34)
	bb.StudsOffset = Vector3.new(0, 3.4, 0)
	bb.AlwaysOnTop = true
	bb.Adornee = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
	bb.Parent = espRoot
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.GothamBold
	t.TextSize = 12
	t.TextStrokeTransparency = 0.4
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Parent = bb
	e = { hl = hl, bb = bb, text = t, char = char }
	espItems[plr] = e
	return e
end
task.spawn(function()
	while alive() do
		local me = myRoot()
		for _, plr in ipairs(Players:GetPlayers()) do
			local char = plr ~= LP and plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local dist = (me and hrp) and (hrp.Position - me.Position).Magnitude or math.huge
			if cfg.esp and hum and hum.Health > 0 and hrp and dist <= cfg.espMax then
				local e = espFor(plr, char)
				local hp = hum.Health / math.max(hum.MaxHealth, 1)
				local col = Color3.fromHSV(0.33 * hp, 0.85, 1)
				e.hl.FillColor, e.hl.OutlineColor = col, col
				e.bb.Enabled = cfg.espInfo
				if cfg.espInfo then
					local style = PlayerData and select(2, pcall(PlayerData.get, plr, "Style"))
					e.text.Text = string.format("%s  %d HP  %dm\n%s", plr.DisplayName, math.floor(hum.Health), math.floor(dist), type(style) == "string" and style or "")
					e.text.TextColor3 = col
				end
			else
				clearEsp(plr)
			end
		end
		for plr in pairs(espItems) do if plr.Parent ~= Players then clearEsp(plr) end end
		task.wait(0.2)
	end
end)

task.spawn(function()
	while alive() and VC and VC.Enabled ~= false do
		task.wait(0.25)
		local mr = myRoot()
		local folder = workspace:FindFirstChild(VC.Papers.Store .. "Papers") or workspace:FindFirstChild("VaultPapers")
		local seen = {}
		for _, part in ipairs(folder and folder:GetChildren() or {}) do
			local n = part:GetAttribute("Paper")
			if type(n) == "number" and part:IsA("BasePart") then
				seen[part] = true
				local got = havePaper(n)
				local dist = mr and (part.Position - mr.Position).Magnitude or math.huge
				local tag = paperTags[part]
				if cfg.vaultEsp then
					if not tag then
						tag = Instance.new("BillboardGui")
						tag.Size = UDim2.fromOffset(160, 30)
						tag.StudsOffset = Vector3.new(0, 2, 0)
						tag.AlwaysOnTop = true
						tag.Adornee = part
						local t = Instance.new("TextLabel")
						t.Name = "T"
						t.BackgroundTransparency = 1
						t.Size = UDim2.fromScale(1, 1)
						t.Font = Enum.Font.GothamBold
						t.TextSize = 14
						t.TextStrokeTransparency = 0.3
						t.Parent = tag
						tag.Parent = espRoot
						paperTags[part] = tag
					end
					tag.T.Text = string.format("CODE PAPER %d  %dm%s", n, math.floor(dist), got and "  (have)" or "")
					tag.T.TextColor3 = got and Color3.fromRGB(150, 150, 150) or Color3.fromRGB(255, 220, 90)
				elseif tag then
					tag:Destroy()
					paperTags[part] = nil
				end
				if cfg.vaultAuto and not got and dist <= VC.Papers.Reach - 1 and os.clock() - (paperSent[n] or 0) > 2 then
					paperSent[n] = os.clock()
					pcall(function() Packets.VaultPaper:send({ paper = n }) end)
					note("vault paper " .. n)
				end
			end
		end
		for part, tag in pairs(paperTags) do if not seen[part] then tag:Destroy() paperTags[part] = nil end end
		local code = vaultCode()
		if cfg.vaultAuto and #code == VC.Digits and not code:find("_", 1, true) and code ~= vaultTried and mr then
			local kp = findKeypad()
			if kp and (kp:GetPivot().Position - mr.Position).Magnitude <= VC.Keypad.Reach - 0.5 then
				vaultTried = code
				task.spawn(function()
					local ok, a, b = pcall(function() return Packets.VaultTry:call({ code = code }) end)
					note("vault try " .. code .. " -> " .. tostring(ok) .. " " .. tostring(a) .. " " .. tostring(b))
				end)
			end
		end
	end
end)

task.spawn(function()
	while alive() do
		task.wait(0.5)
		if cfg.autoFists then
			local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and not Combat.isFighting() then
				pcall(Combat.toggleFists)
				task.wait(1)
			end
		end
	end
end)

table.insert(S.unlisten, Packets.CombatSwung:listen(onSwung))
table.insert(S.unlisten, Packets.GrabTried:listen(onGrab))
table.insert(S.unlisten, Packets.CombatWeaved:listen(onWeaved))
table.insert(S.unlisten, Packets.CombatHit:listen(onHit))

-- Rayfield UI Setup
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
if not alive() then pcall(function() Rayfield:Destroy() end) return end
S.lib = Rayfield

local ready = false

local function addSectionHeader(tab, title)
	if not tab or not tab.CreateSection then return end
	pcall(function() tab:CreateSection(title) end)
end

local function makeLabel(tab, text)
	if not tab or not tab.CreateLabel then return nil end
	local ok, l = pcall(function() return tab:CreateLabel(text) end)
	return ok and l or nil
end

local function addToggle(tab, name, key, onChange)
	if not tab or not tab.CreateToggle then return nil end
	local ok, api = pcall(function()
		return tab:CreateToggle({
			Name = name,
			CurrentValue = cfg[key],
			Flag = "BrN_FIAT_" .. key,
			Callback = function(v)
				if not ready then return end
				if cfg[key] ~= v then
					cfg[key] = v
					if onChange then onChange(v) end
					save()
				end
			end
		})
	end)
	return ok and api or nil
end

local function addSlider(tab, name, key, min, max, inc, onChange)
	if not tab or not tab.CreateSlider then return nil end
	local ok, api = pcall(function()
		return tab:CreateSlider({
			Name = name,
			Range = { min, max },
			Increment = inc or 1,
			Suffix = "",
			CurrentValue = cfg[key],
			Flag = "BrN_FIAT_" .. key,
			Callback = function(v)
				if not ready then return end
				if cfg[key] ~= v then
					cfg[key] = v
					if onChange then onChange(v) end
					save()
				end
			end
		})
	end)
	return ok and api or nil
end

local function addDropdown(tab, name, key, items)
	if not tab or not tab.CreateDropdown then return nil end
	local ok, api = pcall(function()
		return tab:CreateDropdown({
			Name = name,
			Options = items,
			CurrentOption = { cfg[key] },
			MultipleOptions = false,
			Flag = "BrN_FIAT_" .. key,
			Callback = function(opt)
				if not ready then return end
				local v = type(opt) == "table" and opt[1] or opt
				if v and cfg[key] ~= v then
					cfg[key] = v
					save()
				end
			end
		})
	end)
	return ok and api or nil
end

local function addButton(tab, name, fn)
	if not tab or not tab.CreateButton then return nil end
	local ok, api = pcall(function()
		return tab:CreateButton({
			Name = name,
			Callback = fn
		})
	end)
	return ok and api or nil
end

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | Fight in a Town v" .. VERSION,
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "discord.gg/q7sQ33AHH2",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = false,
		FolderName = "BrNHub",
		FileName = "FightInATown"
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true
	},
	KeySystem = false
})

-- Combat Tab
local CombatTab = Window:CreateTab("Combat", nil)

addSectionHeader(CombatTab, "Auto Perfect Dodge")
addToggle(CombatTab, "Auto Perfect Dodge", "dodge")
addToggle(CombatTab, "Dodge Punches (M1)", "dodgeM1")
addToggle(CombatTab, "Dodge Heavies", "dodgeHeavy")
addToggle(CombatTab, "Dodge Grabs / Tackles", "dodgeGrab")
addToggle(CombatTab, "Only If Attacker Faces Me", "facingOnly")
addDropdown(CombatTab, "Dodge Direction", "dodgeDir", { "Smart", "Left", "Right", "Back" })
addSlider(CombatTab, "Dodge Range (studs)", "dodgeRange", 6, 20, 1)
addSlider(CombatTab, "Timing Offset (ms, + = earlier)", "dodgeOffset", -150, 150, 5)
addToggle(CombatTab, "Anti-Grab / Heavy After Weave", "antiGrabCounter")
addToggle(CombatTab, "Punish Enemy Weave / Slip", "weavePunish")
addToggle(CombatTab, "Faster Punish Timing", "fastPunish")

addSectionHeader(CombatTab, "Punish")
addToggle(CombatTab, "Auto Punish After Perfect Dodge", "punish")
addDropdown(CombatTab, "Punish Attack", "punishMove", { "Heavy", "M1" })
addToggle(CombatTab, "Auto Hit Wasted Dashes", "dashPunish")
addDropdown(CombatTab, "Dash Punish Attack", "dashMove", { "M1", "Heavy" })
addSlider(CombatTab, "Dash Punish Range (studs)", "dashRange", 5, 14, 1)
addToggle(CombatTab, "Keep Fists Out", "autoFists")
makeLabel(CombatTab, "Fists must be out (key 1). Perfect dodge stuns the attacker for " .. SLIP_STUN .. "s.")

addSectionHeader(CombatTab, "Auto Grab")
addToggle(CombatTab, "Auto Grab After Perfect Dodge", "autoGrab")
addSlider(CombatTab, "Grab Range (studs)", "grabRange", 3, 7, 0.5)
makeLabel(CombatTab, "Grab goes first after a perfect dodge. Auto Punish hits instead while grab is on its 30s cooldown or the attacker is out of grab range.")

addSectionHeader(CombatTab, "Hitbox")
addToggle(CombatTab, "Hitbox Extender", "hitbox", function() applyHitbox() end)
addSlider(CombatTab, "Extra Reach (studs)", "hitReach", 0, 3, 0.1, function() applyHitbox() end)
addSlider(CombatTab, "Extra Width (studs)", "hitWidth", 0, 2, 0.1, function() applyHitbox() end)

-- Parkour Tab
local MoveTab = Window:CreateTab("Parkour", nil)
addSectionHeader(MoveTab, "Parkour & Movement")
addToggle(MoveTab, "Parkour Reach", "parkour", function() applyParkour() end)
addSlider(MoveTab, "Extra Reach (studs)", "parkourReach", 0.5, 100, 0.5, function() applyParkour() end)
addSlider(MoveTab, "Climb Height (studs)", "climbUp", 0, 100, 0.5, function() applyParkour() end)
makeLabel(MoveTab, "Press Space in the air near a ledge to grab from farther and higher.")
addToggle(MoveTab, "No Wall Run Speed Loss", "wallNoLoss", function() applyWall() end)
addToggle(MoveTab, "Infinite Wall Run", "wallInf", function() applyWall() end)
makeLabel(MoveTab, "Look up while wall running to climb the wall.")
addToggle(MoveTab, "No Parkour Cooldowns", "noCooldowns", function() applyMoves() end)
addToggle(MoveTab, "No Hard Landing Lock", "noLandLock", function() applyMoves() end)
addToggle(MoveTab, "Endless Slide", "longSlide", function() applyMoves() end)
addToggle(MoveTab, "No Fall Ragdoll", "noFallRagdoll", function() applyMoves() end)

-- Visuals Tab
local VisualsTab = Window:CreateTab("Visuals", nil)
addSectionHeader(VisualsTab, "ESP")
addToggle(VisualsTab, "Player ESP", "esp")
addToggle(VisualsTab, "Show Name / HP / Distance / Style", "espInfo")
addSlider(VisualsTab, "Max Distance", "espMax", 50, 1000, 10)
makeLabel(VisualsTab, "Color transitions from green to red based on health.")

addSectionHeader(VisualsTab, "Vault Code")
addToggle(VisualsTab, "Show Code Papers", "vaultEsp")
addToggle(VisualsTab, "Auto Take Papers + Enter Code", "vaultAuto")
makeLabel(VisualsTab, "Each paper gives one digit. Walk near papers, then near the bunker keypad.")

-- Misc Tab
local MiscTab = Window:CreateTab("Misc", nil)
addSectionHeader(MiscTab, "Hub")
makeLabel(MiscTab, "v" .. VERSION .. " - Press K to toggle the Rayfield UI")
addButton(MiscTab, "Copy Discord Invite", function()
	if setclipboard then
		setclipboard("https://discord.gg/q7sQ33AHH2")
		Rayfield:Notify({
			Title = "Discord Copied",
			Content = "Invite link copied to clipboard!",
			Duration = 3
		})
	end
end)
addButton(MiscTab, "Unload Hub", function() S.Unload() end)

ready = true

function S.Unload()
	if S.unloaded then return end
	S.unloaded = true
	ready = false
	for _, f in ipairs(S.unlisten) do pcall(f) end
	for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
	S.unlisten, S.conns = {}, {}
	faceTarget = nil
	pcall(function() S.espRoot:Destroy() end)
	setCombat(BASE_REACH, BASE_RADIUS)
	cfg.parkour = false
	applyParkour()
	cfg.wallNoLoss, cfg.wallInf = false, false
	applyWall()
	cfg.noCooldowns, cfg.noLandLock, cfg.longSlide, cfg.noFallRagdoll = false, false, false, false
	applyMoves()
	if G.BrNFiat == S then G.BrNFiat = nil end
	pcall(function() Rayfield:Destroy() end)
end

Rayfield:Notify({
	Title = "BrN Hub | Fight in a Town v" .. VERSION,
	Content = "Loaded successfully! discord.gg/q7sQ33AHH2",
	Duration = 4
})
