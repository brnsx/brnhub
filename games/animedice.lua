local VERSION = "1.0.0"

local G = getgenv()
local TOKEN = {}
G.BrNAnimeDiceToken = TOKEN
if G.BrNAnimeDice and G.BrNAnimeDice.Unload then pcall(G.BrNAnimeDice.Unload) end
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local Net = RS:WaitForChild("Network")
local F = RS:WaitForChild("Framework"):WaitForChild("Features")

local function req(m)
	local ok, r = pcall(require, m)
	pcall(setthreadidentity, 8)
	return ok and r or nil
end

local D = req(F.Data.DataController)
local QuestCfg = req(F.Quests.QuestConfig)
local CodesCfg = req(F.Codes.CodesConfig)
local AppleCfg = req(F.Autumn.AppleConfig)
local AppleTree = req(F.Autumn.AppleTree)
local TreeCtrl = req(F.Autumn.AppleTreeController)
local RebirthCfg = req(F.Autumn.AppleRebirthConfig)
local AQuestCfg = req(F.Autumn.AutumnQuestConfig)

local S = { cfg = {} }
local cfg = S.cfg
G.BrNAnimeDice = S
local function alive() return G.BrNAnimeDice == S and G.BrNAnimeDiceToken == TOKEN end

local function remote(service, kind, name)
	local svc = Net:FindFirstChild(service)
	local folder = svc and svc:FindFirstChild(kind)
	return folder and folder:FindFirstChild(name)
end

local function fire(service, name, ...)
	local r = remote(service, "RE", name)
	if r then pcall(r.FireServer, r, ...) end
end

local function invoke(service, name, ...)
	local r = remote(service, "RF", name)
	if not r then return false end
	return pcall(r.InvokeServer, r, ...)
end

local function get(f, ...)
	local ok, v = pcall(f, ...)
	return ok and v or nil
end

local function amount(currency)
	local e = get(function() return D.Inventory[currency]() end)
	return e and e.amount or 0
end

local function loop(key, delay, fn)
	task.spawn(function()
		while alive() do
			if cfg[key] then pcall(fn) end
			task.wait(type(delay) == "function" and delay() or delay)
		end
	end)
end

local function slotIds()
	local ids = {}
	for i = 1, 40 do
		if get(function() return D.Slots[tostring(i)]() end) then table.insert(ids, i) end
	end
	return ids
end

loop("autoRoll", 0.25, function()
	invoke("RollService", "RollDice")
end)

loop("autoCollect", 2, function()
	for _, i in ipairs(slotIds()) do fire("PlotService", "CollectBalance", i) end
end)

loop("autoLevel", 1, function()
	for _, i in ipairs(slotIds()) do fire("PlotService", "LevelUpSlot", i) end
end)

local function claimed(list, id)
	if type(list) ~= "table" then return false end
	if list[id] then return true end
	return table.find(list, id) ~= nil
end

loop("autoQuests", 10, function()
	for period, p in pairs(QuestCfg.Periods) do
		local data = get(function() return D.Quests[period]() end)
		if data then
			for _, q in ipairs(p.quests) do
				if type(q) == "table" and q.id and not claimed(data.claimed, q.id)
					and (data.progress and data.progress[q.id] or 0) >= (q.target or math.huge) then
					fire("QuestService", "Claim", period, q.id, data.expiresAt)
				end
			end
		end
	end
end)

loop("autoRewards", 60, function()
	fire("DailyRewardService", "Claim")
	fire("OfflineEarningsService", "Claim")
	fire("GroupRewardService", "Claim")
end)

local function redeemCodes()
	local n = 0
	for code in pairs(CodesCfg or {}) do
		fire("CodesService", "RedeemCode", code)
		n += 1
		task.wait(0.3)
	end
	return n
end

loop("autoApples", 0.1, function()
	local ok, list = invoke("AppleService", "Sync")
	if not ok or type(list) ~= "table" or #list == 0 then task.wait(1) return end
	local char = LP.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	for _, a in ipairs(list) do
		if not (alive() and cfg.autoApples) or S.busy then break end
		if typeof(a.position) == "Vector3" then
			hrp.CFrame = CFrame.new(a.position + Vector3.new(0, 2.5, 0))
			hrp.AssemblyLinearVelocity = Vector3.zero
			task.wait(0.15)
			task.spawn(invoke, "AppleService", "Collect", { a.id })
		end
	end
end)

loop("autoBoard", 1.5, function()
	local board = get(function() return D.AppleBoard() end) or {}
	for _, u in ipairs(AppleCfg.Upgrades) do
		local lvl = AppleCfg.GetLevel(board, u.name)
		if lvl < u.max and AppleCfg.IsUnlocked(u, board) and AppleCfg.GetCost(u, lvl) <= amount("Apples") then
			invoke("AppleService", "BuyUpgrade", u.name, true)
			board = get(function() return D.AppleBoard() end) or board
		end
	end
end)

local function unownedNodes()
	local nodes = {}
	for name, node in pairs(AppleTree.Nodes) do
		if name ~= AppleTree.ROOT and not get(function() return D.AppleTree[name]() end) then
			table.insert(nodes, { name = name, price = node.price or 0 })
		end
	end
	table.sort(nodes, function(a, b) return a.price < b.price end)
	return nodes
