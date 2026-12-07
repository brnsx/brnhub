local VERSION = "1.2.0"
local CFG_FILE = "brn_bd_hub_cfg.json"

local G = getgenv()
local autoload = G.BrNBDAutoload
G.BrNBDAutoload = nil
local TOKEN = {}
G.BrNBDToken = TOKEN
if G.BrNBD and G.BrNBD.Unload then pcall(G.BrNBD.Unload) end
if not game:IsLoaded() then game.Loaded:Wait() end
if G.BrNBDToken ~= TOKEN then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Http = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local Iso = RS:WaitForChild("Iso")

local FX = require(Iso:WaitForChild("FX"))
local Input = require(Iso:WaitForChild("Input"))
local Config = require(Iso:WaitForChild("Config"))
local Profile = require(Iso:WaitForChild("Profile"))
local Core = require(RS:WaitForChild("Packages"):WaitForChild("Core"))
pcall(setthreadidentity, 8)

local FE = Config.FE or 0.8

local cfg = {
	green = false, noContest = false,
	steal = false, stealRange = 4.5, stealExt = false, stealExtFt = 4,
	block = false, blockRange = 7, blockLead = 300, blockExt = false, blockExtFt = 4,
	ankle = false, noDribbleCd = false,
	afkWorld = false, autoClaim = false, antiAfk = false,
}
local TOGGLES = { "green", "noContest", "steal", "stealExt", "block", "blockExt", "ankle", "noDribbleCd", "afkWorld", "autoClaim", "antiAfk" }
pcall(function() for k, v in pairs(Http:JSONDecode(readfile(CFG_FILE))) do cfg[k] = v end end)
if not autoload then
	for _, k in ipairs(TOGGLES) do cfg[k] = false end
end
local function saveCfg() pcall(writefile, CFG_FILE, Http:JSONEncode(cfg)) end

local S = { conns = {}, last = "No shot yet", shots = 0, cfg = cfg, hist = {} }
G.BrNBD = S
local function alive() return G.BrNBD == S and G.BrNBDToken == TOKEN end
local function conn(c) table.insert(S.conns, c) return c end

local function service(name)
	local ok, svc = pcall(Core.GetService, name)
	return ok and svc or nil
end

local ownMeter = FX.meter
local ownPoll = Input.poll
local ownFlash = FX.flash
local pending

FX.flash = function(ev, ...)
	if type(ev) == "table" and S.me and (ev.pi or ev.team) == S.me.idx and ev.grade then
		S.grade = tostring(ev.grade)
	end
	return ownFlash(ev, ...)
end

FX.meter = function(p, s, show, ...)
	if type(p) == "table" and type(s) == "table" and type(s.players) == "table" then
		S.state = s
		if not show then S.myIdx = p.idx end
		S.me = S.myIdx and s.players[S.myIdx]
		local g = p.gather
		if cfg.green and show and (S.myIdx == nil or p.idx == S.myIdx) and type(g) == "table" and not g.oop and type(g.fill) == "number" and Input.holding() then
			local ideal = FE * g.fill
			local dt = S.dt or 1 / 60
			if (g.t or 0) + dt * 0.5 >= ideal then
				pending = { ideal = ideal, fill = g.fill, fin = g.fin }
				Input.verbs.shootUp()
			end
		end
	end
	return ownMeter(p, s, show, ...)
end

Input.poll = function(...)
	local r = ownPoll(...)
	if pending and type(r) == "table" and type(r.actions) == "table" then
		for _, a in ipairs(r.actions) do
			if type(a) == "table" and a.t == "holdEnd" then
				a.held = pending.ideal
				if type(FX.shown) == "table" then
					FX.shown.t = pending.ideal
					FX.shown.at = os.clock()
				end
				S.shots += 1
				S.last = string.format("%s released at %.0f ms", tostring(pending.fin or "jumper"), pending.ideal * 1000)
				pending = nil
				break
			end
		end
	end
	return r
end

local function opponent(s, me)
	local best, bestD
	for _, pl in pairs(s.players) do
		if type(pl) == "table" and pl.idx ~= me.idx and pl.team ~= me.team and pl.x and me.x then
			local d = math.sqrt((pl.x - me.x) ^ 2 + (pl.y - me.y) ^ 2)
			if not bestD or d < bestD then best, bestD = pl, d end
		end
	end
	return best, bestD
end

local function hasBall(s, pl)
	return s.ball and s.ball.state == "held" and s.ball.owner == pl.idx
end

local function pickVt(farthest)
	local s, me = S.state, S.me
	if not s or not me or not s.time then return nil end
	local bestT, bestD
	for _, h in ipairs(S.hist) do
		if s.time - h.t <= 0.45 then
			local d = (h.x - me.x) ^ 2 + (h.y - me.y) ^ 2
			if not bestD or (farthest and d > bestD) or (not farthest and d < bestD) then bestT, bestD = h.t, d end
		end
	end
	return bestT
