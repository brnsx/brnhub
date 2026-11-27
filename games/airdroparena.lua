type Disposable = RBXScriptConnection | Instance | thread | (() -> ())
type CleanupBag = {
	items: { Disposable },
	closed: boolean,
	add: (self: CleanupBag, item: Disposable) -> Disposable,
	clean: (self: CleanupBag) -> (),
	guard: (self: CleanupBag, callback: (...any) -> ()) -> (...any) -> (),
}

local AIRDROP_ARENA_PLACE_ID = { 84007344535700, 93091759101123 }
if not table.find(AIRDROP_ARENA_PLACE_ID, game.PlaceId) then
	warn(`This script is for Airdrop Arena ({table.concat(AIRDROP_ARENA_PLACE_ID, ", ")}).`)
	return
end

local function notifyMissingCapabilities()
	local StarterGui = game:GetService("StarterGui")
	task.spawn(function()
		for _ = 1, 10 do
			local sent = pcall(function()
				StarterGui:SetCore("SendNotification", {
					Title = "BrN Hub",
					Text = "Your current executor is missing required capabilities.",
					Duration = 6,
				})
			end)
			if sent then
				return
			end
			task.wait()
		end
	end)
end

local getgenv = getgenv
local hookfunction = hookfunction
local newcclosure = newcclosure
local loadstring = loadstring

local requiredCaps = { getgenv, hookfunction, newcclosure, loadstring }
local capable = true
for index = 1, #requiredCaps do
	if type(requiredCaps[index]) ~= "function" then
		capable = false
		break
	end
end
if not capable then
	notifyMissingCapabilities()
	return
end

local env = getgenv()
if type(env) ~= "table" then
	notifyMissingCapabilities()
	return
end

local function report(message: string)
	warn(message)
end

local previous = rawget(env, "silentAimSession")
if previous ~= nil then
	local unloadPrevious = if type(previous) == "table" then rawget(previous, "unload") else nil
	if
		not (
			type(previous) == "table"
			and rawget(previous, "purpose") == "silent-aim"
			and rawget(previous, "schema") == 1
			and type(unloadPrevious) == "function"
		)
	then
		report("silent aim session key is occupied")
		return
	end
	local unloaded, problem = pcall(unloadPrevious)
	if not unloaded then
		report(`previous session did not unload: {problem}`)
		return
	end
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer

local CONFIG = {
	fieldOfView = 360,
	maxStuds = 1000,
	wallCheck = true,
	aimHead = true,
	showCircle = true,
	snapProjectile = true,
	fireRate = 1,
	toggleKey = Enum.KeyCode.LeftAlt,
	loopWalkSpeed = false,
	walkSpeed = 28,
	hipHeightEnabled = false,
	hipHeight = 2,
	infJump = false,
	miniDotEsp = false,
	miniDotColor = "Red",
}

local DOT_COLORS: { [string]: Color3 } = {
	Red = Color3.fromRGB(255, 60, 60),
	Blue = Color3.fromRGB(65, 145, 255),
	Yellow = Color3.fromRGB(255, 220, 55),
	Green = Color3.fromRGB(65, 235, 115),
}

local TARGETS = {
	scripts = { "Scripts" },
	model = { "Scripts", "Model" },
	manager = { "Scripts", "Manager" },
	util = { "Scripts", "Util" },
	enums = { "Scripts", "Enums" },
}

local session
local preferences = {
	fieldOfView = CONFIG.fieldOfView,
	wallCheck = CONFIG.wallCheck,
	aimHead = CONFIG.aimHead,
	showCircle = CONFIG.showCircle,
	snapProjectile = CONFIG.snapProjectile,
	fireRate = CONFIG.fireRate,
	silentAim = false,
	loopWalkSpeed = CONFIG.loopWalkSpeed,
	walkSpeed = CONFIG.walkSpeed,
	hipHeightEnabled = CONFIG.hipHeightEnabled,
	hipHeight = CONFIG.hipHeight,
	infJump = CONFIG.infJump,
	miniDotEsp = CONFIG.miniDotEsp,
	miniDotColor = CONFIG.miniDotColor,
}

local Bag = {}
local function release(item: Disposable)
	if type(item) == "function" then
		item()
	elseif type(item) == "thread" then
		if item ~= coroutine.running() and coroutine.status(item) ~= "dead" then
			task.cancel(item)
		end
	elseif typeof(item) == "Instance" then
		item:Destroy()
	else
		item:Disconnect()
	end
