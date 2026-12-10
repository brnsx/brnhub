-- BrN Hub | Lumber Tycoon 2 (Rayfield UI)
local BrN_LT2_Ver = "1.1.4"

local PlrSvc = game:GetService("Players")
local Wk = game:GetService("Workspace")
local RepSvc = game:GetService("ReplicatedStorage")
local RunLoop = game:GetService("RunService")
local InputSvc = game:GetService("UserInputService")
local LightSvc = game:GetService("Lighting")
local VirtUserSvc = game:GetService("VirtualUser")

if not getsenv or not checkcaller or not hookmetamethod or not debug then
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "BrN Hub | LT2",
			Text = "Unsupported executor.",
			Duration = 5,
		})
	end)
	return
end

local cloneref = cloneref or function(o) return o end
local setthreadidentity = setthreadidentity or (syn and syn.set_thread_identity) or function() end

PlrSvc = cloneref(PlrSvc)
Wk = cloneref(Wk)
RepSvc = cloneref(RepSvc)
RunLoop = cloneref(RunLoop)
InputSvc = cloneref(InputSvc)
LightSvc = cloneref(LightSvc)
VirtUserSvc = cloneref(VirtUserSvc)

local Me = PlrSvc.LocalPlayer
while not Me do
	PlrSvc:GetPropertyChangedSignal("LocalPlayer"):Wait()
	Me = PlrSvc.LocalPlayer
end

local rootEnv = (getgenv and getgenv()) or _G
if type(rootEnv.BrN_LT2_Cleanup) == "function" then
	pcall(rootEnv.BrN_LT2_Cleanup)
end

warn("[BrN Hub | LT2] Booting v" .. BrN_LT2_Ver)

local Flags = {
	WalkSpeed = 16,
	JumpPower = 50,
	Fly = false,
	FlySpeed = 60,
	Noclip = false,
	InfJump = false,
	AutoSell = false,
	AutoFarm = false,
	StopAutoFarm = false,
	ManualCutSession = false,
	TreeSelected = "Generic",
	ChopAmount = 1,
	IsCutting = false,
	Day = false,
	Night = false,
	NoFog = false,
	Shadows = true,
	ReequipAxe = true,
}

local SavedHooks = {}
local ActiveConns = {}
local AutoFarmTglObj
local AutoSellTglObj
local FlyTglObj
local Rayfield
local ScriptActive = true
local CollideBackup = {}
local LightingBackup = nil

local function trackConn(connection)
	ActiveConns[#ActiveConns + 1] = connection
	return connection
end

local function resolveRemote(parent, name, timeout)
	if not parent then return nil end
	local existing = parent:FindFirstChild(name)
	if existing then return existing end
	local deadline = tick() + (timeout or 10)
	while tick() < deadline do
		task.wait(0.1)
		local found = parent:FindFirstChild(name)
		if found then return found end
	end
	return nil
end

local function fireSafe(remote, ...)
	if remote == nil then return end
	pcall(remote.FireServer, remote, ...)
end

local function invokeSafe(remote, ...)
	if remote == nil then return nil end
	local ok, result = pcall(remote.InvokeServer, remote, ...)
	if ok then return result end
	return nil
end

local function getHrp()
	local c = Me.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHum()
	local c = Me.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function warpCharacter(targetCFrame)
	local hrp = getHrp()
	if not hrp then return false end
	hrp.CFrame = targetCFrame
	hrp.Velocity = Vector3.zero
	hrp.RotVelocity = Vector3.zero
	return true
end

local function notifyHub(title, content, duration)
	if Rayfield and Rayfield.Notify then
		pcall(function()
			Rayfield:Notify({
				Title = title or "BrN Hub | LT2",
				Content = content or "",
				Duration = duration or 4,
			})
		end)
	end
end

warn("[BrN Hub | LT2] Resolving remotes...")
local InteractionFolder = resolveRemote(RepSvc, "Interaction", 3)
if not InteractionFolder then
	warn("[BrN Hub | LT2] Interaction folder not found!")
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "BrN Hub | LT2",
			Text = "Interaction folder not found. Is this Lumber Tycoon 2?",
			Duration = 5,
		})
	end)
	return
end

local DragRemote = resolveRemote(InteractionFolder, "ClientIsDragging", 1)
local OwnershipRemote = resolveRemote(InteractionFolder, "ClientRequestOwnership", 1)
local ProxyRemote = resolveRemote(InteractionFolder, "RemoteProxy", 1)
local PropFolder = resolveRemote(RepSvc, "PropertyPurchasing", 1)
local PropValueRemote = PropFolder and resolveRemote(PropFolder, "SetPropertyPurchasingValue", 1)
local PropBuyRemote = PropFolder and resolveRemote(PropFolder, "ClientPurchasedProperty", 1)
local PropExpandRemote = PropFolder and resolveRemote(PropFolder, "ClientExpandedProperty", 1)

if not DragRemote or not OwnershipRemote or not ProxyRemote then
	warn("[BrN Hub | LT2] Missing remotes: Drag=" .. tostring(DragRemote ~= nil) ..
		", Ownership=" .. tostring(OwnershipRemote ~= nil) ..
		", Proxy=" .. tostring(ProxyRemote ~= nil))
end

local function ownsModel(model)
	local owner = model:FindFirstChild("Owner")
	if not owner then return false end
	if owner:IsA("ObjectValue") then return owner.Value == Me end
	if owner:IsA("StringValue") then return owner.Value == Me.Name end
	if owner:FindFirstChild("OwnerString") then return owner.OwnerString.Value == Me.Name end
	return false
end

