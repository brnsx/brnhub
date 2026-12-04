-- BrN Hub — Rayfield Edition
-- Pinkie Promise [Horror] Script Hub (Options in English)

--==================================================
-- SERVICES
--==================================================

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

--==================================================
-- LOAD RAYFIELD
--==================================================

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub",
	Icon = 87723169791597,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "Pinkie Promise Bakery Controls",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "BrNHub",
		FileName = "BrNHubConfig"
	},
	Discord = {
		Enabled = false,
		Invite = "",
		RememberJoins = true
	},
	KeySystem = false
})

--==================================================
-- SETTINGS
--==================================================

local MIN_SPEED = 16
local MAX_SPEED = 40

local TARGET_MODEL_NAME = "PinkieCh1_pinkie"
local TELEPORT_PART_NAME = "GateSeal_KickGrate_1"
local GUI_DISPLAY_ORDER = 999999

local PROMPT_SCAN_INTERVAL = 0.35
local PROMPT_COOLDOWN = 1

local COLORS = {
	Background = Color3.fromRGB(250, 245, 255),
	Panel = Color3.fromRGB(255, 250, 255),
	Pink = Color3.fromRGB(255, 195, 225),
	DarkPink = Color3.fromRGB(255, 125, 190),
	Lavender = Color3.fromRGB(220, 205, 255),
	Mint = Color3.fromRGB(210, 245, 225),
	Text = Color3.fromRGB(255, 155, 205),
	Muted = Color3.fromRGB(255, 175, 215),
	White = Color3.fromRGB(255, 255, 255),
	Cyan = Color3.fromRGB(190, 240, 255),
	DarkCyan = Color3.fromRGB(35, 165, 200)
}

--==================================================
-- STATES
--==================================================

local speed = 16
local speedLoopEnabled = true
local noclip = false
local cameraEnabled = false
local firstPerson = false
local highlightsEnabled = false
local jumpEnabled = false
local fullbrightEnabled = false
local daytimeEnabled = false
local autoPromptsEnabled = false
local autoBeatLasersEnabled = false
local autoBeatLasersPlatform = nil
local fuseESPEnabled = false
local fuseHighlights = {}
local fuseESPCheckTimer = 0
local autoFuseRunning = false

-- DANGER WARNINGS
local dangerWarningsEnabled = false
local DANGER_RADIUS = 30
local dangerVisible = false
local dangerCheckTimer = 0
local dangerRimTween
local dangerTextTween

local destroyed = false
local savedClockTime
local savedCollisions = {}
local pinkieHighlight
local pinkieNameTag
local highlightedModel

local originalJumpPower
local originalUseJumpPower
local originalLighting

local workerHighlights = {}
local workerBillboards = {}
local workerFolder

local connections = {}
local promptScanTimer = 0
local promptCooldowns = setmetatable({}, { __mode = "k" })
local promptScanInProgress = setmetatable({}, { __mode = "k" })
local blacklistedPrompts = {}

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(connections, connection)
	return connection
end

local function notify(title, content, duration)
	pcall(function()
		Rayfield:Notify({
			Title = title or "BrN Hub",
			Content = content or "",
			Duration = duration or 3
		})
	end)
end

--==================================================
-- OVERLAY HOST (MORPH / SPAWNER / DANGER)
--==================================================

local CoreGui = game:GetService("CoreGui")

local function getOverlayParent()
	if typeof(gethui) == "function" then
		local ok, hiddenUI = pcall(gethui)
		if ok and hiddenUI then
			return hiddenUI
		end
	end
	local okCore, core = pcall(function()
		return CoreGui
	end)
	if okCore and core then
		return core
	end
	return playerGui
end

local overlayGui = Instance.new("ScreenGui")
overlayGui.Name = "BrNHubOverlay"
overlayGui.ResetOnSpawn = false
overlayGui.DisplayOrder = GUI_DISPLAY_ORDER
overlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
overlayGui.IgnoreGuiInset = true
overlayGui.Enabled = true

pcall(function()
	overlayGui.Parent = getOverlayParent()
end)
if not overlayGui.Parent then
	overlayGui.Parent = playerGui
end

local function round(object, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 12)
	corner.Parent = object
end