end

function Bag.add(self: CleanupBag, item: Disposable): Disposable
	if self.closed then
		release(item)
	else
		table.insert(self.items, item)
	end
	return item
end

function Bag.clean(self: CleanupBag)
	self.closed = true
	local items = self.items
	self.items = {}
	for index = #items, 1, -1 do
		xpcall(release, function(problem)
			report(`cleanup: {problem}`)
		end, items[index])
	end
end

function Bag.guard(self: CleanupBag, callback: (...any) -> ()): (...any) -> ()
	return function(...)
		if self.closed or not session.alive then
			return
		end
		callback(...)
	end
end

function Bag.new(): CleanupBag
	return {
		items = {},
		closed = false,
		add = Bag.add,
		clean = Bag.clean,
		guard = Bag.guard,
	}
end

local root = Bag.new()
local originals: { [string]: (...any) -> ...any } = {}
local hooked = {}

local function unload()
	if not session.alive then
		return
	end
	session.alive = false
	session.on = false
	session.aimPosition = nil
	session.aimPart = nil

	for index = #hooked, 1, -1 do
		local record = hooked[index]
		if record.target and record.original then
			pcall(hookfunction, record.target, record.original)
		end
	end
	table.clear(hooked)
	table.clear(originals)

	root:clean()
	if rawequal(rawget(env, "silentAimSession"), session) then
		rawset(env, "silentAimSession", nil)
	end
end

session = {
	purpose = "silent-aim",
	schema = 1,
	alive = true,
	on = false,
	aimPosition = nil,
	aimPart = nil,
	unload = unload,
}
rawset(env, "silentAimSession", session)

local function resolve(parent: Instance, path: { string }, timeout: number): Instance?
	local node = parent
	for _, name in path do
		local child = node:WaitForChild(name, timeout)
		if not child then
			return nil
		end
		node = child
	end
	return node
end

local scriptsFolder = resolve(ReplicatedStorage, TARGETS.scripts, 8)
if not scriptsFolder then
	report("silent aim stopped: ReplicatedStorage.Scripts is missing")
	session.unload()
	return
end

local modelFolder = resolve(ReplicatedStorage, TARGETS.model, 8)
local managerFolder = resolve(ReplicatedStorage, TARGETS.manager, 8)
local utilFolder = resolve(ReplicatedStorage, TARGETS.util, 8)
local enumsFolder = resolve(ReplicatedStorage, TARGETS.enums, 8)
local blasterModule = modelFolder and modelFolder:WaitForChild("Blaster", 8)
local projectileFolder = managerFolder and managerFolder:WaitForChild("ProjectileManager", 8)

if not (modelFolder and managerFolder and utilFolder and enumsFolder and blasterModule and projectileFolder) then
	report("silent aim stopped: blaster modules are missing")
	session.unload()
	return
end

local Blaster = require(blasterModule)
local ExplosiveBlaster = require(blasterModule:WaitForChild("ExplosiveBlaster", 8))
local RicoLaserBlaster = require(blasterModule:WaitForChild("RicoLaserBlaster", 8))
local RocketBlaster = require(blasterModule:WaitForChild("RocketBlaster", 8))
local DaggerBlaster = require(blasterModule:WaitForChild("DaggerBlaster", 8))
local BlasterUtility = require(utilFolder:WaitForChild("BlasterUtility", 8))
local Helper = require(utilFolder:WaitForChild("Helper", 8))
local EntityManager = require(managerFolder:WaitForChild("EntityManager", 8))
local CustomEnum = require(enumsFolder:WaitForChild("CustomEnum", 8))
local ProjectileManager = require(projectileFolder)
local RocketProjectile = require(projectileFolder:WaitForChild("RocketProjectile", 8))

if type(Blaster) ~= "table" or type(Blaster.GetRayResults) ~= "function" then
	report("silent aim stopped: Blaster.GetRayResults is missing")
	session.unload()
	return
end

local BattlefieldHelper = Helper.BattlefieldHelper
local EntityHelper = Helper.EntityHelper
local EntityType = CustomEnum.EntityType
local visibilityParams = RaycastParams.new()
visibilityParams.FilterType = Enum.RaycastFilterType.Exclude
local stickyId = nil

local function isLocalBlaster(blaster): boolean
	return type(blaster) == "table" and type(blaster.IsLocalPlayer) == "function" and blaster:IsLocalPlayer() == true