local function pickOpenPlot()
	local freePlots = {}
	for _, v in pairs(Wk.Properties:GetChildren()) do
		if v:FindFirstChild("Owner") and v.Owner.Value == nil then
			table.insert(freePlots, v)
		end
	end
	if #freePlots == 0 then return nil end
	return freePlots[math.random(1, #freePlots)]
end

local function findOwnedPlot()
	for _, v in pairs(Wk.Properties:GetChildren()) do
		if v:FindFirstChild("Owner") and v.Owner.Value == Me then
			return v
		end
	end
	return nil
end

local function claimFreePlot()
	if findOwnedPlot() then
		notifyHub("Land", "You already own a plot!", 3)
		return false
	end
	local plot = pickOpenPlot()
	if not plot then
		notifyHub("Land", "No free plot available.", 3)
		return false
	end

	invokeSafe(PropValueRemote, true)
	fireSafe(PropBuyRemote, plot, plot.OriginSquare.Position)
	invokeSafe(PropValueRemote, false)
	warpCharacter(plot.OriginSquare.CFrame)
	notifyHub("Land", "Free plot claimed.", 3)
	return true
end

local function expandOwnedPlot()
	local plot = findOwnedPlot()
	if not plot then
		notifyHub("Land", "You need to claim a plot first!", 3)
		return
	end

	local originSquare = plot:FindFirstChild("OriginSquare")
	if not originSquare then
		notifyHub("Land", "OriginSquare not found.", 3)
		return
	end

	if not PropExpandRemote then
		notifyHub("Land", "Expansion remote not found.", 3)
		return
	end

	local spos = originSquare.Position
	local offsets = {
		{ 40, 0 }, { -40, 0 }, { 0, 40 }, { 0, -40 },
		{ 40, 40 }, { 40, -40 }, { -40, 40 }, { -40, -40 },
		{ 80, 0 }, { -80, 0 }, { 0, 80 }, { 0, -80 },
		{ 80, 80 }, { 80, -80 }, { -80, 80 }, { -80, -80 },
		{ 40, 80 }, { -40, 80 }, { 80, 40 }, { 80, -40 },
		{ -80, 40 }, { -80, -40 }, { 40, -80 }, { -40, -80 },
	}

	for _, offset in ipairs(offsets) do
		if not ScriptActive then break end
		local targetCFrame = CFrame.new(spos.X + offset[1], spos.Y, spos.Z + offset[2])
		pcall(function()
			PropExpandRemote:FireServer(plot, targetCFrame)
		end)
		task.wait(0.05)
	end

	notifyHub("Land", "Max plot expansion executed.", 3)
end

local function collectBackpackTools()
	if not Me.Character then return {} end
	Me.Character.Humanoid:UnequipTools()
	local list = {}
	for _, v in pairs(Me.Backpack:GetChildren()) do
		if v.Name ~= "BlueprintTool" then
			table.insert(list, v)
		end
	end
	return list
end

local function equipAxeTool(axeTool)
	if not axeTool then return false end
	local char = Me.Character
	local hum = getHum()
	if not (char and hum) then return false end
	if axeTool.Parent == char then return true end
	local ok = pcall(function()
		hum:EquipTool(axeTool)
	end)
	if not ok then
		pcall(function()
			axeTool.Parent = char
		end)
	end
	local deadline = tick() + 1.5
	while tick() < deadline do
		if axeTool.Parent == char then return true end
		task.wait(0.05)
	end
	return axeTool.Parent == char
end

local function isAxeEquipped(axeTool)
	local char = Me.Character
	return char ~= nil and axeTool ~= nil and axeTool.Parent == char
end

local function sellOwnedWood(isAuto)
	local totalCount = 0
	local sellPos = Vector3.new(314.54, -0.5, 86.823)
	local prevCFrame = getHrp() and getHrp().CFrame
	local emptyAttempts = 0
	local totalAttempts = 0

	while emptyAttempts < 3 and totalAttempts < 30 do
		if not ScriptActive then break end
		totalAttempts = totalAttempts + 1
		if isAuto and Flags.StopAutoFarm then break end

		local targets = {}
		local logModels = Wk:FindFirstChild("LogModels")
		local playerModels = Wk:FindFirstChild("PlayerModels")

		if logModels then
			for _, model in ipairs(logModels:GetChildren()) do
				if model:IsA("Model") and ownsModel(model) then
					table.insert(targets, model)
				end
			end
		end
		if playerModels then
			for _, model in ipairs(playerModels:GetChildren()) do
				if model:IsA("Model") and ownsModel(model) then
					if model:FindFirstChild("WoodSection") or model:FindFirstChild("TreeClass") then
						table.insert(targets, model)
					end
				end
			end
		end

		if #targets == 0 then
			emptyAttempts = emptyAttempts + 1
			task.wait(1)
		else
			emptyAttempts = 0
			for _, model in ipairs(targets) do
				if isAuto and Flags.StopAutoFarm then break end
				totalCount = totalCount + 1

				local sections = {}
				for _, part in ipairs(model:GetDescendants()) do
					if part:IsA("BasePart") and part.Name == "WoodSection" then
						table.insert(sections, part)
					end
				end

				for _, section in ipairs(sections) do
					if isAuto and Flags.StopAutoFarm then break end
					if not section.Parent then
						continue
					end

					local root = getHrp()
					if root and (root.Position - section.Position).Magnitude > 10 then
						root.CFrame = CFrame.new(section.Position + Vector3.new(0, 3, 0))
						task.wait(0.05)
					end

					for _, desc in ipairs(model:GetDescendants()) do
						if desc:IsA("Weld") or desc:IsA("WeldConstraint") or desc:IsA("ManualWeld") then
							if desc.Part0 == section or desc.Part1 == section then
								pcall(function() desc:Destroy() end)
							end
						end
					end

					for _ = 1, 3 do
						fireSafe(DragRemote, model)
						fireSafe(OwnershipRemote, section)
						task.wait(0.01)
					end

					if not (isAuto and Flags.StopAutoFarm) then
						local spin = CFrame.Angles(
							math.rad(math.random(0, 360)),
							math.rad(math.random(0, 360)),
							math.rad(math.random(0, 360))
						)
						section.CFrame = CFrame.new(sellPos.X, sellPos.Y, sellPos.Z) * spin
						section.Velocity = Vector3.zero
					end
				end
			end
			task.wait(0.5)
		end
	end

	if getHrp() and prevCFrame then
		warpCharacter(prevCFrame)
	end
	return totalCount
end

local function splitOwnedWood()
	local hrp = getHrp()
	if not hrp then return end
	local prevCFrame = hrp.CFrame
	local totalCount = 0

	local function processModel(model)
		local highestPart = nil
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and part.Name == "WoodSection" then
				if not highestPart or part.Position.Y > highestPart.Position.Y then
					highestPart = part
				end
			end
		end

		if highestPart then
			totalCount = totalCount + 1
			local root = getHrp()
			if root then
				root.CFrame = CFrame.new(highestPart.Position.X, root.Position.Y, highestPart.Position.Z)
			end
			task.wait(0.05)

			for _, desc in ipairs(model:GetDescendants()) do
				if desc:IsA("Weld") or desc:IsA("WeldConstraint") or desc:IsA("ManualWeld") or desc:IsA("JointInstance") then
					pcall(function() desc:Destroy() end)
				end
			end

			for _ = 1, 3 do
				fireSafe(DragRemote, model)
				task.wait(0.01)
			end

			for _, part in ipairs(model:GetDescendants()) do
				if part:IsA("BasePart") and part.Name == "WoodSection" then
					part.Anchored = false
					local offset = Vector3.new(math.random(-8, 8), 2, math.random(-8, 8))
					part.CFrame = prevCFrame * CFrame.new(offset)
					part.Velocity = Vector3.zero
				end
			end
		end
	end

	local logModels = Wk:FindFirstChild("LogModels")
	if logModels then
		for _, model in ipairs(logModels:GetChildren()) do
			if model:IsA("Model") and ownsModel(model) then
				processModel(model)
			end
		end
	end

	local playerModels = Wk:FindFirstChild("PlayerModels")
	if playerModels then
		for _, model in ipairs(playerModels:GetChildren()) do
			if model:IsA("Model") and ownsModel(model) then
				if model:FindFirstChild("WoodSection") then
					processModel(model)
				end
			end
		end
	end

	warpCharacter(prevCFrame)
	notifyHub("Wood", "Split " .. totalCount .. " wood models.", 3)
end

local function bringOwnedLogs()
	local hrp = getHrp()
	if not hrp then return end
	local prevCFrame = hrp.CFrame
	local count = 0
	local logModels = Wk:FindFirstChild("LogModels")
	if logModels then
		for _, model in ipairs(logModels:GetChildren()) do
			if model:IsA("Model") and ownsModel(model) then
				local highestPart = nil
				for _, desc in ipairs(model:GetDescendants()) do
					if desc.Name == "WoodSection" then
						if not highestPart or desc.Position.Y > highestPart.Position.Y then
							highestPart = desc
						end
					end
				end

				if highestPart then
					if not model.PrimaryPart then model.PrimaryPart = highestPart end
					local targetPos = Vector3.new(highestPart.Position.X, hrp.Position.Y, highestPart.Position.Z)
					hrp.CFrame = CFrame.new(targetPos)
					task.wait(0.05)
					for _ = 1, 5 do
						fireSafe(OwnershipRemote, model)
						fireSafe(DragRemote, model)
						if model.PrimaryPart then
							model:SetPrimaryPartCFrame(prevCFrame * CFrame.new(0, 0, -5))
						end
						task.wait(0.02)
					end
					count = count + 1
				end
			end
		end
	end
	warpCharacter(prevCFrame)
	notifyHub("Wood", "Brought " .. count .. " logs.", 3)
end

local autoSellLoopActive = false
local function runAutoSellLoop()
	if autoSellLoopActive then return end
	autoSellLoopActive = true
	task.spawn(function()
		while ScriptActive and Flags.AutoSell do
			if not Flags.IsCutting and not Flags.ManualCutSession then
				pcall(sellOwnedWood, true)
			end
			task.wait(2)
		end
		autoSellLoopActive = false
	end)
end

local function fetchAxeStats(toolName)
	if typeof(toolName) ~= "string" then
		toolName = toolName.ToolName.Value
	end
	return require(RepSvc.AxeClasses["AxeClass_" .. toolName]).new()
end

local function chooseBestAxe(treeClass)
	local tools = collectBackpackTools()
	if #tools == 0 then
		return false, "No tools found in backpack."
	end
	local ranked = {}
	local chosenTool
	for _, v in pairs(tools) do
		if treeClass == "LoneCave" and v.ToolName.Value == "EndTimesAxe" then
			chosenTool = v
			break
		end
		local stats = fetchAxeStats(v)
		if stats.SpecialTrees and stats.SpecialTrees[treeClass] then
			for k, val in pairs(stats.SpecialTrees[treeClass]) do
				stats[k] = val
			end
		end
		table.insert(ranked, { tool = v, damage = stats.Damage })
	end
	if not chosenTool and treeClass == "LoneCave" then
		return false, "You need an End Times Axe."
	end
	table.sort(ranked, function(a, b) return a.damage > b.damage end)
	return true, chosenTool or ranked[1].tool
end

local KnownTreeList = {
	"Generic", "GoldSwampy", "CaveCrawler", "Cherry", "Frost", "Volcano",
	"Oak", "Walnut", "Birch", "SnowGlow", "Pine", "GreenSwampy",
	"Koa", "Palm", "Spooky", "SpookyNeon", "LoneCave",
}

local TreeClassList = {}
local TreeRegionMap = {}

for _, v in pairs(Wk:GetChildren()) do
	if v.Name == "TreeRegion" then
		TreeRegionMap[v] = {}
		for _, v2 in pairs(v:GetChildren()) do
			if v2:FindFirstChild("TreeClass") then
				local tc = v2.TreeClass.Value
				if not table.find(TreeClassList, tc) then
					table.insert(TreeClassList, tc)
				end
				if not table.find(TreeRegionMap[v], tc) then
					table.insert(TreeRegionMap[v], tc)
				end
			end
		end
	end
end
for _, tree in ipairs(KnownTreeList) do
	if not table.find(TreeClassList, tree) then
		table.insert(TreeClassList, tree)
	end
end
table.sort(TreeClassList, function(a, b)
	if a == "Generic" then return true end
	if b == "Generic" then return false end
	return a < b
end)

local function findLargestTree(treeClass)
	local candidates = {}
	for region, classes in pairs(TreeRegionMap) do
		if table.find(classes, treeClass) then
			for _, model in pairs(region:GetChildren()) do
				if model:IsA("Model") and model:FindFirstChild("Owner") then
					if model:FindFirstChild("TreeClass")
						and model.TreeClass.Value == treeClass
						and (model.Owner.Value == nil or model.Owner.Value == Me)
					then
						local totalMass = 0
						local trunkPart
						for _, child in pairs(model:GetChildren()) do
							if child:IsA("BasePart") then
								if child:FindFirstChild("ID") and child.ID.Value == 1 then
									trunkPart = child
								end
								totalMass = totalMass + child:GetMass()
							end
						end
						if trunkPart and trunkPart.Size.X >= 1 and trunkPart.Size.Y >= 2 and trunkPart.Size.Z >= 1 then
							table.insert(candidates, { tree = model, trunk = trunkPart, mass = totalMass })
						end
					end
				end
			end
		end
	end
	table.sort(candidates, function(a, b) return a.mass > b.mass end)
	return candidates[1]
end

local function chopTargetTree(treeClass, isAuto)
	Flags.IsCutting = true

	local okAxe, axeTool = chooseBestAxe(treeClass)
	if not okAxe then
		Flags.IsCutting = false
		return false, axeTool
	end

	local treeData = findLargestTree(treeClass)
	if not treeData then
		Flags.IsCutting = false
		return false, "No valid " .. treeClass .. " tree found."
	end

	local targetTree = treeData.tree
	local hrp = getHrp()
	local prevCFrame = hrp.CFrame
	local axeStats = fetchAxeStats(axeTool)
	local damage = axeStats.Damage
	if axeStats.SpecialTrees and axeStats.SpecialTrees[treeClass] then
		damage = axeStats.SpecialTrees[treeClass].Damage
	end

	local anchorPos = Instance.new("BodyPosition")
	anchorPos.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
	anchorPos.Position = treeData.trunk.Position
	anchorPos.Parent = hrp

	warpCharacter(treeData.trunk.CFrame)
	task.wait(0.2)

	if Flags.ReequipAxe then
		if not equipAxeTool(axeTool) then
			anchorPos:Destroy()
			warpCharacter(prevCFrame)
			Flags.IsCutting = false
			return false, "Axe would not stay in hand."
		end
	end

	local felled = false
	local felledConn
	felledConn = Wk.LogModels.ChildAdded:Connect(function(child)
		local owner = child:WaitForChild("Owner", 3)
		if owner and owner.Value == Me and child.TreeClass.Value == treeClass then
			felled = true
			local woodSection = child:FindFirstChild("WoodSection")
			if not child.PrimaryPart and woodSection then
				child.PrimaryPart = woodSection
			end
			for _ = 1, 30 do
				if not ScriptActive then break end
				if (isAuto and Flags.StopAutoFarm) or (not isAuto and not Flags.ManualCutSession) then break end
				fireSafe(OwnershipRemote, child)
				fireSafe(DragRemote, child)
				if child.PrimaryPart then
					child:SetPrimaryPartCFrame(prevCFrame)
				end
				task.wait(0.02)
			end
		end
	end)

	local startTime = tick()
	local equipFails = 0
	while not felled and tick() - startTime < 60 do
		if not ScriptActive then break end
		if (isAuto and Flags.StopAutoFarm) or (not isAuto and not Flags.ManualCutSession) then break end

		if Flags.ReequipAxe and not isAxeEquipped(axeTool) then
			if equipAxeTool(axeTool) then
				equipFails = 0
				task.wait(0.05)
			else
				equipFails = equipFails + 1
				if equipFails >= 8 then break end
				task.wait(0.15)
				continue
			end
		end

		if targetTree.Parent then
			fireSafe(ProxyRemote, targetTree.CutEvent, {
				tool = axeTool,
				faceVector = Vector3.new(1, 0, 0),
				height = 0.32,
				sectionId = 1,
				hitPoints = damage,
				cooldown = -14,
				cuttingClass = "Axe",
			})
		end
		task.wait(0.1)
	end

	task.wait(0.5)
	if felledConn then felledConn:Disconnect() end

	if anchorPos then
		anchorPos:Destroy()
	end

	warpCharacter(prevCFrame)
	Flags.IsCutting = false

	if not felled then
		if not ScriptActive then return false, "Stopped" end
		if (isAuto and Flags.StopAutoFarm) or (not isAuto and not Flags.ManualCutSession) then
			return false, "Stopped"
		end
		if equipFails >= 8 then
			return false, "Anti-cheat kept unequipping the axe."
		end
		return false, "Timed out. Tree might be unchoppable."
	end

	return true, "Success"
end

local function runAutoFarmCycle()
	local failCount = 0
	while ScriptActive and Flags.AutoFarm and not Flags.StopAutoFarm do
		if not Me.Character or not Me.Character:FindFirstChild("HumanoidRootPart") then
			notifyHub("Farm", "Player died. Waiting for respawn...", 3)
			pcall(function() Me.CharacterAdded:Wait() end)
			task.wait(2)
		end

		if not ScriptActive then break end
		if Flags.StopAutoFarm then break end

		local cutSuccess = 0

		for i = 1, Flags.ChopAmount do
			if not ScriptActive then break end
			if not Flags.AutoFarm or Flags.StopAutoFarm then break end

			local ok, err = chopTargetTree(Flags.TreeSelected, true)
			if ok then
				cutSuccess = cutSuccess + 1
				notifyHub("Farm", "Cut " .. i .. "/" .. Flags.ChopAmount, 1)
			else
				if err == "Stopped" then
					break
				end
				failCount = failCount + 1
				notifyHub("Farm", "Cut failed: " .. err, 2)
				if failCount >= 5 then
					notifyHub("Farm", "Stopped after 5 failures.", 5)
					Flags.AutoFarm = false
					task.defer(function()
						if AutoFarmTglObj and AutoFarmTglObj.Set then
							pcall(function() AutoFarmTglObj:Set(false) end)
						end
					end)
					return
				end
				break
			end
			task.wait(0.5)
		end

		if cutSuccess > 0 and ScriptActive and not Flags.StopAutoFarm then
			failCount = 0
			task.wait(0.5)
			local sold = sellOwnedWood(true)
			notifyHub("Farm", "Sold " .. sold .. " logs. Continuing...", 2)
		end

		task.wait(0.5)
	end

	Flags.IsCutting = false
	if not Flags.AutoFarm and not Flags.StopAutoFarm then
		task.defer(function()
			if AutoFarmTglObj and AutoFarmTglObj.Set then
				pcall(function() AutoFarmTglObj:Set(false) end)
			end
		end)
	end
end

SavedHooks.namecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
	if ScriptActive then
		if getnamecallmethod() == "Kick" then
			return task.wait(9e9)
		end
		if tostring(self) == "Ban" or tostring(self) == "AddLog" then
			return true
		end
	end
	return SavedHooks.namecall(self, ...)
end))