end

local spoof = { stealUntil = 0, blockUntil = 0 }

local function towards(own, tx, ty, keep, maxFt)
	local dx, dy = tx - own[1], ty - own[2]
	local d = math.sqrt(dx * dx + dy * dy)
	if d <= keep then return own end
	local move = math.min(d - keep, maxFt)
	local out = table.clone(own)
	out[1], out[2] = own[1] + dx / d * move, own[2] + dy / d * move
	return out
end

local function editOwn(own)
	if type(own) ~= "table" or type(own[1]) ~= "number" then return own end
	local s, me = S.state, S.me
	if not s or not me then return own end
	local opp = opponent(s, me)
	if not opp then return own end
	local now = os.clock()
	if cfg.blockExt and now < spoof.blockUntil and (type(opp.gather) == "table" or (s.ball and s.ball.state == "shot")) then
		return towards(own, opp.x, opp.y, 1.5, cfg.blockExtFt)
	end
	if cfg.stealExt and now < spoof.stealUntil and hasBall(s, opp) then
		return towards(own, opp.x, opp.y, 2, cfg.stealExtFt)
	end
	return own
end

local function editActions(actions)
	if type(actions) ~= "table" then return end
	local s, me = S.state, S.me
	if not s or not me then return end
	local defending = not hasBall(s, me)
	for _, a in ipairs(actions) do
		if type(a) == "table" then
			if defending and a.t == "tap" then
				spoof.stealUntil = os.clock() + 0.3
				if cfg.stealExt then a.vt = pickVt(false) or a.vt end
			elseif defending and a.t == "jump" then
				spoof.blockUntil = os.clock() + 0.75
			elseif not defending and cfg.noContest and (a.t == "holdStart" or a.t == "holdEnd") then
				a.vt = pickVt(true) or a.vt
			end
		end
	end
end

local fireClass, ownFire, duelIn, duelMove
task.spawn(function()
	local svc
	while alive() and not svc do
		svc = service("S_DuelGame")
		if not svc then task.wait(0.5) end
	end
	if not svc or not svc.DuelIn then return end
	duelIn, duelMove = svc.DuelIn, svc.DuelMove
	local mt = getmetatable(duelIn)
	fireClass = mt and type(mt.__index) == "table" and mt.__index or nil
	if not fireClass or type(fireClass.Fire) ~= "function" then return end
	ownFire = fireClass.Fire
	fireClass.Fire = function(self, ...)
		if self == duelIn or (duelMove and self == duelMove) then
			local args = table.pack(...)
			local ok = pcall(function()
				if self == duelIn then
					editActions(args[3])
					args[6] = editOwn(args[6])
				else
					args[5] = editOwn(args[5])
				end
			end)
			if ok then return ownFire(self, table.unpack(args, 1, args.n)) end
		end
		return ownFire(self, ...)
	end
end)

local cdKeys = {}
local function setDribbleCd(off)
	if off then
		if next(cdKeys) then return end
		local function save(t, k, v)
			if type(t) == "table" and type(t[k]) == "number" then
				table.insert(cdKeys, { t, k, t[k] })
				t[k] = v
			end
		end
		save(Config.cross, "cd", 0)
		save(Config.play, "cdCap", 0)
		save(Config.play, "moveGap", 0)
		save(Config.play, "chainCut", 0)
		if type(Config.bagMove) == "table" then
			for _, m in pairs(Config.bagMove) do save(m, "cd", 0) end
		end
		if type(Config.bag) == "table" and type(Config.bag.cool) == "table" then
			for k in pairs(Config.bag.cool) do save(Config.bag.cool, k, 0) end
		end
	else
		for _, e in ipairs(cdKeys) do e[1][e[2]] = e[3] end
		table.clear(cdKeys)
	end
end