end

local function aimOrigin(): CFrame?
	local camera = Workspace.CurrentCamera
	local aim = session.aimPosition
	if not camera or typeof(aim) ~= "Vector3" then
		return nil
	end
	return CFrame.lookAt(camera.CFrame.Position, aim)
end

local function fillDirections(origin: CFrame, count: number, range: number): { Vector3 }
	local look = origin.LookVector * range
	local directions = table.create(count)
	for index = 1, count do
		directions[index] = look
	end
	return directions
end

local function redirectBase(blaster, leftMuzzle)
	local origin = aimOrigin()
	if not origin then
		return originals.base(blaster, leftMuzzle)
	end
	blaster:Recoil()
	blaster:PlayFireVFX(nil, leftMuzzle)
	local range = blaster:GetRange()
	local directions = fillDirections(origin, blaster:GetRaysPerShot(), range)
	return origin, directions, BlasterUtility.CastRays(localPlayer, origin.Position, directions, blaster:GetRayRadius())
end

local function redirectExplosive(blaster, leftMuzzle)
	local origin = aimOrigin()
	if not origin then
		return originals.explosive(blaster, leftMuzzle)
	end
	blaster:Recoil()
	blaster:PlayFireVFX(nil, leftMuzzle)
	local range = blaster:GetRange()
	local directions = fillDirections(origin, blaster:GetRaysPerShot(), range)
	local config = blaster.config
	return origin, directions, BlasterUtility.CastExplosiveRays(
		localPlayer,
		origin.Position,
		directions,
		blaster:GetRayRadius(),
		config and config.explosionRadius or 20
	)
end

local function redirectRico(blaster, leftMuzzle)
	local origin = aimOrigin()
	if not origin then
		return originals.rico(blaster, leftMuzzle)
	end
	blaster:Recoil()
	blaster:PlayFireVFX(nil, leftMuzzle)
	local range = blaster:GetRange()
	local directions = fillDirections(origin, blaster:GetRaysPerShot(), range)
	local results = BlasterUtility.CastRays(localPlayer, origin.Position, directions, blaster:GetRayRadius())
	local look = origin.LookVector
	for _, result in results do
		result.segStart = origin.Position
		result.segDirection = look
	end
	return origin, directions, results
end

local function redirectRocket(blaster, leftMuzzle)
	local origin = aimOrigin()
	if not origin then
		return originals.rocket(blaster, leftMuzzle)
	end
	blaster:Recoil()
	blaster:PlayFireVFX(nil, leftMuzzle)
	local range = blaster:GetRange()
	local count = blaster:GetRaysPerShot()
	local directions = fillDirections(origin, count, range)
	local results = table.create(count)
	for index = 1, count do
		results[index] = {
			taggedEntityId = nil,
			distance = range,
		}
	end
	return origin, directions, results
end

local function redirectDagger(blaster, ...)
	local origin = aimOrigin()
	if not origin then
		return originals.dagger(blaster, ...)
	end
	blaster:Recoil()
	local range = blaster:GetRange()
	local directions = fillDirections(origin, 1, range)
	local results = BlasterUtility.CastRays(localPlayer, origin.Position, directions, 0.2, nil, true)
	if not results[1] or not results[1].taggedEntityId then
		results = BlasterUtility.CastRays(localPlayer, origin.Position, directions, blaster:GetRayRadius(), nil, true)
	end
	return origin, directions, results
end

local function wrapShot(kind: string, redirect)
	return function(blaster, ...)
		if not (session.alive and session.on and session.aimPosition and isLocalBlaster(blaster)) then
			return originals[kind](blaster, ...)
		end
		local ok, origin, directions, results = pcall(redirect, blaster, ...)
		if ok then
			return origin, directions, results
		end
		return originals[kind](blaster, ...)
	end
end

local function installHook(target, kind: string, wrapper)
	if type(target) ~= "function" then
		return
	end
	local original
	original = hookfunction(target, newcclosure(function(...)
		return wrapper(...)
	end))
	originals[kind] = original
	table.insert(hooked, {
		target = target,
		original = original,
	})
end