local function bindCharacterStats(char)
	local hum = char:WaitForChild("Humanoid")
	trackConn(hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if not ScriptActive then return end
		if hum.WalkSpeed ~= Flags.WalkSpeed and Flags.WalkSpeed > 16 then
			hum.WalkSpeed = Flags.WalkSpeed
		end
	end))
	trackConn(hum:GetPropertyChangedSignal("JumpPower"):Connect(function()
		if not ScriptActive then return end
		if hum.JumpPower ~= Flags.JumpPower and Flags.JumpPower > 50 then
			hum.JumpPower = Flags.JumpPower
		end
	end))
	if Flags.WalkSpeed > 16 then hum.WalkSpeed = Flags.WalkSpeed end
	if Flags.JumpPower > 50 then hum.JumpPower = Flags.JumpPower end
end

trackConn(Me.CharacterAdded:Connect(bindCharacterStats))
if Me.Character then bindCharacterStats(Me.Character) end

trackConn(InputSvc.InputBegan:Connect(function(input, gpe)
	if not ScriptActive then return end
	if gpe or input.UserInputType ~= Enum.UserInputType.MouseButton1 or not InputSvc:IsKeyDown(Enum.KeyCode.LeftControl) then
		return
	end
	local hrp = getHrp()
	if hrp then
		local mouse = Me:GetMouse()
		warpCharacter(CFrame.new(mouse.Hit.Position + Vector3.new(0, hrp.Size.Y, 0)))
	end
end))