local lastSteal, lastBlock, lastAnkle = 0, 0, 0
conn(RunService.Heartbeat:Connect(function(dt)
	S.dt = dt
	setDribbleCd(cfg.noDribbleCd)
	local s, me = S.state, S.me
	if not s or not me or s.phase ~= "live" or type(s.ball) ~= "table" then return end
	local opp, d = opponent(s, me)
	if not opp then return end
	if s.time then
		table.insert(S.hist, { t = s.time, x = opp.x, y = opp.y })
		while #S.hist > 0 and s.time - S.hist[1].t > 0.6 do table.remove(S.hist, 1) end
	end
	local now = os.clock()
	if hasBall(s, me) then
		if cfg.ankle and d <= 7.5 and not me.gather and now - lastAnkle > 0.35 and (opp.z or 0) < 0.5 and not opp.fall then
			local reaching = (opp.reach or 0) > 0 or (opp.reachCd or 0) > 0.6
			local sliding = type(opp.move) == "table" and opp.move.m == "slide"
			if reaching or sliding then
				lastAnkle = now
				Input.verbs.cross()
			end
		end
		return
	end
	local og = opp.gather
	local blockR = cfg.blockRange + (cfg.blockExt and cfg.blockExtFt or 0)
	local stealR = cfg.stealRange + (cfg.stealExt and cfg.stealExtFt or 0)
	if cfg.block and type(og) == "table" and not og.oop and type(og.fill) == "number" and d <= blockR and now - lastBlock > 0.8 then
		if FE * og.fill - (og.t or 0) <= cfg.blockLead / 1000 then
			lastBlock = now
			Input.verbs.block()
		end
	elseif cfg.steal and not og and hasBall(s, opp) and (s.ball.secure or 0) <= 0 and d <= stealR and now - lastSteal > 0.8 then
		lastSteal = now
		Input.verbs.steal()
	end
end))

local function inAfkWorld() return RS:GetAttribute("ServerRole") == "Afk" end
local function inMatch() return LP:GetAttribute("InMatch") == true or LP:GetAttribute("MatchId") ~= nil end

local function claimAll()
	local a = Profile.call("loginClaim")
	local b = Profile.call("levelClaimAll")
	local got = {}
	if type(a) == "table" and a.ok then got[#got + 1] = "login day " .. tostring(a.day) end
	if type(b) == "table" and b.ok then got[#got + 1] = "level rewards" end
	return #got > 0 and table.concat(got, ", ") or nil
end

task.spawn(function()
	local lastClaim = 0
	while alive() do
		if cfg.afkWorld and not inAfkWorld() and not inMatch() then
			local svc = service("S_AfkWorld")
			if svc then
				pcall(function() svc.Afk:Fire("go") end)
				task.wait(10)
			end
		end
		if cfg.autoClaim and os.clock() - lastClaim > 120 then
			lastClaim = os.clock()
			pcall(claimAll)
		end
		task.wait(2)
	end
end)

local VirtualUser = game:GetService("VirtualUser")
conn(LP.Idled:Connect(function()
	if not cfg.antiAfk then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end))

-- Rayfield Gen 2 UI Setup
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
if not alive() then pcall(function() Rayfield:Destroy() end) return end
S.lib = Rayfield

local ready = false

local function setCfg(key)
	return function(v)
		if alive() and ready and cfg[key] ~= v then
			cfg[key] = v
			saveCfg()
		end
	end
end

local function addToggle(tab, name, key)
	return tab:CreateToggle({
		Name = name,
		CurrentValue = cfg[key],
		Flag = "BrN_" .. key,
		Callback = setCfg(key)
	})
end

local function addSlider(tab, name, min, max, key, inc)
	return tab:CreateSlider({
		Name = name,
		Range = { min, max },
		Increment = inc or 1,
		Suffix = "",
		CurrentValue = cfg[key],
		Flag = "BrN_" .. key,
		Callback = setCfg(key)
	})
end

local function liveLabel(tab, getText, icon)
	local l = tab:CreateLabel(getText(), icon or "activity")
	task.spawn(function()
		while alive() do
			pcall(function() l:Set(getText()) end)
			task.wait(0.25)
		end
	end)
	return l
end

local function myStats()
	local s, me = S.state, S.me
	local st = s and me and type(s.stats) == "table" and s.stats[me.team]
	return type(st) == "table" and st or {}
end

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | v" .. VERSION,
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "discord.gg/q7sQ33AHH2",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = false,
		FolderName = "BrNHub",
		FileName = "BasketballDuel"
	},
	Discord = {
		Enabled = not autoload,
		Invite = "q7sQ33AHH2",
		RememberJoins = true
	},
	KeySystem = false
})

-- Shooting Tab
local ShootTab = Window:CreateTab("Shooting", "crosshair")
ShootTab:CreateSection("Auto Green")
addToggle(ShootTab, "Auto Green", "green")
ShootTab:CreateLabel("Hold shoot as usual. The hub lets go at the exact green point for jumpers, layups, floaters and dunks.", "info")
addToggle(ShootTab, "Contest Immunity", "noContest")
ShootTab:CreateLabel("Shots are judged as if the defender was at his farthest point of the last half second.", "shield")

ShootTab:CreateSection("Status")
liveLabel(ShootTab, function() return "Last shot: " .. S.last end, "target")
liveLabel(ShootTab, function() return "Last result: " .. (S.grade or "-") end, "award")
liveLabel(ShootTab, function() return "Auto releases: " .. S.shots end, "check-circle")