installHook(Blaster.GetRayResults, "base", wrapShot("base", redirectBase))
installHook(ExplosiveBlaster.GetRayResults, "explosive", wrapShot("explosive", redirectExplosive))
installHook(RicoLaserBlaster.GetRayResults, "rico", wrapShot("rico", redirectRico))
installHook(RocketBlaster.GetRayResults, "rocket", wrapShot("rocket", redirectRocket))
installHook(DaggerBlaster.GetRayResults, "dagger", wrapShot("dagger", redirectDagger))

if type(ProjectileManager) == "table" and type(ProjectileManager.CreateProjectile) == "function" then
	installHook(ProjectileManager.CreateProjectile, "createProjectile", function(manager, spawn, ...)
		if
			session.alive
			and session.on
			and preferences.snapProjectile
			and session.aimPosition
			and type(spawn) == "table"
			and spawn.isLocal
		then
			local aim = session.aimPosition
			local start = spawn.startPosition
			if typeof(aim) == "Vector3" and typeof(start) == "Vector3" then
				local offset = aim - start
				if offset.Magnitude > 0 then
					local range = if typeof(spawn.direction) == "Vector3" then spawn.direction.Magnitude else offset.Magnitude
					spawn.direction = offset.Unit * range
					spawn.startPosition = aim - offset.Unit * 2
					spawn.endPosition = aim
				end
			end
		end
		return originals.createProjectile(manager, spawn, ...)
	end)
end

if type(Blaster.GetRateOfFire) == "function" then
	installHook(Blaster.GetRateOfFire, "getRateOfFire", function(blaster, ...)
		local rate = originals.getRateOfFire(blaster, ...)
		if
			not (
				session.alive
				and isLocalBlaster(blaster)
				and preferences.fireRate > 1
				and type(rate) == "number"
				and rate > 0
			)
		then
			return rate
		end
		return rate * preferences.fireRate
	end)
end

if type(RocketProjectile) == "table" and type(RocketProjectile.__SetTrajectory) == "function" then
	installHook(RocketProjectile.__SetTrajectory, "setTrajectory", function(rocket, spawn, ...)
		if
			session.alive
			and session.on
			and preferences.snapProjectile
			and session.aimPosition
			and type(rocket) == "table"
			and rocket.isLocal
			and type(spawn) == "table"
		then
			local aim = session.aimPosition
			local start = spawn.startPosition
			if typeof(aim) == "Vector3" and typeof(start) == "Vector3" then
				local offset = aim - start
				if offset.Magnitude > 0 then
					local range = if typeof(spawn.direction) == "Vector3" then spawn.direction.Magnitude else offset.Magnitude
					spawn.direction = offset.Unit * range
					spawn.startPosition = aim - offset.Unit * 2
					spawn.endPosition = aim
				end
			end
		end
		return originals.setTrajectory(rocket, spawn, ...)
	end)
end

local function aimPart(entity): BasePart?
	if not entity then
		return nil
	end
	if preferences.aimHead then
		local head = entity:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head
		end
	end
	local primary = entity.PrimaryPart
	if primary and primary:IsA("BasePart") then
		return primary
	end
	return nil
end

local function isVisible(camera: Camera, part: BasePart): boolean
	local origin = camera.CFrame.Position
	visibilityParams.FilterDescendantsInstances = { localPlayer.Character, camera }
	local hit = Workspace:Raycast(origin, (part.Position - origin) * 1.05, visibilityParams)
	return hit == nil or hit.Instance:IsDescendantOf(part.Parent)
end

local function screenGap(camera: Camera, part: BasePart, point: Vector2): number?
	if (part.Position - camera.CFrame.Position).Magnitude > CONFIG.maxStuds then
		return nil
	end
	local screen, onScreen = camera:WorldToViewportPoint(part.Position)
	if not onScreen or screen.Z <= 0 then
		return nil
	end
	local gap = (Vector2.new(screen.X, screen.Y) - point).Magnitude
	if gap > preferences.fieldOfView then
		return nil
	end
	if preferences.wallCheck and not isVisible(camera, part) then
		return nil
	end
	return gap
end

local function consider(entityId, camera: Camera, point: Vector2, nearestId, nearestPart: BasePart?, nearestGap: number)
	if entityId == localPlayer.UserId then
		return nearestId, nearestPart, nearestGap
	end
	local entity = EntityManager:GetInstance(entityId)
	if not (entity and BattlefieldHelper.IsFoeFaction(entity) and EntityHelper.IsLife(entity)) then
		return nearestId, nearestPart, nearestGap
	end
	local part = aimPart(entity)
	local gap = part and screenGap(camera, part, point)
	if gap and gap < nearestGap then
		return entityId, part, gap
	end
	return nearestId, nearestPart, nearestGap