local FlyVel, FlyGyro, FlyLoopConn
local function enableFlight()
	local hrp = getHrp()
	local hum = getHum()
	if not hrp or not hum then return end
	hum.PlatformStand = true
	FlyVel = Instance.new("BodyVelocity")
	FlyVel.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	FlyVel.Parent = hrp
	FlyGyro = Instance.new("BodyGyro")
	FlyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
	FlyGyro.P = 1e4
	FlyGyro.Parent = hrp
	FlyLoopConn = RunLoop.Heartbeat:Connect(function()
		if not ScriptActive then return end
		if not Flags.Fly or not FlyVel or not FlyVel.Parent then return end
		local mv = Vector3.zero
		local cam = Wk.CurrentCamera
		if InputSvc:IsKeyDown(Enum.KeyCode.W) then mv = mv + cam.CFrame.LookVector end
		if InputSvc:IsKeyDown(Enum.KeyCode.S) then mv = mv - cam.CFrame.LookVector end
		if InputSvc:IsKeyDown(Enum.KeyCode.A) then mv = mv - cam.CFrame.RightVector end
		if InputSvc:IsKeyDown(Enum.KeyCode.D) then mv = mv + cam.CFrame.RightVector end
		if InputSvc:IsKeyDown(Enum.KeyCode.Space) then mv = mv + Vector3.yAxis end
		if InputSvc:IsKeyDown(Enum.KeyCode.LeftControl) then mv = mv - Vector3.yAxis end
		FlyVel.Velocity = mv.Magnitude > 0 and mv.Unit * Flags.FlySpeed or Vector3.zero
		FlyGyro.CFrame = cam.CFrame
	end)