end

local function atZone(zoneName, fn)
	local zone = workspace:FindFirstChild("Zones") and workspace.Zones:FindFirstChild(zoneName)
	local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not (zone and hrp) then return end
	S.busy = true
	local back = hrp.CFrame
	hrp.CFrame = CFrame.new(zone.Position + Vector3.new(0, 3, 0))
	hrp.AssemblyLinearVelocity = Vector3.zero
	task.wait(0.3)
	pcall(fn)
	hrp.CFrame = back
	S.busy = false
end

loop("autoTree", 0.5, function()
	local tree = TreeCtrl and TreeCtrl.Tree
	local ready = tree and get(tree.CountAffordable, tree)
	if ready == nil then
		local n = unownedNodes()[1]
		ready = n and n.price <= amount("Apples") and 1 or 0
	end
	if ready <= 0 then return end
	atZone(AppleTree.ZONE, function()
		repeat
			local bought = false
			for _, n in ipairs(unownedNodes()) do
				if n.price > amount("Apples") then break end
				local ok, res = invoke("AppleTreeService", "BuyAppleUpgrade", n.name)
				if ok and res then bought = true end
			end
		until not bought or not (alive() and cfg.autoTree)
	end)
end)

loop("autoRebirthUpgrades", 3, function()
	local data = get(function() return D.AppleRebirth() end)
	if not data or (data.Points or 0) <= 0 then return end
	for _, u in ipairs(RebirthCfg.Upgrades) do
		invoke("AppleRebirthService", "BuyUpgrade", u.name, true)
	end
end)

loop("autoAutumnQuests", 5, function()
	for _, p in ipairs(AQuestCfg.Periods) do
		local st = get(function() return D[p.dataKey]() end)
		if type(st) == "table" and type(st.quests) == "table" then
			local done = 0
			for _, id in ipairs(st.quests) do
				local q = AQuestCfg.GetQuest(id)
				local c = type(st.claimed) == "table" and st.claimed[id] == true
				if not c and q and type(st.progress) == "table" and (st.progress[id] or 0) >= q.target then
					c = select(2, invoke("AutumnQuestService", "Claim", id)) == true
				end
				if c then done += 1 end
			end
			if done >= #st.quests and #st.quests > 0 and not st.bonusClaimed then
				invoke("AutumnQuestService", "ClaimBonus", p.id)
			end
		end
	end
end)

-- Rayfield Gen 2 UI Setup
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
if not alive() then pcall(function() Rayfield:Destroy() end) return end
S.lib = Rayfield

local function addToggle(tab, name, key)
	cfg[key] = false
	return tab:CreateToggle({
		Name = name,
		CurrentValue = false,
		Flag = "BrN_" .. key,
		Callback = function(Value)
			cfg[key] = Value
		end
	})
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
		FileName = "AnimeDice"
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true
	},
	KeySystem = false
})

-- Main Tab
local MainTab = Window:CreateTab("Main", "dices")
MainTab:CreateSection("Farm")
addToggle(MainTab, "Auto Roll", "autoRoll")
addToggle(MainTab, "Auto Collect Money", "autoCollect")
addToggle(MainTab, "Auto Level Up Slots", "autoLevel")

MainTab:CreateSection("Rewards")
addToggle(MainTab, "Auto Claim Quests", "autoQuests")
addToggle(MainTab, "Auto Claim Daily / Offline / Group", "autoRewards")
MainTab:CreateButton({
	Name = "Redeem All Codes",
	Callback = function()
		task.spawn(function()
			local n = redeemCodes()
			Rayfield:Notify({
				Title = "BrN Hub",
				Content = "Tried " .. n .. " codes",
				Duration = 3,
				Image = "check"
			})
		end)
	end
})

-- Autumn Tab
local AutumnTab = Window:CreateTab("Autumn", "leaf")
AutumnTab:CreateSection("Orchard")
addToggle(AutumnTab, "Auto Collect Apples (teleports)", "autoApples")
addToggle(AutumnTab, "Auto Max Apple Board", "autoBoard")
addToggle(AutumnTab, "Auto Max Apple Tree", "autoTree")
addToggle(AutumnTab, "Auto Apple Rebirth Upgrades", "autoRebirthUpgrades")

AutumnTab:CreateSection("Event")
addToggle(AutumnTab, "Auto Claim Autumn Quests + Bonus", "autoAutumnQuests")

-- Misc Tab
local MiscTab = Window:CreateTab("Misc", "settings")
MiscTab:CreateSection("Hub")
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
	Name = "Unload Hub",
	Callback = function()
		S.Unload()
	end
})

function S.Unload()
	for k in pairs(cfg) do cfg[k] = false end
	if G.BrNAnimeDice == S then G.BrNAnimeDice = nil end
	pcall(function() Rayfield:Destroy() end)
end

Rayfield:Notify({
	Title = "BrN Hub " .. VERSION,
	Content = "Loaded successfully! Press K to toggle UI.",
	Duration = 4,
	Image = "sparkles"
})