end

local function pickTarget()
	local camera = Workspace.CurrentCamera
	if not camera then
		stickyId = nil
		session.aimPosition = nil
		session.aimPart = nil
		return
	end
	local viewport = camera.ViewportSize
	local point = Vector2.new(viewport.X / 2, viewport.Y / 2)
	if stickyId then
		local entity = EntityManager:GetInstance(stickyId)
		local part = entity and aimPart(entity)
		if
			entity
			and BattlefieldHelper.IsFoeFaction(entity)
			and EntityHelper.IsLife(entity)
			and part
			and screenGap(camera, part, point)
		then
			session.aimPart = part
			session.aimPosition = part.Position
			return
		end
		stickyId = nil
	end

	local nearestId = nil
	local nearestPart = nil
	local nearestGap = math.huge
	local players = EntityManager:GetEntityIds(EntityType.player)
	if players then
		for _, entityId in ipairs(players) do
			nearestId, nearestPart, nearestGap = consider(entityId, camera, point, nearestId, nearestPart, nearestGap)
		end
	end
	local monsters = EntityManager:GetEntityIds(EntityType.monster)
	if monsters then
		for _, entityId in ipairs(monsters) do
			nearestId, nearestPart, nearestGap = consider(entityId, camera, point, nearestId, nearestPart, nearestGap)
		end
	end
	stickyId = nearestId
	session.aimPart = nearestPart
	session.aimPosition = if nearestPart then nearestPart.Position else nil
end

-- ==========================================
-- Movement & Mini Dot ESP State
-- ==========================================
local defaultWalkSpeed = 16
local defaultHipHeight = 2

local function getHumanoid(char: Model?): Humanoid?
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function captureDefaults(char: Model?)
	local hum = getHumanoid(char)
	if hum then
		defaultWalkSpeed = hum.WalkSpeed > 0 and hum.WalkSpeed or 16
		defaultHipHeight = hum.HipHeight
	end
end

local function applyMovement()
	local hum = getHumanoid(localPlayer.Character)
	if not hum then
		return
	end
	if preferences.loopWalkSpeed then
		pcall(function()
			hum.WalkSpeed = preferences.walkSpeed
		end)
	end
	if preferences.hipHeightEnabled then
		pcall(function()
			hum.HipHeight = preferences.hipHeight
		end)
	end
end

local function restoreWalkSpeed()
	local hum = getHumanoid(localPlayer.Character)
	if hum then
		pcall(function()
			hum.WalkSpeed = defaultWalkSpeed
		end)
	end
end

local function restoreHipHeight()
	local hum = getHumanoid(localPlayer.Character)
	if hum then
		pcall(function()
			hum.HipHeight = defaultHipHeight
		end)
	end
end

root:add(restoreWalkSpeed)
root:add(restoreHipHeight)

root:add(localPlayer.CharacterAdded:Connect(root:guard(function(newChar: Model)
	task.wait(0.15)
	captureDefaults(newChar)
	applyMovement()
end)))

if localPlayer.Character then
	captureDefaults(localPlayer.Character)
end

root:add(UserInputService.JumpRequest:Connect(root:guard(function()
	if not preferences.infJump then
		return
	end
	local hum = getHumanoid(localPlayer.Character)
	if hum and hum.Health > 0 then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)))

local espGui = Instance.new("ScreenGui")
espGui.Name = "BrNMiniDotEsp"
espGui.ResetOnSpawn = false
espGui.IgnoreGuiInset = true
espGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
espGui.Parent = localPlayer:WaitForChild("PlayerGui")
root:add(espGui)

local miniDots: { [Player]: Frame } = {}

local function getDotColor(): Color3
	return DOT_COLORS[preferences.miniDotColor] or DOT_COLORS.Red
end

local function getOrCreateMiniDot(plr: Player): Frame
	local existing = miniDots[plr]
	if existing and existing.Parent then
		return existing
	end
	local dot = Instance.new("Frame")
	dot.Name = "MiniDot_" .. plr.Name
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromOffset(9, 9)
	dot.BackgroundColor3 = getDotColor()
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.Parent = espGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dot

	miniDots[plr] = dot
	return dot
end

local function removeMiniDot(plr: Player)
	local dot = miniDots[plr]
	if dot then
		dot:Destroy()
		miniDots[plr] = nil
	end