end

local function disableFlight()
	if FlyLoopConn then FlyLoopConn:Disconnect() FlyLoopConn = nil end
	if FlyVel then FlyVel:Destroy() FlyVel = nil end
	if FlyGyro then FlyGyro:Destroy() FlyGyro = nil end
	local hum = getHum()
	if hum then hum.PlatformStand = false end
end

trackConn(InputSvc.JumpRequest:Connect(function()
	if not ScriptActive then return end
	if Flags.InfJump and Me.Character then
		Me.Character:FindFirstChildOfClass("Humanoid"):ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

trackConn(RunLoop.Stepped:Connect(function()
	if not ScriptActive then return end
	if not Flags.Noclip then return end
	local c = Me.Character
	if not c then return end
	for _, p in pairs(c:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then
			if CollideBackup[p] == nil then CollideBackup[p] = p.CanCollide end
			p.CanCollide = false
		end
	end
end))

trackConn(Me.Idled:Connect(function()
	if not ScriptActive then return end
	pcall(function()
		VirtUserSvc:Button2Down(Vector2.new(0, 0), Wk.CurrentCamera.CFrame)
		task.wait(1)
		VirtUserSvc:Button2Up(Vector2.new(0, 0), Wk.CurrentCamera.CFrame)
	end)
end))

local function grantTempBlueprints()
	local playerBlueprints = Me.PlayerBlueprints.Blueprints
	for _, v in pairs(RepSvc.ClientItemInfo:GetChildren()) do
		if v:FindFirstChild("WoodCost") and not playerBlueprints:FindFirstChild(v.Name) then
			v:Clone().Parent = playerBlueprints
		end
	end
	notifyHub("Local", "Temporary blueprints added.", 3)
end

local MapLocations = {
	{ "Wood R Us", CFrame.new(264, 3, 57) },
	{ "Links Logic", CFrame.new(114, 3, -611) },
	{ "Volcano", CFrame.new(-1585, 625, 1140) },
	{ "Swamp", CFrame.new(-1209, 138, -801) },
	{ "Cave", CFrame.new(3581, -177, 430) },
	{ "Palm Island", CFrame.new(2549, 5, -42) },
	{ "Spawn", CFrame.new(0, 5, 0) },
}

LightingBackup = {
	TimeOfDay = LightSvc.TimeOfDay,
	FogEnd = LightSvc.FogEnd,
	GlobalShadows = LightSvc.GlobalShadows,
}

---------------------------------------------------------------- Rayfield UI Setup
pcall(setthreadidentity, 8)
Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | Lumber Tycoon 2",
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "discord.gg/q7sQ33AHH2",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "BrNHub",
		FileName = "LumberTycoon2_v1",
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true,
	},
	KeySystem = false,
})