-- Dribble Tab
local DribTab = Window:CreateTab("Dribble", "zap")
DribTab:CreateSection("Handles")
addToggle(DribTab, "Auto Ankle Breaker", "ankle")
DribTab:CreateLabel("Crosses the moment the defender reaches or slides within 7.5 ft, which drops him.", "info")
addToggle(DribTab, "No Dribble Cooldown", "noDribbleCd")
DribTab:CreateLabel("Removes the wait between crossovers and combo moves.", "zap")

DribTab:CreateSection("Status")
liveLabel(DribTab, function() return "Ankles this game: " .. tostring(myStats().ank or 0) end, "trending-up")

-- Defense Tab
local DefTab = Window:CreateTab("Defense", "shield")
DefTab:CreateSection("Auto Defense")
addToggle(DefTab, "Auto Steal", "steal")
addSlider(DefTab, "Steal Range", 2, 6, "stealRange", 0.1)
addToggle(DefTab, "Auto Block", "block")
addSlider(DefTab, "Block Range", 3, 10, "blockRange", 0.1)
addSlider(DefTab, "Jump Before Release (ms)", 100, 500, "blockLead", 10)

DefTab:CreateSection("Hitbox Extender")
addToggle(DefTab, "Steal Hitbox", "stealExt")
addSlider(DefTab, "Steal Extra Reach (ft)", 1, 8, "stealExtFt", 0.5)
addToggle(DefTab, "Block Hitbox", "blockExt")
addSlider(DefTab, "Block Extra Reach (ft)", 1, 8, "blockExtFt", 0.5)
DefTab:CreateLabel("Works for your own steals and blocks too, not only the auto ones.", "info")
liveLabel(DefTab, function()
	local t = myStats()
	return "Steals " .. tostring(t.stl or 0) .. " - Blocks " .. tostring(t.blk or 0)
end, "bar-chart")

-- Farm Tab
local FarmTab = Window:CreateTab("Farm", "coins")
FarmTab:CreateSection("AFK Farm")
addToggle(FarmTab, "Auto Join AFK World", "afkWorld")
FarmTab:CreateLabel("Sends you to the AFK World from the lobby: coins every minute plus free cosmetic rolls.", "info")
addToggle(FarmTab, "Anti AFK", "antiAfk")

FarmTab:CreateSection("Rewards")
addToggle(FarmTab, "Auto Claim Rewards", "autoClaim")
FarmTab:CreateButton({
	Name = "Claim Rewards Now",
	Callback = function()
		local ok, got = pcall(claimAll)
		Rayfield:Notify({
			Title = "BrN Hub",
			Content = ok and got and ("Claimed: " .. got) or "Nothing to claim",
			Duration = 3,
			Image = "gift"
		})
	end
})

local code = ""
FarmTab:CreateInput({
	Name = "Code",
	CurrentValue = "",
	PlaceholderText = "Enter a code",
	RemoveTextAfterFocusLost = false,
	Flag = "BrN_codeInput",
	Callback = function(t) code = t end
})
FarmTab:CreateButton({
	Name = "Redeem Code",
	Callback = function()
		if code == "" then return end
		local ok, r = pcall(Profile.call, "questFrame", "code", code)
		local msg = ok and type(r) == "table" and (r.msg or (r.ok and "Code redeemed")) or "Invalid code"
		Rayfield:Notify({
			Title = "BrN Hub",
			Content = tostring(msg),
			Duration = 3,
			Image = "ticket"
		})
	end
})

-- Misc Tab
local MiscTab = Window:CreateTab("Misc", "info")
MiscTab:CreateSection("Script")
MiscTab:CreateLabel("v" .. VERSION .. " - Press K to toggle the Rayfield UI", "sparkles")
MiscTab:CreateButton({
	Name = "Copy Discord Invite",
	Callback = function()
		if setclipboard then
			setclipboard("https://discord.gg/q7sQ33AHH2")
			Rayfield:Notify({
				Title = "Discord Copied",
				Content = "Invite link copied to clipboard!",
				Duration = 3,
				Image = "clipboard"
			})
		end
	end
})
MiscTab:CreateButton({
	Name = "Unload Script",
	Callback = function() S.Unload() end
})

ready = true

function S.Unload()
	ready = false
	if G.BrNBD == S then G.BrNBD = nil end
	if FX.meter ~= ownMeter then FX.meter = ownMeter end
	if Input.poll ~= ownPoll then Input.poll = ownPoll end
	if FX.flash ~= ownFlash then FX.flash = ownFlash end
	if fireClass and ownFire then fireClass.Fire = ownFire end
	setDribbleCd(false)
	for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
	pcall(function() Rayfield:Destroy() end)
end

Rayfield:Notify({
	Title = "BrN Hub " .. VERSION,
	Content = "Loaded successfully! discord.gg/q7sQ33AHH2",
	Duration = 4,
	Image = "sparkles"
})