end

local function hideAllMiniDots()
	for _, dot in pairs(miniDots) do
		if dot then
			dot.Visible = false
		end
	end
end

root:add(Players.PlayerRemoving:Connect(root:guard(function(plr: Player)
	removeMiniDot(plr)
end)))

local function updateMiniDotEsp(camera: Camera?)
	if not preferences.miniDotEsp or not camera then
		hideAllMiniDots()
		return
	end
	local color = getDotColor()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer then
			local char = plr.Character
			local hum = getHumanoid(char)
			local rootPart = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
			if char and hum and hum.Health > 0 and rootPart and rootPart:IsA("BasePart") then
				local screenPos, onScreen = camera:WorldToViewportPoint(rootPart.Position)
				local dot = getOrCreateMiniDot(plr)
				dot.BackgroundColor3 = color
				if onScreen and screenPos.Z > 0 then
					dot.Position = UDim2.fromOffset(screenPos.X, screenPos.Y)
					dot.Visible = true
				else
					dot.Visible = false
				end
			else
				local dot = miniDots[plr]
				if dot then
					dot.Visible = false
				end
			end
		end
	end
end

-- ==========================================
-- Drawing FOV Circle & Armed State
-- ==========================================
local fovCircle = nil
do
	local DrawingNew = Drawing and Drawing.new
	if type(DrawingNew) == "function" then
		local created, circle = pcall(DrawingNew, "Circle")
		if created and circle then
			fovCircle = circle
			fovCircle.Thickness = 1
			fovCircle.NumSides = 64
			fovCircle.Filled = false
			fovCircle.Color = Color3.fromRGB(235, 235, 235)
			fovCircle.Transparency = 1
			fovCircle.Visible = false
			root:add(function()
				fovCircle.Visible = false
				fovCircle:Remove()
			end)
		end
	end
end

local function setArmed(on: boolean)
	session.on = on
	if not on then
		stickyId = nil
		session.aimPosition = nil
		session.aimPart = nil
		if fovCircle then
			fovCircle.Visible = false
		end
	end
end

root:add(RunService.RenderStepped:Connect(root:guard(function()
	local camera = Workspace.CurrentCamera
	if session.on then
		pickTarget()
		if fovCircle then
			if camera and preferences.showCircle then
				local viewport = camera.ViewportSize
				fovCircle.Position = Vector2.new(viewport.X / 2, viewport.Y / 2)
				fovCircle.Radius = preferences.fieldOfView
				fovCircle.Visible = true
			else
				fovCircle.Visible = false
			end
		end
	elseif fovCircle then
		fovCircle.Visible = false
	end

	applyMovement()
	updateMiniDotEsp(camera)
end)))