local pages = {}
for _, tabName in ipairs({ "Local", "Land", "Tree", "Wood", "Environment", "Teleport", "Credits" }) do
	pages[tabName] = Window:CreateTab(tabName, nil)
end

local function sec(page, title)
	local p = pages[page]
	if p and p.CreateSection then pcall(function() p:CreateSection(title) end) end
end

local function lbl(page, text)
	local p = pages[page]
	if not p or not p.CreateLabel then return nil end
	local ok, l = pcall(function() return p:CreateLabel(text) end)
	return ok and l or nil
end

local function tgl(page, name, flag, defVal, cb)
	local p = pages[page]
	local obj
	pcall(function()
		obj = p:CreateToggle({
			Name = name,
			CurrentValue = defVal == true,
			Flag = flag,
			Callback = function(v) if cb then cb(v) end end,
		})
	end)
	return obj
end

local function dd(page, name, options, defVal, flag, cb)
	local p = pages[page]
	local obj
	pcall(function()
		obj = p:CreateDropdown({
			Name = name,
			Options = options,
			CurrentOption = { defVal },
			MultipleOptions = false,
			Flag = flag,
			Callback = function(opt)
				local chosen = type(opt) == "table" and opt[1] or opt
				if cb then cb(chosen) end
			end,
		})
	end)
	return obj
end

local function sld(page, name, minV, maxV, defV, stepV, flag, cb)
	local p = pages[page]
	pcall(function()
		p:CreateSlider({
			Name = name,
			Range = { minV, maxV },
			Increment = stepV or 1,
			Suffix = "",
			CurrentValue = defV,
			Flag = flag,
			Callback = function(v) if cb then cb(v) end end,
		})
	end)
end

local function btn(page, name, cb)
	local p = pages[page]
	pcall(function()
		p:CreateButton({
			Name = name,
			Callback = function() task.spawn(cb) end,
		})
	end)
end

local function kb(page, name, defKey, flag, cb)
	local p = pages[page]
	if not p or not p.CreateKeybind then return end
	pcall(function()
		p:CreateKeybind({
			Name = name,
			CurrentKeybind = defKey,
			HoldToInteract = false,
			Flag = flag,
			Callback = function() if cb then cb() end end,
		})
	end)
end

-- Local Tab
sec("Local", "BrN Hub & Movement")
lbl("Local", "BrN Hub | LT2 (v" .. BrN_LT2_Ver .. ") - discord.gg/q7sQ33AHH2")
btn("Local", "Copy Discord Invite", function()
	local invite = "https://discord.gg/q7sQ33AHH2"
	if type(setclipboard) == "function" then
		setclipboard(invite)
		notifyHub("Discord", "Invite link copied to clipboard!", 3)
	else
		notifyHub("Discord", "Link: " .. invite, 8)
	end
end)