local function outline(object, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or COLORS.Lavender
	stroke.Thickness = thickness or 1.5
	stroke.Parent = object
end

local function makeLabel(parent, text, size, position, fontSize, color, font)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.Text = text
	label.TextColor3 = color or COLORS.Text
	label.TextStrokeColor3 = COLORS.White
	label.TextStrokeTransparency = 0
	label.TextSize = fontSize or 14
	label.Font = font or Enum.Font.FredokaOne
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.ZIndex = parent:IsA("GuiObject") and parent.ZIndex + 2 or 6
	label.Parent = parent
	return label
end

local function makeButton(parent, text, position, size, color)
	local button = Instance.new("TextButton")
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = color or COLORS.Pink
	button.BackgroundTransparency = 0
	button.Text = text
	button.TextColor3 = COLORS.DarkPink
	button.TextStrokeColor3 = COLORS.White
	button.TextStrokeTransparency = 0
	button.TextSize = 14
	button.Font = Enum.Font.FredokaOne
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.TextWrapped = true
	button.ZIndex = parent:IsA("GuiObject") and parent.ZIndex + 2 or 6
	button.Parent = parent
	round(button, 12)
	outline(button, COLORS.White, 1)
	return button
end

local function makeDraggable(frame, handle)
	local dragging = false
	local dragStart
	local startPosition

	connect(handle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPosition = frame.Position
		end
	end)

	connect(UIS.InputChanged, function(input)
		if dragging and (
			input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		) then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(
				startPosition.X.Scale,
				startPosition.X.Offset + delta.X,
				startPosition.Y.Scale,
				startPosition.Y.Offset + delta.Y
			)
		end
	end)

	connect(UIS.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

--==================================================
-- CLIENT PINKIE SPAWNER
--==================================================

local spawnerState = {
	window = nil,
	status = nil,
	spawnedPinkies = {},
	animationSyncs = {},
	pinkieEspByModel = {},
	spawnCount = 0
}

do
	local spawnerWindow
	local spawnerStatus

	local function getAnimator(model)
		if not model then return nil end
		local animationHost = model:FindFirstChildWhichIsA("AnimationController", true)
			or model:FindFirstChildWhichIsA("Humanoid", true)
		if not animationHost then return nil end

		local animator = animationHost:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = animationHost
		end
		return animator
	end

	local function registerCloneAnimationSync(originalModel, cloneModel)
		local originalAnimator = getAnimator(originalModel)
		local cloneAnimator = getAnimator(cloneModel)
		if not originalAnimator or not cloneAnimator then return end

		local originalRoot = originalModel:FindFirstChild("HumanoidRootPart", true)
			or originalModel.PrimaryPart
			or originalModel:FindFirstChildWhichIsA("BasePart", true)
		local cloneRoot = cloneModel:FindFirstChild("HumanoidRootPart", true)
			or cloneModel.PrimaryPart
			or cloneModel:FindFirstChildWhichIsA("BasePart", true)
		local offset = originalModel:GetPivot():ToObjectSpace(cloneModel:GetPivot())

		local function relativePath(item, root)
			local names = {}
			while item and item ~= root do
				table.insert(names, 1, item.Name .. "#" .. item.ClassName)
				item = item.Parent
			end
			return table.concat(names, "/")
		end

		local cloneRigObjects = {}
		for _, item in ipairs(cloneModel:GetDescendants()) do
			if item:IsA("Motor6D") or item:IsA("Bone") then
				cloneRigObjects[relativePath(item, cloneModel)] = item
			end
		end

		local rigPairs = {}
		for _, item in ipairs(originalModel:GetDescendants()) do
			if item:IsA("Motor6D") or item:IsA("Bone") then
				local match = cloneRigObjects[relativePath(item, originalModel)]
				if match and match.ClassName == item.ClassName then
					table.insert(rigPairs, { item, match })
				end
			end
		end

		spawnerState.animationSyncs[cloneModel] = {
			originalModel = originalModel,
			cloneModel = cloneModel,
			originalAnimator = originalAnimator,
			cloneAnimator = cloneAnimator,
			originalRoot = originalRoot,
			cloneRoot = cloneRoot,
			rootOffset = offset,
			rigPairs = rigPairs,
			tracks = {}
		}
	end

	local function syncCloneAnimations()
		for cloneModel, syncData in pairs(spawnerState.animationSyncs) do
			if not cloneModel.Parent
			or not syncData.originalAnimator.Parent
			or not syncData.cloneAnimator.Parent then
				spawnerState.animationSyncs[cloneModel] = nil
			else
				if syncData.originalModel and syncData.cloneModel
					and syncData.originalModel.Parent and syncData.cloneModel.Parent then
					pcall(function()
						syncData.cloneModel:PivotTo(syncData.originalModel:GetPivot() * syncData.rootOffset)
					end)
				end

				for _, pair in ipairs(syncData.rigPairs or {}) do
					local sourceJoint, cloneJoint = pair[1], pair[2]
					if sourceJoint.Parent and cloneJoint.Parent then
						pcall(function() cloneJoint.Transform = sourceJoint.Transform end)
					end
				end

				local activeOriginalTracks = {}
				local ok, playingTracks = pcall(function()
					return syncData.originalAnimator:GetPlayingAnimationTracks()
				end)

				if ok then
					for _, originalTrack in ipairs(playingTracks) do
						local animation = originalTrack.Animation
						if animation then
							activeOriginalTracks[originalTrack] = true
							local cloneTrack = syncData.tracks[originalTrack]

							if not cloneTrack then
								local loaded, newTrack = pcall(function()
									return syncData.cloneAnimator:LoadAnimation(animation)
								end)

								if loaded and newTrack then
									cloneTrack = newTrack
									cloneTrack.Looped = originalTrack.Looped
									cloneTrack.Priority = originalTrack.Priority
									syncData.tracks[originalTrack] = cloneTrack

									pcall(function()
										cloneTrack:Play(0, originalTrack.WeightCurrent, originalTrack.Speed)
										cloneTrack.TimePosition = originalTrack.TimePosition
									end)
								end
							else
								pcall(function()
									if not cloneTrack.IsPlaying then
										cloneTrack:Play(0, originalTrack.WeightCurrent, originalTrack.Speed)
									end
									cloneTrack.Looped = originalTrack.Looped
									cloneTrack:AdjustSpeed(originalTrack.Speed)
									cloneTrack:AdjustWeight(originalTrack.WeightCurrent, 0)
									cloneTrack.TimePosition = originalTrack.TimePosition
								end)
							end
						end
					end
				end

				for originalTrack, cloneTrack in pairs(syncData.tracks) do
					if not activeOriginalTracks[originalTrack] then
						pcall(function()
							cloneTrack:Stop(0.12)
							cloneTrack:Destroy()
						end)
						syncData.tracks[originalTrack] = nil
					end
				end
			end
		end
	end

	connect(RunService.Heartbeat, function()
		if not destroyed then
			syncCloneAnimations()
		end
	end)

	local function setSpawnerStatus(message, color)
		if spawnerStatus and spawnerStatus.Parent then
			spawnerStatus.Text = message
			spawnerStatus.TextColor3 = color or COLORS.Muted
		end
	end

	local function createSpawnerWindow()
		if spawnerWindow and spawnerWindow.Parent then
			spawnerWindow.Visible = true
			return
		end

		spawnerWindow = Instance.new("Frame")
		spawnerWindow.Name = "SpawnerWindow"
		spawnerWindow.Size = UDim2.fromOffset(340, 225)
		spawnerWindow.Position = UDim2.new(0.5, -170, 0.5, -112)
		spawnerWindow.BackgroundColor3 = COLORS.Background
		spawnerWindow.BorderSizePixel = 0
		spawnerWindow.ZIndex = 100
		spawnerWindow.Parent = overlayGui
		round(spawnerWindow, 18)
		outline(spawnerWindow, COLORS.Lavender, 2)

		local header = Instance.new("Frame")
		header.Size = UDim2.new(1, 0, 0, 48)
		header.BackgroundColor3 = COLORS.Panel
		header.BorderSizePixel = 0
		header.ZIndex = 101
		header.Parent = spawnerWindow
		round(header, 16)

		makeLabel(header, "🎀  SPAWNER", UDim2.new(1, -65, 1, 0), UDim2.fromOffset(15, 0), 20, COLORS.DarkPink).ZIndex = 102

		local closeSpawner = makeButton(header, "×", UDim2.new(1, -39, 0, 9), UDim2.fromOffset(27, 27), COLORS.Pink)
		closeSpawner.ZIndex = 103
		connect(closeSpawner.MouseButton1Click, function()
			if spawnerWindow then
				spawnerWindow.Visible = false
			end
		end)

		makeLabel(spawnerWindow, "Duplicate the Pinkie model on your client.", UDim2.new(1, -28, 0, 34), UDim2.fromOffset(14, 62), 12, COLORS.Muted).ZIndex = 102

		local spawnPinkieButton = makeButton(spawnerWindow, "🎀  PinkieCh1_pinkie", UDim2.fromOffset(14, 105), UDim2.new(1, -28, 0, 48), COLORS.Pink)
		spawnPinkieButton.ZIndex = 103

		spawnerStatus = makeLabel(spawnerWindow, "Ready to spawn!", UDim2.new(1, -28, 0, 40), UDim2.fromOffset(14, 165), 11, COLORS.Muted)
		spawnerStatus.TextXAlignment = Enum.TextXAlignment.Center
		spawnerStatus.ZIndex = 102

		makeDraggable(spawnerWindow, header)

		connect(spawnPinkieButton.MouseButton1Click, function()
			if destroyed then return end

			local original = workspace:FindFirstChild(TARGET_MODEL_NAME, true)
			if original and not original:IsA("Model") then
				original = nil
			end

			if not original then
				for _, candidate in ipairs(workspace:GetDescendants()) do
					if candidate.Name == TARGET_MODEL_NAME and candidate:IsA("Model") then
						original = candidate
						break
					end
				end
			end

			if not original then
				setSpawnerStatus("Pinkie model isn't loaded in Workspace yet. Try again after she appears.", COLORS.DarkPink)
				return
			end

			local originalArchivable = {}
			local function setArchivableForClone(instance)
				originalArchivable[instance] = instance.Archivable
				instance.Archivable = true
			end

			local success, result = pcall(function()
				setArchivableForClone(original)
				for _, descendant in ipairs(original:GetDescendants()) do
					setArchivableForClone(descendant)
				end
				local copy = original:Clone()
				for instance, wasArchivable in pairs(originalArchivable) do
					if instance and instance.Parent then
						instance.Archivable = wasArchivable
					end
				end
				return copy
			end)

			if not success or not result then
				for instance, wasArchivable in pairs(originalArchivable) do
					if instance and instance.Parent then
						pcall(function() instance.Archivable = wasArchivable end)
					end
				end
				setSpawnerStatus("Pinkie couldn't be cloned. Check Output.", COLORS.DarkPink)
				return
			end

			spawnerState.spawnCount += 1
			result.Name = TARGET_MODEL_NAME .. "_ClientCopy_" .. spawnerState.spawnCount
			result.Parent = workspace

			local offset = CFrame.new(5 * spawnerState.spawnCount, 0, 0)
			local positioned = pcall(function()
				result:PivotTo(original:GetPivot() * offset)
			end)

			if not positioned then
				result:Destroy()
				setSpawnerStatus("Couldn't position the Pinkie copy.", COLORS.DarkPink)
				return
			end

			table.insert(spawnerState.spawnedPinkies, result)
			registerCloneAnimationSync(original, result)
			setSpawnerStatus("Pinkie copied with her rig physics + live animations! Client-side only ♡", COLORS.DarkCyan)
		end)
	end

	spawnerState.open = createSpawnerWindow
end

--==================================================
-- CLIENT-SIDE MORPH MENU
--==================================================

local morphUiApi = {}
local morphCleanup = function() end

do
	local morphWindow
	local morphStatus
	local morphList
	local activeMorph
	local activeCharacter
	local originalPartTransparency = {}
	local activeWeld
	local activeMorphSource
	local activeMorphName
	local morphWatchConnection
	local activeIdleTrack
	local activeWalkTrack
	local morphAnimationConnection
	local morphBusy = false

	local function setMorphStatus(message, color)
		if morphStatus and morphStatus.Parent then
			morphStatus.Text = message
			morphStatus.TextColor3 = color or COLORS.Muted
		end
	end

	local function stopMorphAnimations()
		if morphAnimationConnection then
			morphAnimationConnection:Disconnect()
			morphAnimationConnection = nil
		end
		if activeIdleTrack then
			pcall(function() activeIdleTrack:Stop(0.15) end)
			pcall(function() activeIdleTrack:Destroy() end)
		end
		if activeWalkTrack then
			pcall(function() activeWalkTrack:Stop(0.15) end)
			pcall(function() activeWalkTrack:Destroy() end)
		end
		activeIdleTrack = nil
		activeWalkTrack = nil
	end

	local function restoreOriginalCharacter()
		stopMorphAnimations()
		if morphWatchConnection then
			morphWatchConnection:Disconnect()
			morphWatchConnection = nil
		end
		if activeWeld then
			activeWeld:Destroy()
			activeWeld = nil
		end
		if activeMorph and activeMorph.Parent then
			pcall(function() activeMorph:Destroy() end)
		end
		activeMorph = nil
		activeWeld = nil

		local characterToRestore = activeCharacter
		if characterToRestore and characterToRestore.Parent then
			for _, item in ipairs(characterToRestore:GetDescendants()) do
				if item:IsA("BasePart") then
					local oldTransparency = originalPartTransparency[item]
					pcall(function()
						item.LocalTransparencyModifier = oldTransparency ~= nil and oldTransparency or 0
					end)
				end
			end
		end
		for part, oldTransparency in pairs(originalPartTransparency) do
			if part and part.Parent then
				pcall(function() part.LocalTransparencyModifier = oldTransparency end)
			end
		end
		table.clear(originalPartTransparency)
		activeCharacter = nil
	end

	local function findMorphFolder(folderName)
		local folder = workspace:FindFirstChild(folderName, true)
		if folder and (folder:IsA("Folder") or folder:IsA("Model")) then
			return folder
		end
		return nil
	end

	local function collectTopLevelModels(folder)
		local models = {}
		if not folder then return models end
		for _, item in ipairs(folder:GetDescendants()) do
			if item:IsA("Model") then
				local nestedInsideAnotherModel = false
				local ancestor = item.Parent
				while ancestor and ancestor ~= folder do
					if ancestor:IsA("Model") then
						nestedInsideAnotherModel = true
						break
					end
					ancestor = ancestor.Parent
				end
				if not nestedInsideAnotherModel then
					table.insert(models, item)
				end
			end
		end
		table.sort(models, function(a, b)
			return a:GetFullName():lower() < b:GetFullName():lower()
		end)
		return models
	end

	local function findPinkieMorph()
		for _, candidate in ipairs(workspace:GetDescendants()) do
			if candidate.Name == TARGET_MODEL_NAME and candidate:IsA("Model") then
				return candidate
			end
		end
		return nil
	end

	local function getModelRoot(model)
		return model:FindFirstChild("HumanoidRootPart", true)
			or model.PrimaryPart
			or model:FindFirstChildWhichIsA("BasePart", true)
	end

	local function cloneMorphSource(source)
		local previous = {}
		local ok, result = pcall(function()
			previous[source] = source.Archivable
			source.Archivable = true
			for _, item in ipairs(source:GetDescendants()) do
				previous[item] = item.Archivable
				item.Archivable = true
			end
			local copy = source:Clone()
			for item, oldValue in pairs(previous) do
				if item and item.Parent then
					item.Archivable = oldValue
				end
			end
			return copy
		end)

		if not ok then
			for item, oldValue in pairs(previous) do
				if item and item.Parent then
					pcall(function() item.Archivable = oldValue end)
				end
			end
			return nil, result
		end
		return result
	end

	local function findMorphAnimation(source, keywords)
		for _, item in ipairs(source:GetDescendants()) do
			if item:IsA("Animation") and item.AnimationId and item.AnimationId ~= "" then
				local names = string.lower(item.Name)
				local ancestor = item.Parent
				while ancestor and ancestor ~= source do
					names ..= " " .. string.lower(ancestor.Name)
					ancestor = ancestor.Parent
				end
				for _, keyword in ipairs(keywords) do
					if string.find(names, keyword, 1, true) then
						return item
					end
				end
			end
		end
		return nil
	end

	local function startMorphAnimations(source, clone, characterHumanoid)
		local morphHumanoid = clone:FindFirstChildWhichIsA("AnimationController", true)
			or clone:FindFirstChildWhichIsA("Humanoid", true)
		if not morphHumanoid then return end

		local animator = morphHumanoid:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = morphHumanoid
		end

		local idleAnimation = findMorphAnimation(source, { "idle", "stand" })
		local walkAnimation = findMorphAnimation(source, { "walk", "run" })

		local function loadTrack(animation, priority)
			if not animation then return nil end
			local copy = Instance.new("Animation")
			copy.Name = animation.Name
			copy.AnimationId = animation.AnimationId
			local ok, track = pcall(function()
				return animator:LoadAnimation(copy)
			end)
			copy:Destroy()
			if not ok then return nil end
			track.Looped = true
			track.Priority = priority
			return track
		end

		activeIdleTrack = loadTrack(idleAnimation, Enum.AnimationPriority.Idle)
		activeWalkTrack = loadTrack(walkAnimation, Enum.AnimationPriority.Movement)

		if activeIdleTrack then
			pcall(function() activeIdleTrack:Play(0.2) end)
		end

		if characterHumanoid and activeWalkTrack then
			local animationTick = 0
			morphAnimationConnection = RunService.RenderStepped:Connect(function(dt)
				if not activeMorph or not activeMorph.Parent or not characterHumanoid.Parent then return end
				animationTick += dt
				if animationTick < 0.05 then return end
				animationTick = 0

				local moving = characterHumanoid.MoveDirection.Magnitude > 0.05
				local characterRoot = characterHumanoid.Parent:FindFirstChild("HumanoidRootPart")
				local horizontalSpeed = 0
				if characterRoot then
					local velocity = characterRoot.AssemblyLinearVelocity
					horizontalSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
				end
				moving = moving or horizontalSpeed > 1

				if moving then
					if activeIdleTrack and activeIdleTrack.IsPlaying then
						activeIdleTrack:Stop(0.12)
					end
					if not activeWalkTrack.IsPlaying then
						activeWalkTrack:Play(0.12)
					end
					activeWalkTrack:AdjustSpeed(math.clamp(math.max(horizontalSpeed, 4) / 8, 0.65, 1.6))
				else
					if activeWalkTrack.IsPlaying then
						activeWalkTrack:Stop(0.12)
					end
					if activeIdleTrack and not activeIdleTrack.IsPlaying then
						activeIdleTrack:Play(0.18)
					end
				end
			end)
		end
	end

	local function applyMorph(source, modelName)
		if morphBusy or destroyed then return end
		morphBusy = true

		local character = player.Character
		local characterRoot = character and (character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart)
		local characterHumanoid = character and character:FindFirstChildOfClass("Humanoid")

		if not character or not characterRoot or not characterHumanoid then
			setMorphStatus("Your character isn't ready yet. Try again!", COLORS.DarkPink)
			morphBusy = false
			return
		end

		if not source or not source.Parent then
			setMorphStatus("That model is no longer available. Press Refresh!", COLORS.DarkPink)
			morphBusy = false
			return
		end

		if source == character or source:IsDescendantOf(character) then
			setMorphStatus("That model is already your character!", COLORS.DarkPink)
			morphBusy = false
			return
		end

		local clone, cloneError = cloneMorphSource(source)
		if not clone then
			setMorphStatus("Couldn't clone that model. Check Output.", COLORS.DarkPink)
			morphBusy = false
			return
		end

		local morphRoot = getModelRoot(clone)
		if not morphRoot then
			clone:Destroy()
			setMorphStatus("That model has no usable BasePart/root.", COLORS.DarkPink)
			morphBusy = false
			return
		end

		restoreOriginalCharacter()
		clone.Name = "BrNHubClientMorph"
		clone.Parent = workspace

		local positioned = pcall(function()
			clone:PivotTo(characterRoot.CFrame)
			local morphBottomY = math.huge
			for _, item in ipairs(clone:GetDescendants()) do
				if item:IsA("BasePart")
					and item.Transparency < 1
					and item.LocalTransparencyModifier < 1
					and item.Size.Magnitude > 0.05 then
					local halfHeight =
						math.abs(item.CFrame.RightVector.Y) * item.Size.X * 0.5
						+ math.abs(item.CFrame.UpVector.Y) * item.Size.Y * 0.5
						+ math.abs(item.CFrame.LookVector.Y) * item.Size.Z * 0.5
					morphBottomY = math.min(morphBottomY, item.Position.Y - halfHeight)
				end
			end
			if morphBottomY == math.huge then
				error("Morph has no visible BaseParts to align")
			end

			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = { character, clone }
			rayParams.IgnoreWater = true
			local rayOrigin = characterRoot.Position + Vector3.new(0, 2.5, 0)
			local floorHit = workspace:Raycast(rayOrigin, Vector3.new(0, -18, 0), rayParams)

			local groundY
			if floorHit then
				groundY = floorHit.Position.Y
			else
				groundY = characterRoot.Position.Y - characterHumanoid.HipHeight - (characterRoot.Size.Y * 0.5)
			end

			local verticalOffset = (groundY + 0.04) - morphBottomY
			clone:PivotTo(clone:GetPivot() + Vector3.new(0, verticalOffset, 0))
		end)

		if not positioned then
			clone:Destroy()
			setMorphStatus("Couldn't position that morph.", COLORS.DarkPink)
			morphBusy = false
			return
		end

		for _, item in ipairs(clone:GetDescendants()) do
			if item:IsA("BasePart") then
				item.CanCollide = false
				item.CanTouch = false
				item.CanQuery = false
				item.Massless = true
				item.Anchored = false
				item.LocalTransparencyModifier = 0
			elseif item:IsA("Script") or item:IsA("LocalScript") then
				item.Disabled = true
			end
		end

		morphRoot = getModelRoot(clone)
		morphRoot.Anchored = false
		morphRoot.CanCollide = false
		morphRoot.CanTouch = false
		morphRoot.CanQuery = false
		morphRoot.Massless = true

		local visualHumanoid = clone:FindFirstChildWhichIsA("Humanoid", true)
		if visualHumanoid then
			pcall(function()
				visualHumanoid.WalkSpeed = 0
				visualHumanoid.JumpPower = 0
				visualHumanoid.AutoRotate = false
				visualHumanoid.PlatformStand = true
			end)
		end

		local weld = Instance.new("WeldConstraint")
		weld.Name = "BrNHubMorphFollow"
		weld.Part0 = characterRoot
		weld.Part1 = morphRoot
		weld.Parent = morphRoot

		activeCharacter = character
		activeMorph = clone
		for _, item in ipairs(character:GetDescendants()) do
			if item:IsA("BasePart") then
				if originalPartTransparency[item] == nil then
					originalPartTransparency[item] = item.LocalTransparencyModifier
				end
				item.LocalTransparencyModifier = 1
			end
		end

		activeWeld = weld
		activeMorphSource = source
		activeMorphName = modelName
		startMorphAnimations(source, clone, characterHumanoid)

		if morphWatchConnection then morphWatchConnection:Disconnect() end
		local watchdogElapsed = 0
		morphWatchConnection = RunService.Heartbeat:Connect(function(dt)
			if destroyed or not activeMorph or not activeCharacter then return end
			watchdogElapsed += dt
			if watchdogElapsed < 0.35 then return end
			watchdogElapsed = 0

			if player.Character ~= activeCharacter then return end
			for _, item in ipairs(activeCharacter:GetDescendants()) do
				if item:IsA("BasePart") then
					if originalPartTransparency[item] == nil then
						originalPartTransparency[item] = item.LocalTransparencyModifier
					end
					if item.LocalTransparencyModifier ~= 1 then
						item.LocalTransparencyModifier = 1
					end
				end
			end

			if activeMorph.Parent then
				for _, item in ipairs(activeMorph:GetDescendants()) do
					if item:IsA("BasePart") and item.LocalTransparencyModifier ~= 0 then
						item.LocalTransparencyModifier = 0
					end
				end
				if not activeWeld or not activeWeld.Parent then
					local currentRoot = getModelRoot(activeCharacter)
					local morphRootNow = getModelRoot(activeMorph)
					if currentRoot and morphRootNow then
						local replacementWeld = Instance.new("WeldConstraint")
						replacementWeld.Name = "BrNHubMorphFollow"
						replacementWeld.Part0 = currentRoot
						replacementWeld.Part1 = morphRootNow
						replacementWeld.Parent = morphRootNow
						activeWeld = replacementWeld
					end
				end
			end
		end)

		setMorphStatus("Morphed into " .. modelName .. "! Pony animations + normal movement enabled ♡", COLORS.DarkCyan)
		morphBusy = false
	end

	morphUiApi.apply = applyMorph
	morphUiApi.restore = function()
		restoreOriginalCharacter()
		activeMorphSource = nil
		activeMorphName = nil
	end
	morphUiApi.setStatus = setMorphStatus

	local function refreshMorphList()
		if not morphList or not morphList.Parent then return end
		for _, child in ipairs(morphList:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end

		local y = 5
		local workerCount = 0
		local pinkie = findPinkieMorph()

		local function addAt(sourceModel, displayName, color, isPinkie)
			if not sourceModel or not sourceModel:IsA("Model") then return end
			local button = makeButton(
				morphList,
				(isPinkie and "🎀  " or "🩵  ") .. displayName,
				UDim2.fromOffset(7, y),
				UDim2.new(1, -14, 0, 37),
				color or COLORS.Pink
			)
			button.ZIndex = 105
			connect(button.MouseButton1Click, function()
				applyMorph(sourceModel, displayName)
			end)
			y += 43
		end

		if pinkie then
			addAt(pinkie, "Pinkie", COLORS.Pink, true)
		else
			setMorphStatus("Pinkie model not found yet.", COLORS.Muted)
		end

		local seenModels = {}
		if pinkie then seenModels[pinkie] = true end

		local workersFolder = findMorphFolder("Workers")
		for _, worker in ipairs(collectTopLevelModels(workersFolder)) do
			if not seenModels[worker] then
				seenModels[worker] = true
				addAt(worker, worker.Name, COLORS.Cyan, false)
				workerCount += 1
			end
		end

		local captiveFolder = findMorphFolder("CellCaptivesLocal")
		local captiveCount = 0
		for _, pony in ipairs(collectTopLevelModels(captiveFolder)) do
			if not seenModels[pony] then
				seenModels[pony] = true
				addAt(pony, pony.Name, COLORS.Lavender, false)
				captiveCount += 1
			end
		end

		morphList.CanvasSize = UDim2.fromOffset(0, y + 5)

		if not pinkie and workerCount == 0 and captiveCount == 0 then
			setMorphStatus("No morph models found. Check the model names/folders, then Refresh.", COLORS.DarkPink)
		elseif workerCount == 0 and captiveCount == 0 then
			setMorphStatus("Pinkie found • No Workers or CellCaptivesLocal models found yet.", COLORS.Muted)
		else
			setMorphStatus(
				"Found " .. (pinkie and "Pinkie, " or "") .. workerCount .. " Worker(s) + " .. captiveCount .. " CellCaptivesLocal model(s)! ♡",
				COLORS.DarkCyan
			)
		end
	end

	local function createMorphWindow()
		if morphWindow and morphWindow.Parent then
			morphWindow.Visible = true
			refreshMorphList()
			return
		end

		morphWindow = Instance.new("Frame")
		morphWindow.Name = "MorphWindow"
		morphWindow.Size = UDim2.fromOffset(360, 390)
		morphWindow.Position = UDim2.new(0.5, -180, 0.5, -195)
		morphWindow.BackgroundColor3 = COLORS.Background
		morphWindow.BorderSizePixel = 0
		morphWindow.ZIndex = 100
		morphWindow.Parent = overlayGui
		round(morphWindow, 18)
		outline(morphWindow, COLORS.Lavender, 2)

		local header = Instance.new("Frame")
		header.Size = UDim2.new(1, 0, 0, 48)
		header.BackgroundColor3 = COLORS.Panel
		header.BorderSizePixel = 0
		header.ZIndex = 101
		header.Parent = morphWindow
		round(header, 16)
		makeLabel(header, "✨  MORPH MENU", UDim2.new(1, -65, 1, 0), UDim2.fromOffset(15, 0), 20, COLORS.DarkPink).ZIndex = 102

		local closeBtn = makeButton(header, "×", UDim2.new(1, -39, 0, 9), UDim2.fromOffset(27, 27), COLORS.Pink)
		closeBtn.ZIndex = 103
		connect(closeBtn.MouseButton1Click, function()
			morphWindow.Visible = false
		end)

		makeLabel(morphWindow, "Pick a model from Pinkie or the Workers folder.", UDim2.new(1, -24, 0, 25), UDim2.fromOffset(12, 56), 11, COLORS.Muted).ZIndex = 102

		morphList = Instance.new("ScrollingFrame")
		morphList.Name = "MorphChoices"
		morphList.Size = UDim2.new(1, -20, 1, -150)
		morphList.Position = UDim2.fromOffset(10, 86)
		morphList.BackgroundColor3 = COLORS.Panel
		morphList.BorderSizePixel = 0
		morphList.ScrollBarThickness = 4
		morphList.AutomaticCanvasSize = Enum.AutomaticSize.None
		morphList.CanvasSize = UDim2.fromOffset(0, 100)
		morphList.ZIndex = 102
		morphList.Parent = morphWindow
		round(morphList, 12)

		morphStatus = makeLabel(morphWindow, "Finding morphs...", UDim2.new(1, -20, 0, 24), UDim2.new(0, 10, 1, -59), 10, COLORS.Muted)
		morphStatus.TextXAlignment = Enum.TextXAlignment.Center
		morphStatus.ZIndex = 103

		local resetBtn = makeButton(morphWindow, "♡  RESET MORPH", UDim2.new(0, 10, 1, -34), UDim2.new(0.58, -8, 0, 29), COLORS.Pink)
		resetBtn.ZIndex = 104
		connect(resetBtn.MouseButton1Click, function()
			restoreOriginalCharacter()
			activeMorphSource = nil
			activeMorphName = nil
			setMorphStatus("Your original character is back! ♡", COLORS.DarkCyan)
		end)

		local refreshBtn = makeButton(morphWindow, "↻  REFRESH", UDim2.new(0.58, 3, 1, -34), UDim2.new(0.42, -13, 0, 29), COLORS.Cyan)
		refreshBtn.ZIndex = 104
		connect(refreshBtn.MouseButton1Click, function()
			setMorphStatus("Refreshing morph models...", COLORS.Muted)
			refreshMorphList()
		end)

		makeDraggable(morphWindow, header)
		refreshMorphList()
	end

	morphUiApi.open = createMorphWindow

	connect(player.CharacterAdded, function(newCharacter)
		local sourceToReapply = activeMorphSource
		local nameToReapply = activeMorphName
		if sourceToReapply and sourceToReapply.Parent then
			restoreOriginalCharacter()
			task.spawn(function()
				local readyRoot = newCharacter:WaitForChild("HumanoidRootPart", 10)
				local readyHumanoid = newCharacter:WaitForChild("Humanoid", 10)
				if readyRoot and readyHumanoid and sourceToReapply.Parent and not destroyed then
					task.wait(0.25)
					applyMorph(sourceToReapply, nameToReapply or sourceToReapply.Name)
				end
			end)
		elseif activeCharacter and newCharacter ~= activeCharacter then
			restoreOriginalCharacter()
			activeMorphSource = nil
			activeMorphName = nil
			setMorphStatus("Character respawned — morph reset.", COLORS.Muted)
		end
	end)

	morphCleanup = function()
		restoreOriginalCharacter()
		activeMorphSource = nil
		activeMorphName = nil
		if morphWindow and morphWindow.Parent then morphWindow:Destroy() end
	end
end

--==================================================
-- CORE FEATURE FUNCTIONS
--==================================================

local function setSpeed(value)
	speed = math.clamp(math.round(value), MIN_SPEED, MAX_SPEED)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = speed
	end
end

local function setSpeedLoop(enabled)
	speedLoopEnabled = enabled
	if enabled then
		setSpeed(speed)
	end
end

local function applyCamera(enabled)
	cameraEnabled = enabled
	if not enabled then
		firstPerson = false
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMinZoomDistance = 5
		player.CameraMaxZoomDistance = 12
		UIS.MouseBehavior = Enum.MouseBehavior.Default
		UIS.MouseIconEnabled = true
	end
end

connect(UIS.InputBegan, function(input, processed)
	if processed or not cameraEnabled then return end
	if input.KeyCode == Enum.KeyCode.Q then
		firstPerson = not firstPerson
		if firstPerson then
			player.CameraMode = Enum.CameraMode.LockFirstPerson
			UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
			UIS.MouseIconEnabled = false
		else
			player.CameraMode = Enum.CameraMode.Classic
			player.CameraMinZoomDistance = 5
			player.CameraMaxZoomDistance = 12
			UIS.MouseBehavior = Enum.MouseBehavior.Default
			UIS.MouseIconEnabled = true
		end
	end
end)

local function restoreCollisions()
	for part, original in pairs(savedCollisions) do
		if part and part.Parent then
			part.CanCollide = original
		end
	end
	table.clear(savedCollisions)
end

local function applyNoclip()
	local character = player.Character
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			if savedCollisions[part] == nil then
				savedCollisions[part] = part.CanCollide
			end
			part.CanCollide = false
		end
	end
end

local function setNoclip(enabled)
	noclip = enabled
	if enabled then
		applyNoclip()
	else
		restoreCollisions()
	end
end

local function enableJump()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	if originalJumpPower == nil then
		originalJumpPower = humanoid.JumpPower
		originalUseJumpPower = humanoid.UseJumpPower
	end
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 30
end

local function disableJump()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if originalJumpPower ~= nil then humanoid.JumpPower = originalJumpPower end
		if originalUseJumpPower ~= nil then humanoid.UseJumpPower = originalUseJumpPower end
	end
	originalJumpPower = nil
	originalUseJumpPower = nil
end

local function setJump(enabled)
	jumpEnabled = enabled
	if enabled then
		enableJump()
	else
		disableJump()
	end
end

-- PINKIE ESP
local function findPinkie()
	local model = workspace:FindFirstChild(TARGET_MODEL_NAME, true)
	if model and model:IsA("Model") then
		return model
	end
end

local function isPinkieModel(model)
	return model
		and model:IsA("Model")
		and (
			model.Name == TARGET_MODEL_NAME
			or string.sub(model.Name, 1, #TARGET_MODEL_NAME + 12) == TARGET_MODEL_NAME .. "_ClientCopy_"
		)
end

local function getAllPinkieModels()
	local found = {}
	for _, object in ipairs(workspace:GetDescendants()) do
		if isPinkieModel(object) then
			table.insert(found, object)
		end
	end
	return found
end

local function removePinkieModelESP(model)
	local entry = spawnerState.pinkieEspByModel[model]
	if not entry then return end
	if entry.highlight then entry.highlight:Destroy() end
	if entry.billboard then entry.billboard:Destroy() end
	spawnerState.pinkieEspByModel[model] = nil
end

local function removePinkieHighlight()
	for model in pairs(spawnerState.pinkieEspByModel) do
		removePinkieModelESP(model)
	end
	pinkieHighlight = nil
	pinkieNameTag = nil
	highlightedModel = nil
end

local function addPinkieModelESP(model)
	if not isPinkieModel(model) or not model.Parent then return false end
	local adorneePart = model:FindFirstChild("Head", true)
		or model.PrimaryPart
		or model:FindFirstChildWhichIsA("BasePart", true)
	if not adorneePart then return false end

	local entry = spawnerState.pinkieEspByModel[model]
	if entry and entry.highlight and entry.highlight.Parent and entry.billboard and entry.billboard.Parent then
		return true
	end
	if entry then removePinkieModelESP(model) end

	local highlight = Instance.new("Highlight")
	highlight.Name = "PinkieHighlight"
	highlight.Adornee = model
	highlight.FillColor = Color3.fromRGB(255, 170, 205)
	highlight.OutlineColor = Color3.fromRGB(255, 230, 245)
	highlight.FillTransparency = 0.35
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = workspace

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PinkieNameTag"
	billboard.Adornee = adorneePart
	billboard.Size = UDim2.fromOffset(230, 42)
	billboard.StudsOffset = Vector3.new(0, 3, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 1000
	billboard.Parent = playerGui

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 1, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = model.Name == TARGET_MODEL_NAME
		and ("🍓 " .. TARGET_MODEL_NAME .. " 🍓")
		or ("🎀 " .. TARGET_MODEL_NAME .. " CLONE 🎀")
	nameLabel.TextColor3 = Color3.fromRGB(255, 135, 195)
	nameLabel.TextStrokeColor3 = COLORS.White
	nameLabel.TextStrokeTransparency = 0
	nameLabel.TextSize = 19
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.Parent = billboard

	spawnerState.pinkieEspByModel[model] = { highlight = highlight, billboard = billboard }
	if model.Name == TARGET_MODEL_NAME then
		pinkieHighlight = highlight
		pinkieNameTag = billboard
		highlightedModel = model
	end
	return true
end

local function addPinkieHighlight()
	local models = getAllPinkieModels()
	local seen = {}
	for _, model in ipairs(models) do
		seen[model] = true
		addPinkieModelESP(model)
	end
	for model in pairs(spawnerState.pinkieEspByModel) do
		if not seen[model] or not model.Parent then
			removePinkieModelESP(model)
		end
	end
	return #models > 0
end

local function setHighlight(enabled)
	highlightsEnabled = enabled
	if enabled then
		addPinkieHighlight()
	else
		removePinkieHighlight()
	end
end

-- WORKER ESP
local function findWorkersFolder()
	local folder = workspace:FindFirstChild("Workers", true)
	if folder and folder:IsA("Folder") then
		return folder
	end
end

local function getWorkerModels()
	workerFolder = findWorkersFolder()
	local models = {}
	if not workerFolder then return models end
	for _, object in ipairs(workerFolder:GetChildren()) do
		if object:IsA("Model") then
			table.insert(models, object)
		end
	end
	table.sort(models, function(a, b)
		return a.Name:lower() < b.Name:lower()
	end)
	return models
end

local function removeWorkerHighlight(model)
	if workerHighlights[model] then
		workerHighlights[model]:Destroy()
		workerHighlights[model] = nil
	end
	if workerBillboards[model] then
		workerBillboards[model]:Destroy()
		workerBillboards[model] = nil
	end
end

local function clearWorkerHighlights()
	for model in pairs(workerHighlights) do
		removeWorkerHighlight(model)
	end
	for model, billboard in pairs(workerBillboards) do
		if billboard then billboard:Destroy() end
		workerBillboards[model] = nil
	end
end

local function toggleWorkerHighlight(model)
	if workerHighlights[model] then
		removeWorkerHighlight(model)
		return
	end
	if not workerFolder or not model:IsDescendantOf(workerFolder) then return end

	local highlight = Instance.new("Highlight")
	highlight.Name = "WorkerESP"
	highlight.Adornee = model
	highlight.FillColor = Color3.fromRGB(90, 225, 255)
	highlight.OutlineColor = Color3.fromRGB(220, 250, 255)
	highlight.FillTransparency = 0.35
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = workspace
	workerHighlights[model] = highlight

	local adorneePart = model:FindFirstChild("Head", true)
		or model.PrimaryPart
		or model:FindFirstChildWhichIsA("BasePart", true)

	if adorneePart then
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "WorkerESPBillboard"
		billboard.Adornee = adorneePart
		billboard.Size = UDim2.fromOffset(190, 35)
		billboard.StudsOffset = Vector3.new(0, 3, 0)
		billboard.AlwaysOnTop = true
		billboard.MaxDistance = 1000
		billboard.Parent = playerGui

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Name = "WorkerName"
		nameLabel.Size = UDim2.fromScale(1, 1)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Text = "🩵 " .. model.Name
		nameLabel.TextColor3 = Color3.fromRGB(90, 225, 255)
		nameLabel.TextStrokeColor3 = COLORS.White
		nameLabel.TextStrokeTransparency = 0
		nameLabel.TextSize = 16
		nameLabel.Font = Enum.Font.FredokaOne
		nameLabel.TextWrapped = true
		nameLabel.Parent = billboard
		workerBillboards[model] = billboard
	end
end

local function selectAllWorkers()
	for _, model in ipairs(getWorkerModels()) do
		if not workerHighlights[model] then
			toggleWorkerHighlight(model)
		end
	end
end

-- FUSE ESP
local function clearFuseHighlights()
	for model, visuals in pairs(fuseHighlights) do
		if visuals then
			if visuals.Highlight then visuals.Highlight:Destroy() end
			if visuals.Billboard then visuals.Billboard:Destroy() end
		end
		fuseHighlights[model] = nil
	end
end

local function refreshFuseESP()
	if not fuseESPEnabled or destroyed then
		clearFuseHighlights()
		return
	end

	local found = {}
	for _, object in ipairs(workspace:GetDescendants()) do
		if object:IsA("Model") and (object.Name == "DkFuse" or object.Name == "FuseBox") then
			found[object] = true
			if not fuseHighlights[object] then
				local highlight = Instance.new("Highlight")
				highlight.Name = "FuseESP"
				highlight.Adornee = object
				highlight.FillColor = object.Name == "FuseBox"
					and Color3.fromRGB(255, 205, 125)
					or Color3.fromRGB(190, 240, 255)
				highlight.OutlineColor = object.Name == "FuseBox"
					and Color3.fromRGB(255, 245, 215)
					or Color3.fromRGB(235, 250, 255)
				highlight.FillTransparency = 0.38
				highlight.OutlineTransparency = 0
				highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				highlight.Parent = workspace

				local billboardPart = object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart", true)
				local billboard
				if billboardPart then
					billboard = Instance.new("BillboardGui")
					billboard.Name = "FuseESPBillboard"
					billboard.Adornee = billboardPart
					billboard.AlwaysOnTop = true
					billboard.Size = UDim2.fromOffset(138, 34)
					billboard.StudsOffset = Vector3.new(0, 3.2, 0)
					billboard.MaxDistance = 1500
					billboard.Parent = playerGui

					local label = Instance.new("TextLabel")
					label.Name = "Label"
					label.BackgroundColor3 = object.Name == "FuseBox"
						and Color3.fromRGB(255, 225, 190)
						or Color3.fromRGB(205, 245, 255)
					label.BackgroundTransparency = 0.12
					label.BorderSizePixel = 0
					label.Size = UDim2.fromScale(1, 1)
					label.Font = Enum.Font.FredokaOne
					label.Text = object.Name == "FuseBox" and "🔌 FUSE BOX" or "⚡ FUSE"
					label.TextColor3 = Color3.fromRGB(75, 65, 85)
					label.TextSize = 17
					label.TextStrokeColor3 = Color3.fromRGB(255, 255, 255)
					label.TextStrokeTransparency = 0.35
					label.Parent = billboard
					round(label, 9)
				end

				fuseHighlights[object] = { Highlight = highlight, Billboard = billboard }
			end
		end
	end

	for model, visuals in pairs(fuseHighlights) do
		if not found[model] or not model.Parent then
			if visuals then
				if visuals.Highlight then visuals.Highlight:Destroy() end
				if visuals.Billboard then visuals.Billboard:Destroy() end
			end
			fuseHighlights[model] = nil
		end
	end
end

local function setFuseESP(enabled)
	fuseESPEnabled = enabled
	if enabled then
		refreshFuseESP()
	else
		clearFuseHighlights()
	end
end

-- DAYTIME + FULLBRIGHT
local function updateClockTime()
	if daytimeEnabled then
		Lighting.ClockTime = 12
	elseif fullbrightEnabled then
		Lighting.ClockTime = 14
	elseif savedClockTime ~= nil then
		Lighting.ClockTime = savedClockTime
		savedClockTime = nil
	end
end

local function applyDaytime(enabled)
	if enabled and not daytimeEnabled and not fullbrightEnabled and savedClockTime == nil then
		savedClockTime = Lighting.ClockTime
	end
	daytimeEnabled = enabled
	updateClockTime()
end

local function applyFullbright(enabled)
	if enabled and not fullbrightEnabled then
		if not daytimeEnabled and savedClockTime == nil then
			savedClockTime = Lighting.ClockTime
		end
		if originalLighting == nil then
			originalLighting = {
				Brightness = Lighting.Brightness,
				FogEnd = Lighting.FogEnd,
				GlobalShadows = Lighting.GlobalShadows,
				Ambient = Lighting.Ambient,
				OutdoorAmbient = Lighting.OutdoorAmbient,
				ExposureCompensation = Lighting.ExposureCompensation
			}
		end
		Lighting.Brightness = 3
		Lighting.FogEnd = 100000
		Lighting.GlobalShadows = false
		Lighting.Ambient = COLORS.White
		Lighting.OutdoorAmbient = COLORS.White
		Lighting.ExposureCompensation = 0
	elseif not enabled and fullbrightEnabled then
		if originalLighting then
			Lighting.Brightness = originalLighting.Brightness
			Lighting.FogEnd = originalLighting.FogEnd
			Lighting.GlobalShadows = originalLighting.GlobalShadows
			Lighting.Ambient = originalLighting.Ambient
			Lighting.OutdoorAmbient = originalLighting.OutdoorAmbient
			Lighting.ExposureCompensation = originalLighting.ExposureCompensation
			originalLighting = nil
		end
	end
	fullbrightEnabled = enabled
	updateClockTime()
end

-- GUMMY END SEQUENCE
local teleportRunning = false

local function teleportToPart(partName, offset)
	local targetPart = workspace:FindFirstChild(partName, true)
	if not targetPart or not targetPart:IsA("BasePart") then return false end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	root.CFrame = targetPart.CFrame * CFrame.new(offset or Vector3.zero)
	return true
end

local function gummyEndSequence()
	if teleportRunning or destroyed then return end
	teleportRunning = true

	local success, err = pcall(function()
		local ventNet = ReplicatedStorage:WaitForChild("Ch2VentMouthNet", 10)
		if not ventNet or not ventNet:IsA("RemoteEvent") then
			error("Ch2VentMouthNet RemoteEvent not found!")
		end

		for i = 1, 4 do
			if destroyed then return end
			ventNet:FireServer("open", "LoftVent")
			task.wait(0.15)
			ventNet:FireServer("enter", "LoftVent")
			task.wait(0.15)
		end

		if not teleportToPart("wood_DuctCA0_0", Vector3.zero) then
			error("Wooden duct part not found!")
		end

		task.wait(2)
		if destroyed then return end

		if not teleportToPart(TELEPORT_PART_NAME, Vector3.new(0, 0, 5)) then
			error("Gummy End part not found!")
		end
	end)

	notify(
		success and "Gummy End" or "Gummy End Failed",
		success and "Gummy End reached!" or tostring(err),
		3
	)
	teleportRunning = false
end

-- AUTO COMPLETE BIRDS
local birdsRunning = false

local function runAutoBirds()
	if birdsRunning or destroyed then return end
	birdsRunning = true

	local swoopNet = ReplicatedStorage:FindFirstChild("Ch2SwoopNet")
	if not swoopNet or not swoopNet:IsA("RemoteEvent") then
		notify("Auto Complete Birds", "Ch2SwoopNet RemoteEvent could not be found!", 3)
		birdsRunning = false
		return
	end

	local success, err = pcall(function()
		swoopNet:FireServer("press")
		task.wait(0.15)
		swoopNet:FireServer("cure", 1)
		task.wait(0.15)
		swoopNet:FireServer("press")
		task.wait(0.15)
		swoopNet:FireServer("cure", 2)
	end)

	notify(
		success and "Auto Complete Birds" or "Birds Failed",
		success and "Bird sequence completed!" or tostring(err),
		3
	)
	birdsRunning = false
end

-- AUTO BEAT LASERS
local function removeLasersPlatform()
	if autoBeatLasersPlatform then
		autoBeatLasersPlatform:Destroy()
		autoBeatLasersPlatform = nil
	end
end

local function activateAutoBeatLasers()
	local lasersModel = workspace:FindFirstChild("Lasers", true)
	if not lasersModel or not lasersModel:IsA("Model") then
		notify("Auto Beat Lasers", "Model named 'Lasers' was not found!", 3)
		return false
	end

	local success, result = pcall(function()
		local boundsCFrame, boundsSize = lasersModel:GetBoundingBox()
		local platform = Instance.new("Part")
		platform.Name = "BrNHub_LasersPlatform"
		platform.Size = Vector3.new(
			math.max(boundsSize.X + 12, 18),
			1,
			math.max(boundsSize.Z + 12, 18)
		)
		platform.CFrame = CFrame.new(
			boundsCFrame.Position.X,
			boundsCFrame.Position.Y + (boundsSize.Y / 2) + 0.5,
			boundsCFrame.Position.Z
		)
		platform.Anchored = true
		platform.CanCollide = true
		platform.CanTouch = false
		platform.CanQuery = true
		platform.Material = Enum.Material.SmoothPlastic
		platform.Color = COLORS.Pink
		platform.Transparency = 0.12
		platform.TopSurface = Enum.SurfaceType.Smooth
		platform.BottomSurface = Enum.SurfaceType.Smooth
		platform.Parent = workspace
		autoBeatLasersPlatform = platform

		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid then
			removeLasersPlatform()
			error("Your character is not ready to teleport.")
		end

		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = platform.CFrame * CFrame.new(0, (platform.Size.Y / 2) + 3.5, 0)
	end)

	if not success then
		removeLasersPlatform()
		notify("Auto Beat Lasers", tostring(result), 3)
		return false
	end
	return true
end

local function setAutoBeatLasers(enabled)
	autoBeatLasersEnabled = enabled
	if enabled then
		if not activateAutoBeatLasers() then
			autoBeatLasersEnabled = false
		end
	else
		removeLasersPlatform()
	end
end

-- AUTO FREE
local autoFreeRunning = false

local function runAutoFree()
	if autoFreeRunning or destroyed then return end
	autoFreeRunning = true

	local success, err = pcall(function()
		local vaultPartyNet = ReplicatedStorage:WaitForChild("Ch2VaultPartyNet", 5)
		if not vaultPartyNet or not vaultPartyNet:IsA("RemoteEvent") then
			error("Ch2VaultPartyNet RemoteEvent was not found!")
		end

		for i = 1, 6 do
			if destroyed then break end
			vaultPartyNet:FireServer("lap", { earned = true, n = 6 })
			if i < 6 then task.wait(0.1) end
		end
	end)

	notify(
		success and "Auto Free" or "Auto Free Failed",
		success and "Sent 6 vault party requests!" or tostring(err),
		3
	)
	autoFreeRunning = false
end

-- AUTO DO FUSE
local function getFusePromptPosition(prompt)
	local parent = prompt.Parent
	if not parent then return nil end
	if parent:IsA("Attachment") then return parent.WorldPosition end
	if parent:IsA("BasePart") then return parent.Position end
	if parent:IsA("Model") then
		local part = parent.PrimaryPart or parent:FindFirstChildWhichIsA("BasePart", true)
		return part and part.Position
	end
	local part = parent:FindFirstAncestorWhichIsA("BasePart")
	return part and part.Position
end

local function getFusePrompts(model, requiredName)
	local prompts = {}
	if not model then return prompts end
	for _, object in ipairs(model:GetDescendants()) do
		if object:IsA("ProximityPrompt") and (not requiredName or object.Name == requiredName) then
			table.insert(prompts, object)
		end
	end
	table.sort(prompts, function(a, b)
		return a:GetFullName() < b:GetFullName()
	end)
	return prompts
end

local function teleportToFuseModel(model)
	if not model or not model.Parent then return false end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then return false end

	local targetCFrame
	local ok = pcall(function()
		targetCFrame = model:GetPivot()
	end)
	if not ok or not targetCFrame then
		local part = model:FindFirstChildWhichIsA("BasePart", true)
		if not part then return false end
		targetCFrame = part.CFrame
	end

	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = targetCFrame + Vector3.new(0, 2, 0)
	task.wait(0.45)
	return true
end

local function getFuseModels()
	local ch2 = workspace:FindFirstChild("Ch2")
	local story = ch2 and ch2:FindFirstChild("StoryMLP")
	local act3 = story and story:FindFirstChild("Act3")
	local dark = act3 and act3:FindFirstChild("Dark")
	local fusesFolder = dark and dark:FindFirstChild("Fuses")

	if not fusesFolder then
		error("Could not find Workspace.Ch2.StoryMLP.Act3.Dark.Fuses.")
	end

	local dkFuses = {}
	local fuseBox

	for _, object in ipairs(fusesFolder:GetDescendants()) do
		if object:IsA("Model") and object.Name == "DkFuse" then
			table.insert(dkFuses, object)
		end
	end

	for _, object in ipairs(workspace:GetDescendants()) do
		if object:IsA("Model") and object.Name == "FuseBox" then
			fuseBox = object
			break
		end
	end

	table.sort(dkFuses, function(a, b)
		return a:GetFullName() < b:GetFullName()
	end)

	return fusesFolder, dkFuses, fuseBox
end

local function findDkPromptForFuse(fusesFolder, fuseModel)
	local fusePosition = fuseModel:GetPivot().Position
	local bestPrompt = nil
	local bestDistance = math.huge

	for _, object in ipairs(fusesFolder:GetDescendants()) do
		if object:IsA("ProximityPrompt") and object.Name == "DkPrompt" and object.Parent then
			local promptPosition = getFusePromptPosition(object)
			if promptPosition then
				local distance = (promptPosition - fusePosition).Magnitude
				if distance < bestDistance then
					bestDistance = distance
					bestPrompt = object
				end
			end
		end
	end
	return bestPrompt
end

local function teleportToFusePrompt(prompt)
	if not prompt or not prompt.Parent then return false end
	local position = getFusePromptPosition(prompt)
	if not position then return false end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then return false end

	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = CFrame.new(position + Vector3.new(0, 2, 0))
	task.wait(0.25)
	return true
end

local function activateFusePrompt(prompt)
	if not autoFuseRunning or destroyed or not prompt or not prompt.Parent then
		return false, "Prompt is missing or the sequence was stopped."
	end
	if not teleportToFusePrompt(prompt) then
		return false, "Could not teleport close enough to the prompt."
	end

	local enabledDeadline = os.clock() + 8
	while prompt.Parent and not prompt.Enabled and autoFuseRunning and not destroyed and os.clock() < enabledDeadline do
		task.wait(0.1)
	end
	if not prompt.Parent or not prompt.Enabled then
		return false, "Fuse prompt stayed disabled after teleporting."
	end

	local holdTime = math.max(prompt.HoldDuration, 0)
	local helper = fireproximityprompt
	if type(helper) == "function" then
		local success = pcall(function()
			helper(prompt, holdTime)
		end)
		if success then
			task.wait(math.max(holdTime, 0.15) + 0.35)
			return true
		end
	end

	local began = false
	local success, err = pcall(function()
		prompt:InputHoldBegin()
		began = true
		task.wait(holdTime + 0.2)
	end)
	if began then
		pcall(function() prompt:InputHoldEnd() end)
	end
	if not success then
		return false, tostring(err)
	end

	task.wait(0.75)
	return true
end

local function waitForEnabledFusePrompt(model, timeout)
	local deadline = os.clock() + (timeout or 5)
	repeat
		if not autoFuseRunning or destroyed or not model or not model.Parent then
			return nil
		end
		local prompts = getFusePrompts(model)
		if prompts[1] then
			return prompts[1]
		end
		task.wait(0.15)
	until os.clock() >= deadline
	return nil
end

local function toggleAutoFuse()
	if destroyed then return end
	if autoFuseRunning then
		autoFuseRunning = false
		notify("Auto Do Fuse", "Stopping sequence...", 2)
		return
	end

	autoFuseRunning = true
	notify("Auto Do Fuse", "Starting fuse sequence...", 2)

	task.spawn(function()
		local success, err = pcall(function()
			local fusesFolder, dkFuses, fuseBox = getFuseModels()
			if #dkFuses == 0 then
				error("No DkFuse models were found inside " .. fusesFolder:GetFullName())
			end
			if not fuseBox then
				error("The FuseBox model was not found in Workspace.")
			end

			for _, model in ipairs(dkFuses) do
				if not autoFuseRunning or destroyed then break end
				if model.Parent then
					if not teleportToFuseModel(model) then
						error("Could not teleport to DkFuse: " .. model:GetFullName())
					end
					local prompt = findDkPromptForFuse(fusesFolder, model)
					if not prompt then
						error("No ProximityPrompt named DkPrompt found for " .. model:GetFullName())
					end
					local activated, activationError = activateFusePrompt(prompt)
					if not activated then
						error(tostring(activationError))
					end
				end
			end

			if autoFuseRunning and not destroyed then
				for attempt = 1, 3 do
					if not autoFuseRunning or destroyed then break end
					local fuseBoxPrompt = waitForEnabledFusePrompt(fuseBox, 8)
					if not fuseBoxPrompt then
						error("FuseBox ProximityPrompt did not become enabled for attempt " .. attempt .. "/3.")
					end
					local activated, activationError = activateFusePrompt(fuseBoxPrompt)
					if not activated then
						error(tostring(activationError))
					end
				end
			end
		end)

		autoFuseRunning = false
		if not destroyed then
			notify(
				success and "Auto Do Fuse" or "Auto Do Fuse Failed",
				success and "Fuses complete!" or tostring(err),
				4
			)
		end
	end)
end

-- AUTO COMPLETE PROMPTS + BLACKLIST
local function getPromptWorldPosition(prompt)
	local parent = prompt.Parent
	if not parent then return nil end
	if parent:IsA("Attachment") then return parent.WorldPosition end
	if parent:IsA("BasePart") then return parent.Position end
	if parent:IsA("Model") then
		local part = parent.PrimaryPart or parent:FindFirstChildWhichIsA("BasePart", true)
		return part and part.Position
	end
	local part = parent:FindFirstAncestorWhichIsA("BasePart")
	return part and part.Position
end

local function isPromptBlacklisted(prompt)
	return blacklistedPrompts[prompt] == true
end

local function getAllPrompts()
	local prompts = {}
	for _, object in ipairs(workspace:GetDescendants()) do
		if object:IsA("ProximityPrompt") then
			table.insert(prompts, object)
		end
	end
	table.sort(prompts, function(a, b)
		return a:GetFullName():lower() < b:GetFullName():lower()
	end)
	return prompts
end

local function syncAutoBlacklistDefaults()
	for _, prompt in ipairs(getAllPrompts()) do
		if prompt.Name == "ScarePlushPrompt" or prompt.Name == "HidePrompt" then
			blacklistedPrompts[prompt] = true
		end
	end
end

local function activateAllPrompts()
	if not autoPromptsEnabled or destroyed then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local currentTime = os.clock()
	for _, prompt in ipairs(workspace:GetDescendants()) do
		if not autoPromptsEnabled or destroyed then break end
		if prompt:IsA("ProximityPrompt")
		and prompt.Enabled
		and not isPromptBlacklisted(prompt)
		and not promptScanInProgress[prompt] then
			local position = getPromptWorldPosition(prompt)
			if position then
				local distance = (root.Position - position).Magnitude
				local lastActivated = promptCooldowns[prompt] or 0
				if distance <= prompt.MaxActivationDistance
				and currentTime - lastActivated >= PROMPT_COOLDOWN then
					promptCooldowns[prompt] = currentTime
					promptScanInProgress[prompt] = true
					task.spawn(function()
						if destroyed or not autoPromptsEnabled or not prompt.Parent or isPromptBlacklisted(prompt) then
							promptScanInProgress[prompt] = nil
							return
						end
						pcall(function()
							prompt:InputHoldBegin()
							task.wait(math.max(prompt.HoldDuration, 0))
							if prompt.Parent then
								prompt:InputHoldEnd()
							end
						end)
						promptScanInProgress[prompt] = nil
					end)
				end
			end
		end
	end
end

-- DANGER WARNING OVERLAY
local dangerOverlay = Instance.new("Frame")
dangerOverlay.Name = "PinkieDangerOverlay"
dangerOverlay.Size = UDim2.fromScale(1, 1)
dangerOverlay.BackgroundTransparency = 1
dangerOverlay.BorderSizePixel = 0
dangerOverlay.Active = false
dangerOverlay.ZIndex = 999997
dangerOverlay.Parent = overlayGui

local dangerRim = Instance.new("Frame")
dangerRim.Name = "DangerRim"
dangerRim.Size = UDim2.new(1, -20, 1, -20)
dangerRim.Position = UDim2.fromOffset(10, 10)
dangerRim.BackgroundTransparency = 1
dangerRim.BorderSizePixel = 0
dangerRim.ZIndex = 999998
dangerRim.Parent = dangerOverlay

local dangerStroke = Instance.new("UIStroke")
dangerStroke.Color = Color3.fromRGB(255, 25, 55)
dangerStroke.Thickness = 9
dangerStroke.Transparency = 1
dangerStroke.Parent = dangerRim

local dangerLabel = Instance.new("TextLabel")
dangerLabel.Name = "DangerWarningText"
dangerLabel.Size = UDim2.new(1, -30, 0, 55)
dangerLabel.AnchorPoint = Vector2.new(0.5, 1)
dangerLabel.Position = UDim2.new(0.5, 0, 1, -35)
dangerLabel.BackgroundTransparency = 1
dangerLabel.Text = "⚠ WARNING DANGER DETECTED ⚠"
dangerLabel.TextColor3 = Color3.fromRGB(255, 35, 55)
dangerLabel.TextStrokeColor3 = Color3.fromRGB(70, 0, 0)
dangerLabel.TextStrokeTransparency = 1
dangerLabel.TextTransparency = 1
dangerLabel.TextScaled = true
dangerLabel.Font = Enum.Font.FredokaOne
dangerLabel.ZIndex = 999999
dangerLabel.Parent = dangerOverlay

local function setDangerVisible(visible)
	if dangerVisible == visible then return end
	dangerVisible = visible

	if dangerRimTween then dangerRimTween:Cancel() end
	if dangerTextTween then dangerTextTween:Cancel() end

	local duration = visible and 0.2 or 0.3
	dangerRimTween = TweenService:Create(
		dangerStroke,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = visible and 0.05 or 1 }
	)
	dangerTextTween = TweenService:Create(
		dangerLabel,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			TextTransparency = visible and 0 or 1,
			TextStrokeTransparency = visible and 0.1 or 1
		}
	)
	dangerRimTween:Play()
	dangerTextTween:Play()
end

--==================================================
-- RAYFIELD TABS & CONTROLS
--==================================================

local HomeTab = Window:CreateTab("Home", 4483362458)
local PlayerTab = Window:CreateTab("Player", 4483362458)
local MovementTab = Window:CreateTab("Movement", 4483362458)
local VisualsTab = Window:CreateTab("Visuals", 4483362458)
local GameplayTab = Window:CreateTab("Gameplay", 4483362458)
local TrollsTab = Window:CreateTab("Trolls", 4483362458)
local SettingsTab = Window:CreateTab("Settings", 4483362458)

-- HOME
HomeTab:CreateSection("BrN Hub")
HomeTab:CreateParagraph({
	Title = "Welcome back, " .. player.Name,
	Content = "BrN Hub is ready for Pinkie Promise. Use the sidebar tabs to access movement, visuals, automation, and morph tools."
})

-- PLAYER
PlayerTab:CreateSection("Walk Speed")
local speedSlider = PlayerTab:CreateSlider({
	Name = "Walk Speed",
	Range = { MIN_SPEED, MAX_SPEED },
	Increment = 1,
	Suffix = "Speed",
	CurrentValue = 16,
	Flag = "BrN_WalkSpeed",
	Callback = function(value)
		setSpeed(value)
	end
})

local speedLoopToggle = PlayerTab:CreateToggle({
	Name = "Speed Loop",
	CurrentValue = true,
	Flag = "BrN_SpeedLoop",
	Callback = function(value)
		setSpeedLoop(value)
	end
})

-- MOVEMENT
MovementTab:CreateSection("Character Movement")
local cameraToggle = MovementTab:CreateToggle({
	Name = "Camera Q",
	CurrentValue = false,
	Flag = "BrN_CameraQ",
	Callback = function(value)
		applyCamera(value)
	end
})

local noclipToggle = MovementTab:CreateToggle({
	Name = "Noclip",
	CurrentValue = false,
	Flag = "BrN_Noclip",
	Callback = function(value)
		setNoclip(value)
	end
})

local jumpToggle = MovementTab:CreateToggle({
	Name = "Infinite Jump",
	CurrentValue = false,
	Flag = "BrN_InfiniteJump",
	Callback = function(value)
		setJump(value)
	end
})

-- VISUALS
VisualsTab:CreateSection("ESP & Lighting")
local pinkieEspToggle = VisualsTab:CreateToggle({
	Name = "Pinkie ESP",
	CurrentValue = false,
	Flag = "BrN_PinkieESP",
	Callback = function(value)
		setHighlight(value)
	end
})

local workerDropdownOptions = {}
local workerPathMap = {}

local function buildWorkerOptions()
	table.clear(workerDropdownOptions)
	table.clear(workerPathMap)
	for _, model in ipairs(getWorkerModels()) do
		local fullName = model:GetFullName()
		table.insert(workerDropdownOptions, fullName)
		workerPathMap[fullName] = model
	end
	if #workerDropdownOptions == 0 then
		table.insert(workerDropdownOptions, "None")
	end
	return workerDropdownOptions
end

buildWorkerOptions()

local workerDropdown = VisualsTab:CreateDropdown({
	Name = "Worker ESP",
	Options = workerDropdownOptions,
	CurrentOption = {},
	MultipleOptions = true,
	Flag = "BrN_WorkerESP",
	Callback = function(selected)
		clearWorkerHighlights()
		if type(selected) == "table" then
			for _, item in ipairs(selected) do
				local model = workerPathMap[tostring(item)]
				if model and model.Parent then
					toggleWorkerHighlight(model)
				end
			end
		end
	end
})

VisualsTab:CreateButton({
	Name = "Refresh Workers",
	Callback = function()
		local opts = buildWorkerOptions()
		pcall(function() workerDropdown:Refresh(opts) end)
		notify("Worker ESP", "Refreshed worker models list.", 2)
	end
})

VisualsTab:CreateButton({
	Name = "Select All Workers",
	Callback = function()
		selectAllWorkers()
		notify("Worker ESP", "Highlighted all available workers.", 2)
	end
})

VisualsTab:CreateButton({
	Name = "Clear All Workers",
	Callback = function()
		clearWorkerHighlights()
		notify("Worker ESP", "Cleared all worker highlights.", 2)
	end
})

local fuseEspToggle = VisualsTab:CreateToggle({
	Name = "Fuse ESP",
	CurrentValue = false,
	Flag = "BrN_FuseESP",
	Callback = function(value)
		setFuseESP(value)
	end
})

local daytimeToggle = VisualsTab:CreateToggle({
	Name = "Daytime",
	CurrentValue = false,
	Flag = "BrN_Daytime",
	Callback = function(value)
		applyDaytime(value)
	end
})

local fullbrightToggle = VisualsTab:CreateToggle({
	Name = "Fullbright",
	CurrentValue = false,
	Flag = "BrN_Fullbright",
	Callback = function(value)
		applyFullbright(value)
	end
})

-- GAMEPLAY
GameplayTab:CreateSection("Sequences & Automation")
GameplayTab:CreateButton({
	Name = "Start Gummy End Sequence",
	Callback = function()
		task.spawn(gummyEndSequence)
	end
})

GameplayTab:CreateButton({
	Name = "Auto Complete Birds",
	Callback = function()
		task.spawn(runAutoBirds)
	end
})

local lasersToggle = GameplayTab:CreateToggle({
	Name = "Auto Beat Lasers",
	CurrentValue = false,
	Flag = "BrN_AutoBeatLasers",
	Callback = function(value)
		setAutoBeatLasers(value)
	end
})

GameplayTab:CreateButton({
	Name = "Auto Free (6 Requests)",
	Callback = function()
		task.spawn(runAutoFree)
	end
})

GameplayTab:CreateButton({
	Name = "Auto Do Fuse (Start / Stop)",
	Callback = function()
		toggleAutoFuse()
	end
})

local autoPromptsToggle = GameplayTab:CreateToggle({
	Name = "Auto Complete Prompts",
	CurrentValue = false,
	Flag = "BrN_AutoPrompts",
	Callback = function(value)
		autoPromptsEnabled = value
		promptScanTimer = 0
	end
})

GameplayTab:CreateSection("Prompt Blacklist & Warnings")
syncAutoBlacklistDefaults()

local promptOptions = {}
local promptLookup = {}

local function buildPromptOptions()
	table.clear(promptOptions)
	table.clear(promptLookup)
	syncAutoBlacklistDefaults()
	for _, prompt in ipairs(getAllPrompts()) do
		local fullName = prompt:GetFullName()
		table.insert(promptOptions, fullName)
		promptLookup[fullName] = prompt
	end
	if #promptOptions == 0 then
		table.insert(promptOptions, "None")
	end
	return promptOptions
end

buildPromptOptions()

local promptDropdown = GameplayTab:CreateDropdown({
	Name = "Blacklist Prompt",
	Options = promptOptions,
	CurrentOption = {},
	MultipleOptions = true,
	Flag = "BrN_BlacklistPrompts",
	Callback = function(selected)
		table.clear(blacklistedPrompts)
		syncAutoBlacklistDefaults()
		if type(selected) == "table" then
			for _, path in ipairs(selected) do
				local prompt = promptLookup[tostring(path)]
				if prompt and prompt.Parent then
					blacklistedPrompts[prompt] = true
				end
			end
		end
	end
})

GameplayTab:CreateButton({
	Name = "Refresh Prompts",
	Callback = function()
		local opts = buildPromptOptions()
		pcall(function() promptDropdown:Refresh(opts) end)
		notify("Prompt Blacklist", "Refreshed ProximityPrompts list.", 2)
	end
})

local dangerToggle = GameplayTab:CreateToggle({
	Name = "Danger Warnings",
	CurrentValue = false,
	Flag = "BrN_DangerWarnings",
	Callback = function(value)
		dangerWarningsEnabled = value
		if not value then
			setDangerVisible(false)
		end
	end
})

local dangerRadiusSlider = GameplayTab:CreateSlider({
	Name = "Detection Radius",
	Range = { 5, 150 },
	Increment = 1,
	Suffix = "Studs",
	CurrentValue = 30,
	Flag = "BrN_DangerRadius",
	Callback = function(value)
		DANGER_RADIUS = value
	end
})

-- TROLLS
TrollsTab:CreateSection("Client Morph & Spawner")
TrollsTab:CreateButton({
	Name = "Open Spawner GUI",
	Callback = function()
		if spawnerState.open then
			spawnerState.open()
		end
	end
})

TrollsTab:CreateButton({
	Name = "Open Morph GUI",
	Callback = function()
		if morphUiApi.open then
			morphUiApi.open()
		end
	end
})

-- SETTINGS
SettingsTab:CreateSection("Hub Management")

local function resetAllFeatures()
	setNoclip(false)
	applyCamera(false)
	setJump(false)
	setHighlight(false)
	applyDaytime(false)
	applyFullbright(false)
	setSpeedLoop(false)
	autoPromptsEnabled = false
	autoFuseRunning = false
	setFuseESP(false)
	clearFuseHighlights()
	setAutoBeatLasers(false)
	removeLasersPlatform()
	dangerWarningsEnabled = false
	setDangerVisible(false)
	DANGER_RADIUS = 30

	restoreCollisions()
	removePinkieHighlight()
	clearWorkerHighlights()
	setSpeed(16)

	table.clear(promptCooldowns)
	table.clear(promptScanInProgress)
	table.clear(blacklistedPrompts)
	syncAutoBlacklistDefaults()

	pcall(function() speedSlider:Set(16) end)
	pcall(function() speedLoopToggle:Set(false) end)
	pcall(function() cameraToggle:Set(false) end)
	pcall(function() noclipToggle:Set(false) end)
	pcall(function() jumpToggle:Set(false) end)
	pcall(function() pinkieEspToggle:Set(false) end)
	pcall(function() fuseEspToggle:Set(false) end)
	pcall(function() daytimeToggle:Set(false) end)
	pcall(function() fullbrightToggle:Set(false) end)
	pcall(function() lasersToggle:Set(false) end)
	pcall(function() autoPromptsToggle:Set(false) end)
	pcall(function() dangerToggle:Set(false) end)
	pcall(function() dangerRadiusSlider:Set(30) end)
end

SettingsTab:CreateButton({
	Name = "Reset All Features",
	Callback = function()
		resetAllFeatures()
		notify("BrN Hub", "All features have been reset.", 3)
	end
})

SettingsTab:CreateButton({
	Name = "Destroy GUI",
	Callback = function()
		if destroyed then return end
		destroyed = true

		pcall(morphCleanup)
		pcall(resetAllFeatures)

		for _, connection in ipairs(connections) do
			if connection.Connected then
				pcall(function() connection:Disconnect() end)
			end
		end
		table.clear(connections)

		for cloneModel, syncData in pairs(spawnerState.animationSyncs) do
			for _, cloneTrack in pairs(syncData.tracks) do
				pcall(function()
					cloneTrack:Stop(0)
					cloneTrack:Destroy()
				end)
			end
			spawnerState.animationSyncs[cloneModel] = nil
		end

		for _, spawnedModel in ipairs(spawnerState.spawnedPinkies) do
			if spawnedModel and spawnedModel.Parent then
				pcall(function() spawnedModel:Destroy() end)
			end
		end
		table.clear(spawnerState.spawnedPinkies)

		if overlayGui and overlayGui.Parent then
			pcall(function() overlayGui:Destroy() end)
		end

		pcall(function() Rayfield:Destroy() end)
	end
})

--==================================================
-- LOOP CONNECTIONS & RESPAWN
--==================================================

local highlightCheckTimer = 0

connect(RunService.Stepped, function(_, deltaTime)
	if destroyed then return end

	if fuseESPEnabled then
		fuseESPCheckTimer += deltaTime
		if fuseESPCheckTimer >= 1 then
			fuseESPCheckTimer = 0
			refreshFuseESP()
		end
	end

	dangerCheckTimer += deltaTime
	if dangerCheckTimer >= 0.15 then
		dangerCheckTimer = 0
		local isDanger = false

		if dangerWarningsEnabled then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local pinkieModel = findPinkie()

			if root and pinkieModel and pinkieModel.Parent then
				local ok, pinkiePosition = pcall(function()
					return pinkieModel:GetPivot().Position
				end)
				if ok then
					local distance = (root.Position - pinkiePosition).Magnitude
					isDanger = distance <= DANGER_RADIUS
				end
			end
		end

		setDangerVisible(isDanger)
	end

	if noclip then
		applyNoclip()
	end
end)

connect(RunService.Heartbeat, function(deltaTime)
	if destroyed then return end

	if speedLoopEnabled then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.WalkSpeed ~= speed then
			humanoid.WalkSpeed = speed
		end
	end

	if highlightsEnabled then
		highlightCheckTimer += deltaTime
		if highlightCheckTimer >= 0.5 then
			highlightCheckTimer = 0
			addPinkieHighlight()
		end
	end

	if autoPromptsEnabled then
		promptScanTimer += deltaTime
		if promptScanTimer >= PROMPT_SCAN_INTERVAL then
			promptScanTimer = 0
			activateAllPrompts()
		end
	end
end)

connect(UIS.JumpRequest, function()
	if destroyed or not jumpEnabled then return end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.UseJumpPower = true
		humanoid.JumpPower = 30
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)

connect(player.CharacterAdded, function(character)
	local humanoid = character:WaitForChild("Humanoid")
	if destroyed then return end

	if speedLoopEnabled then
		humanoid.WalkSpeed = speed
	end

	if jumpEnabled then
		originalJumpPower = humanoid.JumpPower
		originalUseJumpPower = humanoid.UseJumpPower
		humanoid.UseJumpPower = true
		humanoid.JumpPower = 30
	end

	if noclip then
		task.wait(0.2)
		if not destroyed and noclip then
			applyNoclip()
		end
	end

	if highlightsEnabled then
		task.wait(0.2)
		if not destroyed and highlightsEnabled then
			addPinkieHighlight()
		end
	end
end)

connect(workspace.DescendantAdded, function(object)
	if object:IsA("ProximityPrompt") then
		if object.Name == "ScarePlushPrompt" or object.Name == "HidePrompt" then
			blacklistedPrompts[object] = true
		end
	end
end)

connect(workspace.DescendantRemoving, function(object)
	if object:IsA("ProximityPrompt") then
		blacklistedPrompts[object] = nil
		promptCooldowns[object] = nil
		promptScanInProgress[object] = nil
	end
end)

setSpeed(16)
syncAutoBlacklistDefaults()
notify("BrN Hub", "Loaded successfully!", 3)