-- ==========================================
-- Rayfield UI: BrN Hub
-- ==========================================
local function startHub(): boolean
	local ok, Rayfield = pcall(function()
		return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
	end)
	if not (ok and type(Rayfield) == "table" and type(Rayfield.CreateWindow) == "function") then
		report("Rayfield UI failed to load")
		return false
	end

	local Window = Rayfield:CreateWindow({
		Name = "BrN Hub",
		LoadingTitle = "BrN Hub",
		LoadingSubtitle = "Airdrop Arena",
		ConfigurationSaving = {
			Enabled = false,
		},
		KeySystem = false,
	})
	if not Window then
		return false
	end

	root:add(function()
		pcall(function()
			Rayfield:Destroy()
		end)
	end)

	local AimTab = Window:CreateTab("Aim & Weapons", 4483345998)
	local PlayerTab = Window:CreateTab("Player", 4483362458)
	local RenderTab = Window:CreateTab("Render", 4483345998)

	AimTab:CreateSection("Targeting")

	AimTab:CreateToggle({
		Name = "Enable Silent Aim",
		CurrentValue = preferences.silentAim,
		Flag = "BrN_SilentAim",
		Callback = function(Value)
			setArmed(Value)
			preferences.silentAim = Value
		end,
	})

	AimTab:CreateSlider({
		Name = "FOV Radius",
		Range = { 40, 700 },
		Increment = 5,
		Suffix = " px",
		CurrentValue = preferences.fieldOfView,
		Flag = "BrN_FOVRadius",
		Callback = function(Value)
			preferences.fieldOfView = Value
		end,
	})

	AimTab:CreateToggle({
		Name = "Visibility Check",
		CurrentValue = preferences.wallCheck,
		Flag = "BrN_WallCheck",
		Callback = function(Value)
			preferences.wallCheck = Value
		end,
	})

	AimTab:CreateToggle({
		Name = "Prioritize Head",
		CurrentValue = preferences.aimHead,
		Flag = "BrN_AimHead",
		Callback = function(Value)
			preferences.aimHead = Value
		end,
	})

	AimTab:CreateToggle({
		Name = "Projectile Magnet",
		CurrentValue = preferences.snapProjectile,
		Flag = "BrN_SnapProj",
		Callback = function(Value)
			preferences.snapProjectile = Value
		end,
	})

	AimTab:CreateSection("Weapon Mods")

	AimTab:CreateSlider({
		Name = "Fire Rate Boost",
		Range = { 1, 20 },
		Increment = 1,
		Suffix = "x",
		CurrentValue = preferences.fireRate,
		Flag = "BrN_FireRate",
		Callback = function(Value)
			preferences.fireRate = Value
		end,
	})

	PlayerTab:CreateSection("Character Movement")

	PlayerTab:CreateToggle({
		Name = "Speed Lock",
		CurrentValue = preferences.loopWalkSpeed,
		Flag = "BrN_SpeedLock",
		Callback = function(Value)
			preferences.loopWalkSpeed = Value
			if Value then
				captureDefaults(localPlayer.Character)
				applyMovement()
			else
				restoreWalkSpeed()
			end
		end,
	})

	PlayerTab:CreateSlider({
		Name = "Move Speed",
		Range = { 16, 150 },
		Increment = 1,
		Suffix = " studs/s",
		CurrentValue = preferences.walkSpeed,
		Flag = "BrN_MoveSpeed",
		Callback = function(Value)
			preferences.walkSpeed = Value
			if preferences.loopWalkSpeed then
				applyMovement()
			end
		end,
	})

	PlayerTab:CreateToggle({
		Name = "Custom Hip Height",
		CurrentValue = preferences.hipHeightEnabled,
		Flag = "BrN_HipHeightToggle",
		Callback = function(Value)
			preferences.hipHeightEnabled = Value
			if Value then
				captureDefaults(localPlayer.Character)
				applyMovement()
			else
				restoreHipHeight()
			end
		end,
	})

	PlayerTab:CreateSlider({
		Name = "Hip Height Offset",
		Range = { 0, 20 },
		Increment = 0.5,
		Suffix = " studs",
		CurrentValue = preferences.hipHeight,
		Flag = "BrN_HipHeightVal",
		Callback = function(Value)
			preferences.hipHeight = Value
			if preferences.hipHeightEnabled then
				applyMovement()
			end
		end,
	})

	PlayerTab:CreateSection("Air Control")

	PlayerTab:CreateToggle({
		Name = "Air Jump",
		CurrentValue = preferences.infJump,
		Flag = "BrN_AirJump",
		Callback = function(Value)
			preferences.infJump = Value
		end,
	})

	RenderTab:CreateSection("Overlays & Markers")

	local circleToggle = RenderTab:CreateToggle({
		Name = "Draw FOV Circle",
		CurrentValue = preferences.showCircle,
		Flag = "BrN_DrawFOV",
		Callback = function(Value)
			preferences.showCircle = Value
		end,
	})
	if not fovCircle then
		circleToggle:Set(false)
		preferences.showCircle = false
	end

	RenderTab:CreateToggle({
		Name = "Player Dot ESP",
		CurrentValue = preferences.miniDotEsp,
		Flag = "BrN_DotESP",
		Callback = function(Value)
			preferences.miniDotEsp = Value
			if not Value then
				hideAllMiniDots()
			end
		end,
	})

	RenderTab:CreateDropdown({
		Name = "Dot Marker Color",
		Options = { "Red", "Blue", "Yellow", "Green" },
		CurrentOption = { preferences.miniDotColor },
		MultipleOptions = false,
		Flag = "BrN_DotColor",
		Callback = function(Options)
			preferences.miniDotColor = Options[1] or "Red"
			updateMiniDotEsp(Workspace.CurrentCamera)
		end,
	})

	Rayfield:Notify({
		Title = "BrN Hub Loaded",
		Content = "Welcome to BrN Hub!",
		Duration = 4,
		Image = 4483362458,
	})

	return true
end

if not startHub() then
	notifyMissingCapabilities()
	session.unload()
	return
end