sld("Local", "Walk Speed", 16, 500, 16, 1, "BrN_LT2_WalkSpeed", function(v)
	Flags.WalkSpeed = v
	local hum = getHum()
	if hum then hum.WalkSpeed = v end
end)

sld("Local", "Jump Power", 50, 500, 50, 1, "BrN_LT2_JumpPower", function(v)
	Flags.JumpPower = v
	local hum = getHum()
	if hum then hum.JumpPower = v end
end)

sld("Local", "Fly Speed", 20, 300, 60, 5, "BrN_LT2_FlySpeed", function(v)
	Flags.FlySpeed = v
end)

sec("Local", "Toggles & Tools")
FlyTglObj = tgl("Local", "Fly", "BrN_LT2_Fly", false, function(v)
	Flags.Fly = v
	if v then enableFlight() else disableFlight() end
end)

kb("Local", "Fly Keybind", "F", "BrN_LT2_FlyKey", function()
	if FlyTglObj and FlyTglObj.Set then
		FlyTglObj:Set(not Flags.Fly)
	else
		Flags.Fly = not Flags.Fly
		if Flags.Fly then enableFlight() else disableFlight() end
	end
end)

tgl("Local", "Noclip", "BrN_LT2_Noclip", false, function(v)
	Flags.Noclip = v
	if not v then
		for part, saved in pairs(CollideBackup) do
			if part.Parent then pcall(function() part.CanCollide = saved end) end
		end
		CollideBackup = {}
	end
end)

tgl("Local", "Infinite Jump", "BrN_LT2_InfJump", false, function(v)
	Flags.InfJump = v
end)

btn("Local", "Temp Blueprints", grantTempBlueprints)

-- Land Tab
sec("Land", "Plot Management")
btn("Land", "Free Land", claimFreePlot)
btn("Land", "Expand Land", expandOwnedPlot)

-- Tree Tab
sec("Tree", "Cutting & Auto Farm")
dd("Tree", "Tree Type", TreeClassList, "Generic", "BrN_LT2_TreeType", function(v)
	Flags.TreeSelected = tostring(v)
	notifyHub("Tree", "Selected: " .. tostring(v), 2)
end)

sld("Tree", "Chop Quantity", 1, 50, 1, 1, "BrN_LT2_ChopAmount", function(v)
	Flags.ChopAmount = v
end)

tgl("Tree", "Re-equip Axe After Teleport", "BrN_LT2_ReequipAxe", true, function(v)
	Flags.ReequipAxe = v
end)

btn("Tree", "Bring & Cut Trees (Start / Stop)", function()
	if Flags.ManualCutSession then
		Flags.ManualCutSession = false
		notifyHub("Tree", "Stopping cut session...", 2)
		return
	end
	if Flags.TreeSelected == "" then
		notifyHub("Tree", "Select a tree type first.", 3)
		return
	end
	if Flags.AutoFarm or Flags.IsCutting then
		notifyHub("Tree", "Farm or cut already in progress.", 3)
		return
	end

	Flags.ManualCutSession = true
	notifyHub("Tree", "Cut session started. Click again to stop.", 2)

	local successCount = 0
	for i = 1, Flags.ChopAmount do
		if not Flags.ManualCutSession then break end
		local ok, err = chopTargetTree(Flags.TreeSelected, false)
		if ok then
			successCount = successCount + 1
			notifyHub("Tree", "Cut " .. i .. "/" .. Flags.ChopAmount, 2)
		else
			if err ~= "Stopped" then
				notifyHub("Tree", "Failed: " .. err, 3)
			end
			break
		end
		task.wait(0.5)
	end
	Flags.ManualCutSession = false
	if successCount > 0 then
		notifyHub("Tree", "Finished. " .. successCount .. "/" .. Flags.ChopAmount .. " trees cut.", 3)
	end
end)

AutoFarmTglObj = tgl("Tree", "Auto Farm", "BrN_LT2_AutoFarm", false, function(v)
	if v then
		if Flags.TreeSelected == "" then
			notifyHub("Farm", "Select a tree type first!", 3)
			task.defer(function()
				if AutoFarmTglObj and AutoFarmTglObj.Set then
					pcall(function() AutoFarmTglObj:Set(false) end)
				end
			end)
			return
		end
		Flags.AutoFarm = true
		Flags.StopAutoFarm = false
		Flags.ManualCutSession = false
		if Flags.AutoSell then
			Flags.AutoSell = false
			task.defer(function()
				if AutoSellTglObj and AutoSellTglObj.Set then
					pcall(function() AutoSellTglObj:Set(false) end)
				end
			end)
		end
		notifyHub("Farm", "Auto Farm started: " .. Flags.TreeSelected, 3)
		task.spawn(runAutoFarmCycle)
	else
		if Flags.AutoFarm then
			Flags.AutoFarm = false
			Flags.StopAutoFarm = true
			notifyHub("Farm", "Auto Farm stopped.", 3)
		end
	end
end)

-- Wood Tab (reordered: Bring/Split/Sell/Auto Sell)
sec("Wood", "Wood Processing & Selling")
btn("Wood", "Bring All Logs", bringOwnedLogs)
btn("Wood", "Split All Wood", splitOwnedWood)
btn("Wood", "Sell Everything", function()
	Flags.StopAutoFarm = false
	local count = sellOwnedWood(false)
	if count > 0 then
		notifyHub("Wood", "Sold " .. count .. " wood models.", 3)
	else
		notifyHub("Wood", "You don't have any owned wood to sell!", 3)
	end
end)

AutoSellTglObj = tgl("Wood", "Auto Sell", "BrN_LT2_AutoSell", false, function(v)
	if v then
		Flags.AutoSell = true
		if Flags.AutoFarm then
			Flags.AutoFarm = false
			Flags.StopAutoFarm = true
			task.defer(function()
				if AutoFarmTglObj and AutoFarmTglObj.Set then
					pcall(function() AutoFarmTglObj:Set(false) end)
				end
			end)
		end
		notifyHub("Wood", "Auto Sell started.", 3)
		runAutoSellLoop()
	else
		if Flags.AutoSell then
			Flags.AutoSell = false
			notifyHub("Wood", "Auto Sell stopped.", 3)
		end
	end
end)

-- Environment Tab
sec("Environment", "Lighting & Atmosphere")
tgl("Environment", "Always Day", "BrN_LT2_Day", false, function(v)
	Flags.Day = v
	if v then
		Flags.Night = false
		LightSvc.TimeOfDay = "12:00:00"
		if LightSvc:FindFirstChild("SunPos") then LightSvc.SunPos.Value = 1 end
	end
end)

tgl("Environment", "Always Night", "BrN_LT2_Night", false, function(v)
	Flags.Night = v
	if v then
		Flags.Day = false
		LightSvc.TimeOfDay = "00:00:00"
		if LightSvc:FindFirstChild("SunPos") then LightSvc.SunPos.Value = -1 end
	end
end)

tgl("Environment", "No Fog", "BrN_LT2_NoFog", false, function(v)
	Flags.NoFog = v
	if v then
		LightSvc.FogEnd = 100000
	elseif LightingBackup then
		LightSvc.FogEnd = LightingBackup.FogEnd
	end
end)

tgl("Environment", "Shadows", "BrN_LT2_Shadows", true, function(v)
	Flags.Shadows = v
	LightSvc.GlobalShadows = v
end)

trackConn(LightSvc:GetPropertyChangedSignal("TimeOfDay"):Connect(function()
	if not ScriptActive then return end
	if Flags.Day then
		LightSvc.TimeOfDay = "12:00:00"
	elseif Flags.Night then
		LightSvc.TimeOfDay = "00:00:00"
	end
end))

trackConn(LightSvc:GetPropertyChangedSignal("FogEnd"):Connect(function()
	if not ScriptActive then return end
	if Flags.NoFog then
		LightSvc.FogEnd = 100000
	end
end))

-- Teleport Tab
sec("Teleport", "Map Locations")
lbl("Teleport", "Coordinates sourced from Green Hub legacy release (see Credits).")
for _, loc in ipairs(MapLocations) do
	btn("Teleport", "TP: " .. loc[1], function()
		if getHrp() then
			warpCharacter(loc[2])
			notifyHub("Teleport", "Teleported to " .. loc[1] .. ".", 2)
		end
	end)
end

-- Credits Tab + Unload
local function cleanupAll()
	if not ScriptActive then return end
	ScriptActive = false

	Flags.AutoFarm = false
	Flags.StopAutoFarm = true
	Flags.AutoSell = false
	Flags.ManualCutSession = false
	Flags.Noclip = false
	Flags.InfJump = false
	Flags.Fly = false
	Flags.Day = false
	Flags.Night = false
	Flags.NoFog = false

	disableFlight()

	for part, saved in pairs(CollideBackup) do
		if part.Parent then
			pcall(function() part.CanCollide = saved end)
		end
	end
	CollideBackup = {}

	if LightingBackup then
		pcall(function()
			LightSvc.TimeOfDay = LightingBackup.TimeOfDay
			LightSvc.FogEnd = LightingBackup.FogEnd
			LightSvc.GlobalShadows = LightingBackup.GlobalShadows
		end)
	end

	if SavedHooks.namecall then
		pcall(hookmetamethod, game, "__namecall", SavedHooks.namecall)
		SavedHooks.namecall = nil
	end

	for _, c in pairs(ActiveConns) do
		pcall(function() c:Disconnect() end)
	end
	ActiveConns = {}

	local hum = getHum()
	if hum then
		pcall(function()
			hum.WalkSpeed = 16
			hum.JumpPower = 50
		end)
	end

	rootEnv.BrN_LT2_Cleanup = nil
	notifyHub("BrN Hub | LT2", "Unloaded and restored.", 3)
	task.delay(0.4, function()
		if Rayfield and Rayfield.Destroy then
			pcall(function() Rayfield:Destroy() end)
		end
	end)
end

rootEnv.BrN_LT2_Cleanup = cleanupAll

sec("Credits", "About & Safety")
lbl("Credits", "BrN Hub | Lumber Tycoon 2 v" .. BrN_LT2_Ver)
lbl("Credits", "Discord: discord.gg/q7sQ33AHH2")
btn("Credits", "Unload Hub & Restore", cleanupAll)

sec("Credits", "Special Thanks & Community")
lbl("Credits", "Modded (modded4mz) — Support & force-equip anti-cheat fix.")
lbl("Credits", "Green Hub — Legacy teleport coordinates.")
lbl("Credits", "Juice Hub — Free land & tree-cutting mechanics reference.")
lbl("Credits", "Kron Hub — Sell & chop workflow inspiration.")

warn("[BrN Hub | LT2] Ready v" .. BrN_LT2_Ver)
notifyHub("BrN Hub | LT2", "Loaded v" .. BrN_LT2_Ver .. " | discord.gg/q7sQ33AHH2", 4)
