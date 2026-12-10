-- BrN Hub | Flee the Facility (Rayfield UI)
local BrN_FTF_Ver = "1.6.67"

local rootEnv = (getgenv and getgenv()) or _G
if type(rootEnv.BrN_FTF_Cleanup) == "function" then pcall(rootEnv.BrN_FTF_Cleanup) end

local cloneref = cloneref or function(o) return o end
local hookmetamethod = hookmetamethod
local getnamecallmethod = getnamecallmethod
local setthreadidentity = setthreadidentity or (syn and syn.set_thread_identity) or function() end

local PlrSvc = cloneref(game:GetService("Players"))
local Wk = cloneref(game:GetService("Workspace"))
local RepSvc = cloneref(game:GetService("ReplicatedStorage"))
local TpSvc = cloneref(game:GetService("TeleportService"))
local RunLoop = cloneref(game:GetService("RunService"))
local LightSvc = cloneref(game:GetService("Lighting"))
local StatsSvc = cloneref(game:GetService("Stats"))
local VirtUser = cloneref(game:GetService("VirtualUser"))
local TagSvc = cloneref(game:GetService("CollectionService"))

local Me = PlrSvc.LocalPlayer
while not Me do
	PlrSvc:GetPropertyChangedSignal("LocalPlayer"):Wait()
	Me = PlrSvc.LocalPlayer
end

local SharedState = rootEnv.BrN_FTF_Shared or {}
SharedState.AntiFail = false
SharedState.Remote = nil
rootEnv.BrN_FTF_Shared = SharedState

local Opts = {
	AntiFail = true, FailMethod = "Default", AntiRagdoll = false,
	FastCrawl = false, CrawlSpeed = 26, AutoInteract = false,
	HitAura = false, TieAura = false,
	BeastCam = false, PlayerESP = false, NoFog = false,
	ThirdPerson = false, AntiAFK = true,
	ESP = { Computer = false, FreezePod = false, ExitDoor = false, Closet = false, Vent = false },
}

local HookMeta = {
	can = type(hookmetamethod) == "function" and type(getnamecallmethod) == "function",
	ok = rootEnv.BrN_FTF_Hooked == true,
	old = nil
}
local LegitState = { busy = false, start = 0, last = 0, gen = 0, crawling = false }
local RagState = { conns = {}, bound = {}, loop = nil, resets = 0, count = 0 }
local MapCache = { map = nil, mapAt = -math.huge, last = -math.huge }
local TpCache = { last = 0, complete = 0 }
local SavedEnv = { fog = nil, cam = nil }
local RescueState = { busy = false, start = 0 }
local CharMetrics = { size = Vector3.new(2, 5, 2), rootHeight = 2.5, radius = 1 }
local AuraRange = 12

local syncAntiFail
local lifeConns, scopedConns = {}, {}
local Rayfield
local InfoCard

local function pushNotice(title, content, duration)
	if Rayfield and Rayfield.Notify then
		pcall(function()
			Rayfield:Notify({
				Title = title or "BrN Hub",
				Content = content or "",
				Duration = duration or 3
			})
		end)
	end
end

local function holdConn(c)
	lifeConns[#lifeConns + 1] = c
	return c
end

local function bindScoped(scope, sig, fn)
	local bucket = scopedConns[scope]
	if not bucket then bucket = {}; scopedConns[scope] = bucket end
	local c = sig:Connect(fn)
	bucket[#bucket + 1] = c
	return c
end

local function clearScope(scope)
	local bucket = scopedConns[scope]
	if not bucket then return end
	for _, c in ipairs(bucket) do pcall(function() c:Disconnect() end) end
	scopedConns[scope] = nil
end

local curChar, curHrp, curHum
local crawlAnimTrack

local function bindCharacterRefs(c)
	curChar = c
	curHrp = c:WaitForChild("HumanoidRootPart", 5)
	curHum = c:WaitForChild("Humanoid", 5)
end

bindCharacterRefs(Me.Character or Me.CharacterAdded:Wait())

local function getHrp()
	local c = Me.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function measureCharacter()
	local c = Me.Character
	if not c then return end
	local ok, cf, size = pcall(function() return c:GetBoundingBox() end)
	if not ok or not cf or not size then return end
	local hrp = c:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	CharMetrics.size = size
	CharMetrics.rootHeight = math.max(hrp.Position.Y - (cf.Position.Y - size.Y * 0.5), size.Y * 0.4)
	CharMetrics.radius = math.max(size.X, size.Z) * 0.5
end

measureCharacter()

local function makeRayParams()
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.IgnoreWater = true
	p.FilterDescendantsInstances = Me.Character and { Me.Character } or {}
	return p
end

local function castRay(origin, dir, params)
	local ok, res = pcall(function() return Wk:Raycast(origin, dir, params) end)
	return ok and res or nil
end

local function flatDir(v, fallback)
	local f = Vector3.new(v.X, 0, v.Z)
	return f.Magnitude > 0.01 and f.Unit or fallback
end

local tempStats = Me:WaitForChild("TempPlayerStatsModule", 10)
local ragVal = tempStats and tempStats:WaitForChild("Ragdoll", 5)
local actionVal = tempStats and tempStats:WaitForChild("ActionEvent", 5)
local animVal = tempStats and tempStats:WaitForChild("CurrentAnimation", 5)
local crawlVal = tempStats and tempStats:WaitForChild("IsCrawling", 5)
local mainRemote = RepSvc:WaitForChild("RemoteEvent", 10)
SharedState.Remote = mainRemote

local curMapVal = RepSvc:FindFirstChild("CurrentMap")
local curPowerVal = RepSvc:FindFirstChild("CurrentPower")
local animFolder = RepSvc:FindFirstChild("Animations")
local crawlAnimAsset = animFolder and animFolder:FindFirstChild("AnimCrawl")
local actionBoxUi

local pingStat
pcall(function() pingStat = StatsSvc.Network.ServerStatsItem["Data Ping"] end)

local function installNamecallHook()
	if HookMeta.old then HookMeta.ok = true; return true end
	if not HookMeta.can then return false end
	local ok = pcall(function()
		HookMeta.old = hookmetamethod(game, "__namecall", function(self, ...)
			local args = { ... }
			local s = rootEnv.BrN_FTF_Shared
			if s and s.AntiFail and s.Remote and self == s.Remote
				and getnamecallmethod() == "FireServer"
				and args[1] == "SetPlayerMinigameResult" and args[2] ~= true then
				args[2] = true
				return self.FireServer(self, table.unpack(args))
			end
			return HookMeta.old(self, ...)
		end)
	end)
	HookMeta.ok = ok and HookMeta.old ~= nil
	rootEnv.BrN_FTF_Hooked = HookMeta.ok
	return HookMeta.ok
end

local function resolveMethod()
	if Opts.FailMethod == "Legit" then return "Legit" end
	return HookMeta.ok and "Hook" or "Pulse"
end

local function fireMainRemote(...)
	if not mainRemote then return end
	local args = { ... }
	pcall(function()
		mainRemote:FireServer(table.unpack(args))
	end)
end

local function statsFolderOf(p)
	if p == nil or not p:IsA("Player") then return nil end
	return p:FindFirstChild("TempPlayerStatsModule")
end

local function isBeastPlayer(p)
	if p == nil or not p:IsA("Player") then return false end
	local s = statsFolderOf(p)
	local v = s and s:FindFirstChild("IsBeast")
	if v then return v.Value == true end
	local c = p.Character
	return c ~= nil and c:FindFirstChild("BeastPowers") ~= nil
end

local function findActiveBeast()
	for _, p in ipairs(PlrSvc:GetPlayers()) do
		if isBeastPlayer(p) then return p end
	end
	return nil
end

local function capturedBool(p)
	local s = statsFolderOf(p)
	local v = s and s:FindFirstChild("Captured")
	return (v and v:IsA("BoolValue")) and v or nil
end

local function triggerPartOf(obj)
	if not obj then return nil end
	if obj:IsA("BasePart") and obj:FindFirstChild("Event") then return obj end
	for _, d in ipairs(obj:GetDescendants()) do
		if d:IsA("BasePart") and d:FindFirstChild("Event") then return d end
	end
	return nil
end

local function anchorPartOf(obj)
	if not obj or not obj.Parent then return nil end
	return triggerPartOf(obj)
		or (obj:IsA("BasePart") and obj)
		or (obj:IsA("Model") and obj.PrimaryPart)
		or obj:FindFirstChildWhichIsA("BasePart", true)
end

local function hasMapObjects(m)
	if not m or not m.Parent then return false end
	return m:FindFirstChild("ComputerTable", true) ~= nil or m:FindFirstChild("FreezePod", true) ~= nil
end

local function detectMap()
	if curMapVal then
		local ok, v = pcall(function() return curMapVal.Value end)
		if ok and v ~= nil then
			if typeof(v) == "Instance" then
				if hasMapObjects(v) then return v end
			else
				local m = Wk:FindFirstChild(tostring(v))
				if hasMapObjects(m) then return m end
			end
		end
	end
	for _, inst in ipairs(Wk:GetChildren()) do
		if (inst:IsA("Model") or inst:IsA("Folder")) and hasMapObjects(inst) then return inst end
	end
	return nil
end

local function getCachedMap()
	local now = os.clock()
	if now - MapCache.mapAt < 1 then return MapCache.map end
	MapCache.mapAt = now
	MapCache.map = detectMap()
	return MapCache.map
end

local espCategories = { "Computer", "FreezePod", "ExitDoor", "Closet", "Vent" }
local regObjects = {}
for _, cat in ipairs(espCategories) do regObjects[cat] = {} end
local lockerEntries = {}

local function classifyObj(inst)
	local n = inst.Name
	if n == "ComputerTable" then return "Computer" end
	if n == "FreezePod" then return "FreezePod" end
	if n == "ExitDoor" then return "ExitDoor" end
	if n == "AirVent" or n == "Vent" then return "Vent" end
	return nil
end

local function insideMap(obj, map)
	return not map or obj:IsDescendantOf(map)
end

local function lockerModelOf(inst)
	if inst:IsA("Model") then return inst end
	local cur = inst.Parent
	for _ = 1, 4 do
		if not cur or cur == Wk then break end
		if cur:IsA("Model") then return cur end
		cur = cur.Parent
	end
	return inst
end

local function buildLockerBounds(inst)
	local parts = {}
	if inst:IsA("BasePart") then parts[1] = inst end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then parts[#parts + 1] = d end
	end
	if #parts == 0 then return nil end
	local anchor, bestVol
	for _, p in ipairs(parts) do
		local v = p.Size.X * p.Size.Y * p.Size.Z
		if not bestVol or v > bestVol then anchor, bestVol = p, v end
	end
	if not anchor then return nil end
	local limit = CharMetrics.size.Y * 4
	local pivot = anchor.CFrame
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local kept = 0
	for _, p in ipairs(parts) do
		if (p.Position - anchor.Position).Magnitude <= limit then
			kept += 1
			local lp = pivot:PointToObjectSpace(p.Position)
			local hs = p.Size * 0.5
			minX = math.min(minX, lp.X - hs.X); maxX = math.max(maxX, lp.X + hs.X)
			minY = math.min(minY, lp.Y - hs.Y); maxY = math.max(maxY, lp.Y + hs.Y)
			minZ = math.min(minZ, lp.Z - hs.Z); maxZ = math.max(maxZ, lp.Z + hs.Z)
		end
	end
	if kept == 0 then return nil end
	return { pivot = pivot, low = Vector3.new(minX, minY, minZ), high = Vector3.new(maxX, maxY, maxZ) }
end

local function findLockerDoorPos(inst)
	local sum, count, seen = Vector3.zero, 0, {}
	local function add(p)
		if p and not seen[p] and p:IsA("BasePart") then
			seen[p] = true; sum += p.Position; count += 1
		end
	end
	local function consider(obj)
		if not string.find(string.lower(obj.Name), "door", 1, true) then return end
		if obj:IsA("BasePart") then add(obj); return end
		for _, d in ipairs(obj:GetDescendants()) do
			if d:IsA("BasePart") then add(d) end
		end
	end
	consider(inst)
	for _, d in ipairs(inst:GetDescendants()) do consider(d) end
	return count > 0 and sum / count or nil
end

local function registerLocker(inst)
	if typeof(inst) ~= "Instance" or not inst.Parent then return false end
	local map = getCachedMap()
	if map and not inst:IsDescendantOf(map) then return false end
	local targets = {}
	if inst:IsA("BasePart") or inst:IsA("Model") then
		targets[1] = inst
	else
		for _, ch in ipairs(inst:GetChildren()) do
			if ch:IsA("Model") or ch:IsA("BasePart") then targets[#targets + 1] = ch end
		end
	end
	local added = false
	for _, t in ipairs(targets) do
		local dupe = false
		for _, e in ipairs(lockerEntries) do
			if e.tagged == t then dupe = true; break end
		end
		if not dupe then
			local bounds = buildLockerBounds(t)
			if bounds then
				local model = lockerModelOf(t)
				lockerEntries[#lockerEntries + 1] = {
					tagged = t, model = model, bounds = bounds, doorPos = findLockerDoorPos(t),
				}
				regObjects.Closet[#regObjects.Closet + 1] = model
				added = true
			end
		end
	end
	return added
end

local function computeLockerCFrame(entry)
	local inst = entry.tagged
	if not inst or not inst.Parent then return nil end
	local bounds = entry.bounds
	if not bounds then return nil end
	local pivot = bounds.pivot
	local centerLocal = (bounds.low + bounds.high) * 0.5
	local centerWorld = pivot:PointToWorldSpace(centerLocal)
	local floorY = pivot:PointToWorldSpace(Vector3.new(centerLocal.X, bounds.low.Y, centerLocal.Z)).Y
	local right = flatDir(pivot.RightVector, Vector3.new(1, 0, 0))
	local look = flatDir(pivot.LookVector, Vector3.new(0, 0, 1))

	if entry.doorPos == nil then entry.doorPos = findLockerDoorPos(inst) end
	local frontDir
	if entry.doorPos then
		local toDoor = Vector3.new(entry.doorPos.X - centerWorld.X, 0, entry.doorPos.Z - centerWorld.Z)
		if toDoor.Magnitude > 0.01 then
			toDoor = toDoor.Unit
			local bestDot = -math.huge
			for _, a in ipairs({ right, -right, look, -look }) do
				local d = a:Dot(toDoor)
				if d > bestDot then bestDot, frontDir = d, a end
			end
		end
	end

	if not frontDir then
		local ext = bounds.high - bounds.low
		local alongZ = ext.Z <= ext.X
		local axisWorld = alongZ and look or right
		local depth = alongZ and ext.Z or ext.X
		local params = makeRayParams()
		local probe = Vector3.new(centerWorld.X, floorY + CharMetrics.size.Y * 0.5, centerWorld.Z)
		local reach = depth * 0.5 + CharMetrics.radius
		local function blocked(dir)
			local res = castRay(probe, dir * reach, params)
			return res ~= nil and res.Instance:IsDescendantOf(entry.model)
		end
		local hp, hn = blocked(axisWorld), blocked(-axisWorld)
		frontDir = (hp and not hn) and -axisWorld or axisWorld
	end

	local minProj, maxProj = math.huge, -math.huge
	for _, sx in ipairs({ bounds.low.X, bounds.high.X }) do
		for _, sy in ipairs({ bounds.low.Y, bounds.high.Y }) do
			for _, sz in ipairs({ bounds.low.Z, bounds.high.Z }) do
				local proj = (pivot:PointToWorldSpace(Vector3.new(sx, sy, sz)) - centerWorld):Dot(frontDir)
				if proj < minProj then minProj = proj end
				if proj > maxProj then maxProj = proj end
			end
		end
	end

	local r = CharMetrics.radius
	local mid = (minProj + maxProj) * 0.5
	local targetProj = mid
	if maxProj - minProj >= 2.5 * r then
		targetProj = math.max(math.min(mid, maxProj - 1.5 * r), minProj + r)
	end
	local pos = centerWorld + frontDir * targetProj
	pos = Vector3.new(pos.X, floorY + CharMetrics.rootHeight, pos.Z)
	return CFrame.lookAt(pos, pos + frontDir)
end

local function scanAllLockers()
	lockerEntries = {}
	regObjects.Closet = {}
	for _, inst in ipairs(TagSvc:GetTagged("LOCKER")) do registerLocker(inst) end
end

local function scanMapObjects(force)
	if not force and os.clock() - MapCache.last < 8 then return end
	MapCache.last = os.clock()
	measureCharacter()
	for _, cat in ipairs(espCategories) do regObjects[cat] = {} end
	MapCache.mapAt = -math.huge
	local map = getCachedMap()
	for _, inst in ipairs((map or Wk):GetDescendants()) do
		local cat = classifyObj(inst)
		if cat and insideMap(inst, map) then regObjects[cat][#regObjects[cat] + 1] = inst end
	end
	scanAllLockers()
end

local activeCatHighlights = { Computer = {}, FreezePod = {}, ExitDoor = {}, Closet = {}, Vent = {} }
local pcColorBound = {}

local function clearCatHighlights(cat)
	for _, hl in ipairs(activeCatHighlights[cat]) do
		if hl then pcall(function() hl:Destroy() end) end
	end
	activeCatHighlights[cat] = {}
	clearScope("esp_" .. cat)
	if cat == "Computer" then pcColorBound = {} end
end

local function applyCatHighlight(obj, cat, color)
	local tagName = "BrN_FTF_" .. cat .. "_HL"
	local existing = obj:FindFirstChild(tagName)
	if existing then existing.FillColor = color; return existing end
	local hl = Instance.new("Highlight")
	hl.Name = tagName
	hl.Adornee = obj
	hl.FillColor = color
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = obj
	table.insert(activeCatHighlights[cat], hl)
	return hl
end

local function sweepHighlightsByPrefix(prefix)
	for _, inst in ipairs(Wk:GetDescendants()) do
		if inst:IsA("Highlight") and string.find(inst.Name, prefix, 1, true) == 1 then
			pcall(function() inst:Destroy() end)
		end
	end
end

local brickRef = { blue = BrickColor.new("Bright blue"), green = BrickColor.new("Dark green") }

local espPalette = {
	ComputerOpen = Color3.fromRGB(0, 150, 255),
	ComputerDone = Color3.fromRGB(0, 255, 0),
	FreezePod = Color3.fromRGB(0, 200, 255),
	ExitDoor = Color3.fromRGB(255, 255, 0),
	Closet = Color3.fromRGB(139, 69, 19),
	Vent = Color3.fromRGB(128, 128, 128),
	Beast = Color3.fromRGB(255, 0, 0),
	Survivor = Color3.fromRGB(255, 255, 255),
}

local function screenPartOf(obj)
	local s = obj:FindFirstChild("Screen") or obj:FindFirstChild("Screen", true)
	return (s and s:IsA("BasePart")) and s or nil
end

local function computerFillColor(obj)
	local s = screenPartOf(obj)
	if not s then return espPalette.ComputerOpen end
	if s.BrickColor == brickRef.blue then return espPalette.ComputerOpen end
	if s.BrickColor == brickRef.green then return espPalette.ComputerDone end
	local c = s.Color
	local mx = math.max(c.R, c.G, c.B)
	if mx <= 0.001 then return espPalette.ComputerOpen end
	return Color3.new(c.R / mx, c.G / mx, c.B / mx)
end

local function isPcDone(obj)
	local s = screenPartOf(obj)
	return s ~= nil and s.BrickColor == brickRef.green
end

local function isPcFailed(obj)
	local s = screenPartOf(obj)
	if not s then return false end
	local c = s.Color
	return c.R > c.G + 0.15 and c.R > c.B + 0.15
end

local function watchPcColor(obj)
	if pcColorBound[obj] then return end
	local s = screenPartOf(obj)
	if not s then return end
	pcColorBound[obj] = true
	bindScoped("esp_Computer", s:GetPropertyChangedSignal("Color"), function()
		if not Opts.ESP.Computer then return end
		local hl = obj:FindFirstChild("BrN_FTF_Computer_HL")
		if hl then hl.FillColor = computerFillColor(obj) end
	end)
end

local function colorForCategory(cat, obj)
	return cat == "Computer" and computerFillColor(obj) or espPalette[cat]
end

local function rebuildCategoryEsp(cat)
	clearCatHighlights(cat)
	for _, obj in ipairs(regObjects[cat]) do
		if obj.Parent then
			applyCatHighlight(obj, cat, colorForCategory(cat, obj))
			if cat == "Computer" then watchPcColor(obj) end
		end
	end
end

local function rebuildLockerEsp()
	clearCatHighlights("Closet")
	for _, e in ipairs(lockerEntries) do
		if e.model.Parent then applyCatHighlight(e.model, "Closet", espPalette.Closet) end
	end
end

local function toggleCategoryEsp(cat, enabled)
	Opts.ESP[cat] = enabled
	if not enabled then
		clearCatHighlights(cat)
		sweepHighlightsByPrefix("BrN_FTF_" .. cat .. "_HL")
		return
	end
	scanMapObjects(true)
	if cat == "Closet" then rebuildLockerEsp() else rebuildCategoryEsp(cat) end
end

local function refreshAllCategoryEsp()
	for _, cat in ipairs(espCategories) do
		if Opts.ESP[cat] then toggleCategoryEsp(cat, true) end
	end
end

local function pcCounters()
	local total, done = 0, 0
	for _, obj in ipairs(regObjects.Computer) do
		if obj.Parent then
			total += 1
			if isPcDone(obj) then done += 1 end
		end
	end
	return total, done
end

sweepHighlightsByPrefix("BrN_FTF_")
scanMapObjects(true)

holdConn(TagSvc:GetInstanceAddedSignal("LOCKER"):Connect(function(inst)
	task.defer(function()
		if registerLocker(inst) and Opts.ESP.Closet then rebuildLockerEsp() end
	end)
end))

holdConn(TagSvc:GetInstanceRemovedSignal("LOCKER"):Connect(function(inst)
	for i = #lockerEntries, 1, -1 do
		if lockerEntries[i].tagged == inst then table.remove(lockerEntries, i) end
	end
	for i = #regObjects.Closet, 1, -1 do
		if not regObjects.Closet[i].Parent then table.remove(regObjects.Closet, i) end
	end
end))

holdConn(Wk.DescendantAdded:Connect(function(inst)
	local map = getCachedMap()
	local cat = classifyObj(inst)
	if cat and insideMap(inst, map) then
		regObjects[cat][#regObjects[cat] + 1] = inst
		if Opts.ESP[cat] then
			applyCatHighlight(inst, cat, colorForCategory(cat, inst))
			if cat == "Computer" then watchPcColor(inst) end
		end
	end
	if inst.Name == "Screen" and inst.Parent and Opts.ESP.Computer then
		for _, obj in ipairs(regObjects.Computer) do
			if obj == inst.Parent then
				applyCatHighlight(obj, "Computer", computerFillColor(obj))
				watchPcColor(obj)
				break
			end
		end
	end
end))

holdConn(Wk.DescendantRemoving:Connect(function(obj)
	for _, cat in ipairs(espCategories) do
		local list = activeCatHighlights[cat]
		for i = #list, 1, -1 do
			local hl = list[i]
			if not hl.Parent or hl.Adornee == obj or (hl.Adornee and not hl.Adornee.Parent) then
				table.remove(list, i)
			end
		end
	end
end))

local function applyNoFog()
	local atm = LightSvc:FindFirstChildOfClass("Atmosphere")
	if not atm then return end
	if SavedEnv.fog == nil then SavedEnv.fog = atm.Density end
	atm.Density = 0
end

local function restoreFog()
	if SavedEnv.fog == nil then return end
	local atm = LightSvc:FindFirstChildOfClass("Atmosphere")
	if atm then atm.Density = SavedEnv.fog end
	SavedEnv.fog = nil
end

local function applyThirdPerson()
	if not SavedEnv.cam then
		SavedEnv.cam = {
			mode = Me.CameraMode,
			min = Me.CameraMinZoomDistance,
			max = Me.CameraMaxZoomDistance,
		}
	end
	if Me.CameraMode ~= Enum.CameraMode.Classic then
		Me.CameraMode = Enum.CameraMode.Classic
	end
	if Me.CameraMinZoomDistance ~= 0.5 then Me.CameraMinZoomDistance = 0.5 end
	if Me.CameraMaxZoomDistance ~= 128 then Me.CameraMaxZoomDistance = 128 end
end

local function restoreThirdPerson()
	if not SavedEnv.cam then return end
	Me.CameraMinZoomDistance = SavedEnv.cam.min
	Me.CameraMaxZoomDistance = SavedEnv.cam.max
	Me.CameraMode = isBeastPlayer(Me) and Enum.CameraMode.LockFirstPerson or SavedEnv.cam.mode
	SavedEnv.cam = nil
end

for _, prop in ipairs({ "CameraMode", "CameraMinZoomDistance", "CameraMaxZoomDistance" }) do
	holdConn(Me:GetPropertyChangedSignal(prop):Connect(function()
		if Opts.ThirdPerson then applyThirdPerson() end
	end))
end

if curMapVal then
	holdConn(curMapVal.Changed:Connect(function()
		task.wait(1)
		scanMapObjects(true)
		refreshAllCategoryEsp()
		if Opts.NoFog then applyNoFog() end
	end))
end

local refreshCameraSubject = function() end
local playerEspMap = {}

local function dropPlayerEsp(p)
	if p == nil or not p:IsA("Player") then return end
	local rec = playerEspMap[p]
	if rec then
		if rec.hl then pcall(function() rec.hl:Destroy() end) end
		playerEspMap[p] = nil
	end
end

local function syncPlayerEsp(p)
	if p == nil or not p:IsA("Player") or p == Me then return end
	local char = p.Character
	if not Opts.PlayerESP or not char or not char:FindFirstChild("HumanoidRootPart") then
		dropPlayerEsp(p)
		return
	end
	local rec = playerEspMap[p]
	if rec and (rec.char ~= char or not rec.hl.Parent) then
		dropPlayerEsp(p)
		rec = nil
	end
	if not rec then
		local hl = Instance.new("Highlight")
		hl.Name = "BrN_FTF_PlayerHL"
		hl.Adornee = char
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = char
		rec = { char = char, hl = hl }
		playerEspMap[p] = rec
	end
	local col = isBeastPlayer(p) and espPalette.Beast or espPalette.Survivor
	rec.hl.FillColor = col
	rec.hl.OutlineColor = col
end

local function updateAllPlayerEsp()
	for _, p in ipairs(PlrSvc:GetPlayers()) do syncPlayerEsp(p) end
end

local function clearAllPlayerEsp()
	for p in pairs(playerEspMap) do dropPlayerEsp(p) end
	sweepHighlightsByPrefix("BrN_FTF_PlayerHL")
end

local function onBeastChanged()
	updateAllPlayerEsp()
	refreshCameraSubject()
end

local lastHitTime, tieCooldowns = {}, {}

local function hookPlayerWatch(p)
	if p == nil or not p:IsA("Player") or p == Me then return end
	local uid = p.UserId
	local pScope, cScope = "p" .. uid, "pc" .. uid
	local function watchStats(folder)
		local v = folder:FindFirstChild("IsBeast")
		if v then
			bindScoped(pScope, v:GetPropertyChangedSignal("Value"), onBeastChanged)
		else
			bindScoped(pScope, folder.ChildAdded, function(ch)
				if ch.Name == "IsBeast" then
					bindScoped(pScope, ch:GetPropertyChangedSignal("Value"), onBeastChanged)
				end
			end)
		end
	end
	local folder = statsFolderOf(p)
	if folder then watchStats(folder) end
	bindScoped(pScope, p.ChildAdded, function(ch)
		if ch.Name == "TempPlayerStatsModule" then watchStats(ch) end
	end)
	local function watchChar(char)
		clearScope(cScope)
		bindScoped(cScope, char.DescendantAdded, function(d)
			if d.Name == "BeastPowers" then onBeastChanged() end
		end)
		task.spawn(function()
			char:WaitForChild("HumanoidRootPart", 10)
			syncPlayerEsp(p)
			refreshCameraSubject()
		end)
	end
	bindScoped(pScope, p.CharacterAdded, watchChar)
	if p.Character then watchChar(p.Character) end
	syncPlayerEsp(p)
end

for _, p in ipairs(PlrSvc:GetPlayers()) do hookPlayerWatch(p) end
holdConn(PlrSvc.PlayerAdded:Connect(hookPlayerWatch))
holdConn(PlrSvc.PlayerRemoving:Connect(function(p)
	dropPlayerEsp(p)
	lastHitTime[p] = nil
	tieCooldowns[p] = nil
	local uid = p.UserId
	clearScope("p" .. uid)
	clearScope("pc" .. uid)
end))

local function enforceCrawlSpeed()
	if not curHum or not Opts.FastCrawl then return end
	local ws = curHum.WalkSpeed
	if ((crawlVal and crawlVal.Value) or (ws > 0 and ws <= 12)) and ws ~= Opts.CrawlSpeed then
		curHum.WalkSpeed = Opts.CrawlSpeed
	end
end

if crawlVal then
	holdConn(crawlVal:GetPropertyChangedSignal("Value"):Connect(function()
		if not curHum then return end
		if not crawlVal.Value then
			if not isBeastPlayer(Me) then curHum.WalkSpeed = 16 end
			return
		end
		curHum.WalkSpeed = Opts.FastCrawl and Opts.CrawlSpeed or 8
	end))
end

local function recoverMovement()
	if not curHum or not Opts.AntiRagdoll or LegitState.crawling then return end
	if isBeastPlayer(Me) then return end
	local cap = capturedBool(Me)
	if cap and cap.Value then return end
	local target = (crawlVal and crawlVal.Value) and (Opts.FastCrawl and Opts.CrawlSpeed or 8) or 16
	if curHum.WalkSpeed < target then curHum.WalkSpeed = target end
	if curHum.PlatformStand then curHum.PlatformStand = false end
end

local function clearRagdollFlag(rv)
	if rv.Value ~= true then return end
	rv.Value = false
	RagState.resets += 1
	if not LegitState.crawling then
		fireMainRemote("Input", "Crawl", false)
		task.delay(0.05, recoverMovement)
		task.delay(0.2, recoverMovement)
	end
end

local function bindRagdollValues()
	local seen, list = {}, {}
	local function add(v)
		if v and v:IsA("BoolValue") and not seen[v] then seen[v] = true; list[#list + 1] = v end
	end
	local f1 = Me:FindFirstChild("TempPlayerStatsModule")
	add(f1 and f1:FindFirstChild("Ragdoll"))
	local c = Me.Character
	if c then
		local f2 = c:FindFirstChild("TempPlayerStatsModule")
		add(f2 and f2:FindFirstChild("Ragdoll"))
		add(c:FindFirstChild("Ragdoll"))
	end
	for _, rv in ipairs(list) do
		if not RagState.bound[rv] then
			RagState.bound[rv] = true
			RagState.count += 1
			ragVal = rv
			RagState.conns[#RagState.conns + 1] = rv.Changed:Connect(function() clearRagdollFlag(rv) end)
			clearRagdollFlag(rv)
		end
	end
end

local function stopAntiRagdoll()
	for _, c in ipairs(RagState.conns) do pcall(function() c:Disconnect() end) end
	RagState.conns, RagState.bound, RagState.count = {}, {}, 0
end

local function startAntiRagdoll()
	bindRagdollValues()
	if RagState.loop then return end
	RagState.loop = task.spawn(function()
		while Opts.AntiRagdoll do
			bindRagdollValues()
			for rv in pairs(RagState.bound) do
				if rv.Parent then clearRagdollFlag(rv) end
			end
			recoverMovement()
			task.wait(0.1)
		end
		RagState.loop = nil
	end)
end

local function placeAtCFrame(cf)
	local hrp = getHrp()
	if not hrp then return false end
	hrp.CFrame = cf
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	return true
end

local function nearestInCategory(cat, pos, pred)
	scanMapObjects()
	local map = getCachedMap()
	local bestObj, bestPart, bestDist
	for _, obj in ipairs(regObjects[cat]) do
		if obj.Parent and insideMap(obj, map) then
			local part = anchorPartOf(obj)
			if part and (not pred or pred(obj)) then
				local d = (part.Position - pos).Magnitude
				if not bestDist or d < bestDist then bestObj, bestPart, bestDist = obj, part, d end
			end
		end
	end
	return bestObj, bestPart, bestDist
end

local function podForTarget(p)
	scanMapObjects()
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local occupied, nearPod, nearDist
	for _, pod in ipairs(regObjects.FreezePod) do
		if pod.Parent then
			local trig = triggerPartOf(pod)
			local ev = trig and trig:FindFirstChild("Event")
			local torso
			for _, d in ipairs(pod:GetDescendants()) do
				if d.Name == "CapturedTorso" then torso = d; break end
			end
			if ev and torso and torso:IsA("ObjectValue") and torso.Value then
				if char and torso.Value:IsDescendantOf(char) then return pod, ev end
				occupied = occupied or { pod, ev }
			end
			if root then
				local pr = anchorPartOf(pod)
				if pr then
					local d = (pr.Position - root.Position).Magnitude
					if not nearDist or d < nearDist then nearPod, nearDist = { pod, ev }, d end
				end
			end
		end
	end
	if occupied then return occupied[1], occupied[2] end
	if nearPod then return nearPod[1], nearPod[2] end
	return nil, nil
end

local function rescuePlayer(target)
	if RescueState.busy then
		if os.clock() - RescueState.start < 8 then
			pushNotice("Rescue", "Already rescuing someone.", 2)
			return
		end
		RescueState.busy = false
	end
	local cap = capturedBool(target)
	if not cap then return end
	RescueState.busy = true
	RescueState.start = os.clock()
	local _, ev = podForTarget(target)
	local char = target.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hrp = getHrp()
	local returnCf = hrp and hrp.CFrame
	local myCap = capturedBool(Me)
	local deadline = os.clock() + 5
	while os.clock() < deadline and cap.Value do
		if not curHrp or not curHum or curHum.Health <= 0 then break end
		if ragVal and ragVal.Value then break end
		if myCap and myCap.Value then break end
		if root and root.Parent and curHrp then
			curHrp.CFrame = root.CFrame * CFrame.new(0, -CharMetrics.rootHeight * 1.5, 0) * CFrame.Angles(math.rad(90), 0, 0)
			curHrp.AssemblyLinearVelocity = Vector3.zero
			curHrp.AssemblyAngularVelocity = Vector3.zero
		end
		if ev then fireMainRemote("Input", "Trigger", true, ev) end
		fireMainRemote("Input", "Action", true)
		task.wait(0.05)
	end
	if returnCf then placeAtCFrame(returnCf) end
	RescueState.busy = false
	if cap.Value then
		pushNotice("Rescue", "Could not free " .. target.Name .. ".", 3)
	else
		pushNotice("Rescue", "Rescued " .. target.Name .. ".", 3)
	end
end

local function prepareCrawlTrack()
	crawlAnimTrack = nil
	if not (crawlAnimAsset and curHum) then return end
	local animator = curHum:FindFirstChildOfClass("Animator") or curHum:WaitForChild("Animator", 5)
	if animator then
		pcall(function()
			crawlAnimTrack = animator:LoadAnimation(crawlAnimAsset)
			crawlAnimTrack.Priority = Enum.AnimationPriority.Movement
		end)
	end
end

local function orientTowardPc(pc, sideStep)
	if not curHrp then return end
	local trig = actionVal and actionVal.Value and actionVal.Value.Parent
	local s = pc and screenPartOf(pc)
	local dir
	if sideStep then
		if trig and trig:IsA("BasePart") then
			dir = -trig.CFrame.RightVector
		elseif s then
			local d = s.Position - curHrp.Position
			dir = Vector3.new(-d.Z, 0, d.X)
		end
	else
		local aim = s or (trig and trig:IsA("BasePart") and trig)
		if aim then dir = aim.Position - curHrp.Position end
	end
	if not dir then return end
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.01 then return end
	curHrp.CFrame = CFrame.lookAt(curHrp.Position, curHrp.Position + dir.Unit)
end

local function pcOwnerOf(v)
	local cur = v
	for _ = 1, 5 do
		if not cur then return nil end
		if cur.Name == "ComputerTable" then return cur end
		cur = cur.Parent
	end
	return nil
end

local function helpersOnPc(pc)
	local n = 0
	for _, p in ipairs(PlrSvc:GetPlayers()) do
		if p ~= Me and not isBeastPlayer(p) then
			local s = statsFolderOf(p)
			local ae = s and s:FindFirstChild("ActionEvent")
			if ae and ae.Value and pcOwnerOf(ae.Value) == pc then n += 1 end
		end
	end
	return n
end

local function isLegitHackMode()
	return Opts.AntiFail and resolveMethod() == "Legit"
end

local function runCoopPulse(pc)
	while isLegitHackMode() and animVal and not isBeastPlayer(Me)
		and animVal.Value == "Typing" and not isPcDone(pc) do
		fireMainRemote("SetPlayerMinigameResult", true)
		task.wait(0.4)
	end
end

local function runCrouchStep(pc, target)
	if LegitState.busy then
		if os.clock() - LegitState.start > 3 then LegitState.busy = false else return end
	end
	if os.clock() - LegitState.last < 1.5 then return end
	if not curHum or not curHrp then return end
	LegitState.busy = true
	LegitState.start = os.clock()
	LegitState.last = os.clock()
	LegitState.crawling = true
	pcall(function()
		task.wait(0.15)
		orientTowardPc(pc, true)
		fireMainRemote("Input", "Crawl", true)
		curHum.HipHeight = -2
		if crawlAnimTrack then crawlAnimTrack:Play(0.1, 1, 0) end
		task.wait(0.3)
		fireMainRemote("Input", "Crawl", false)
		curHum.HipHeight = 0
		if crawlAnimTrack then crawlAnimTrack:Stop() end
		task.wait(0.2)
		orientTowardPc(pc, false)
		fireMainRemote("Input", "Trigger", true, target)
		fireMainRemote("Input", "Action", true)
	end)
	LegitState.crawling = false
	LegitState.busy = false
end

local function runLegitHackLoop(pc, target, gen)
	local function active()
		return isLegitHackMode() and gen == LegitState.gen and animVal and actionVal and not isBeastPlayer(Me)
	end
	local function typing() return animVal.Value == "Typing" end
	local waitLimit = os.clock() + 2
	while active() and not typing() and os.clock() < waitLimit do task.wait(0.05) end
	if not active() or not typing() then return end
	if helpersOnPc(pc) > 0 then runCoopPulse(pc); return end
	task.wait(0.15)
	if not active() then return end
	if helpersOnPc(pc) > 0 then runCoopPulse(pc); return end
	runCrouchStep(pc, target)
	local nextStep = os.clock() + 2.2
	local deadline = os.clock() + 25
	while active() and os.clock() < deadline do
		if isPcDone(pc) then return end
		if helpersOnPc(pc) > 0 then runCoopPulse(pc); return end
		local doStep = false
		if not typing() then
			local hrp, root = getHrp(), anchorPartOf(pc)
			if not hrp or not root or (hrp.Position - root.Position).Magnitude > CharMetrics.radius * 8 then return end
			fireMainRemote("Input", "Trigger", true, target)
			fireMainRemote("Input", "Action", true)
			local retryDeadline = os.clock() + 1.5
			while active() and not typing() and os.clock() < retryDeadline do task.wait(0.05) end
			nextStep = os.clock() + 2.2
		elseif isPcFailed(pc) then
			doStep = true
			local failWait = os.clock() + 1
			while active() and isPcFailed(pc) and os.clock() < failWait do task.wait(0.05) end
		elseif os.clock() >= nextStep then
			doStep = true
		end
		if doStep then
			runCrouchStep(pc, target)
			nextStep = os.clock() + 2.2
		end
		task.wait(0.05)
	end
end

local function triggerLegitWatch()
	if not isLegitHackMode() then return end
	if not actionVal or not animVal then return end
	if isBeastPlayer(Me) then return end
	local val = actionVal.Value
	local pc = pcOwnerOf(val)
	if not pc then return end
	LegitState.gen += 1
	local gen = LegitState.gen
	task.spawn(function() pcall(runLegitHackLoop, pc, val, gen) end)
end

local prevMethod = nil

syncAntiFail = function()
	local eff = resolveMethod()
	SharedState.AntiFail = Opts.AntiFail and eff == "Hook"
	LegitState.gen += 1
	LegitState.busy = false
	LegitState.crawling = false
	LegitState.last = 0
	if Opts.AntiFail and eff == "Legit" and actionVal and animVal then
		clearScope("legit")
		bindScoped("legit", actionVal:GetPropertyChangedSignal("Value"), triggerLegitWatch)
		if animVal.Value == "Typing" and actionVal.Value then task.spawn(triggerLegitWatch) end
	else
		clearScope("legit")
		if crawlAnimTrack then pcall(function() crawlAnimTrack:Stop() end) end
		if curHum then curHum.HipHeight = 0 end
	end
	if prevMethod == "Legit" and eff ~= "Legit" then fireMainRemote("Input", "Crawl", false) end
	prevMethod = eff
end

if animVal then
	local lastAnim = animVal.Value
	holdConn(animVal:GetPropertyChangedSignal("Value"):Connect(function()
		local cur = animVal.Value
		if lastAnim == "Typing" and cur ~= "Typing" then TpCache.complete = os.clock() end
		lastAnim = cur
		if cur == "Typing" and isLegitHackMode() then triggerLegitWatch() end
	end))
end

local function bindActionBoxUi()
	clearScope("actionbox")
	if not Opts.AutoInteract then return end
	local ab = actionBoxUi
	if not ab or not ab.Parent then return end
	bindScoped("actionbox", ab:GetPropertyChangedSignal("Visible"), function()
		fireMainRemote("Input", "Action", true)
	end)
	if ab.Visible then fireMainRemote("Input", "Action", true) end
end

local function bindActionEventSignal()
	clearScope("actionevent")
	if not Opts.AutoInteract or not actionVal then return end
	bindScoped("actionevent", actionVal:GetPropertyChangedSignal("Value"), function()
		if Opts.AutoInteract and actionVal and actionVal.Value then
			fireMainRemote("Input", "Action", true)
		end
	end)
end

local function ensureActionBox()
	bindActionEventSignal()
	if actionBoxUi and actionBoxUi.Parent then
		bindActionBoxUi()
		return
	end
	task.spawn(function()
		local pg = Me:WaitForChild("PlayerGui", 10)
		if not pg then return end
		local sg = pg:WaitForChild("ScreenGui", 10)
		if not sg then return end
		local ab = sg:WaitForChild("ActionBox", 10)
		if not ab then return end
		actionBoxUi = ab
		bindActionBoxUi()
	end)
end

ensureActionBox()

holdConn(Me.ChildAdded:Connect(function(ch)
	if ch.Name == "TempPlayerStatsModule" then
		tempStats = ch
		ragVal = ch:WaitForChild("Ragdoll", 5)
		actionVal = ch:WaitForChild("ActionEvent", 5)
		animVal = ch:WaitForChild("CurrentAnimation", 5)
		crawlVal = ch:WaitForChild("IsCrawling", 5)
		bindActionEventSignal()
		if syncAntiFail then syncAntiFail() end
	elseif ch.Name == "PlayerGui" then
		actionBoxUi = nil
		ensureActionBox()
	end
end))

local auraActive = false

local function hammerRemoteOf()
	if not curChar then return nil end
	local hammer = curChar:FindFirstChild("Hammer")
	return (hammer and hammer:FindFirstChild("HammerEvent")) or curChar:FindFirstChild("HammerEvent", true)
end

local function startBeastAuraLoop()
	if auraActive then return end
	auraActive = true
	task.spawn(function()
		while Opts.HitAura or Opts.TieAura do
			task.wait(0.1)
			if isBeastPlayer(Me) and curHrp and curHum and curHum.Health > 0 then
				local ev = hammerRemoteOf()
				if ev then
					local now = os.clock()
					for _, p in ipairs(PlrSvc:GetPlayers()) do
						if p ~= Me and not isBeastPlayer(p) then
							local char = p.Character
							local thrp = char and char:FindFirstChild("HumanoidRootPart")
							local head = char and char:FindFirstChild("Head")
							local thum = char and char:FindFirstChildOfClass("Humanoid")
							local charRag = char and char:FindFirstChild("Ragdoll")
							local cap = capturedBool(p)
							local s = statsFolderOf(p)
							local ragStat = s and s:FindFirstChild("Ragdoll")
							local isDown = ragStat ~= nil and ragStat.Value == true
							if thrp and head and thum and thum.Health > 0 and not (cap and cap.Value) then
								local inRange = (curHrp.Position - thrp.Position).Magnitude <= AuraRange
								local st = tieCooldowns[p]
								if not st then st = {}; tieCooldowns[p] = st end
								if not isDown then
									st.last = nil
								elseif Opts.TieAura and inRange then
									if not char:FindFirstChildWhichIsA("RopeConstraint", true)
										and (not st.last or now - st.last >= 1) then
										st.last = now
										local body = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or thrp
										pcall(function() ev:FireServer("HammerTieUp", thrp, body.Position) end)
									end
								end
								if Opts.HitAura and inRange and not isDown
									and not (charRag and charRag.Value)
									and now - (lastHitTime[p] or 0) >= 0.4 then
									lastHitTime[p] = now
									pcall(function() ev:FireServer("HammerHit", head) end)
								end
							end
						end
					end
				end
			end
		end
		auraActive = false
	end)
end

refreshCameraSubject = function()
	local cam = Wk.CurrentCamera
	if not cam then return end
	if Opts.BeastCam then
		local beast = findActiveBeast()
		local hum = beast and beast.Character and beast.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
			cam.CameraType = Enum.CameraType.Custom
			return
		end
	end
	if curHum then
		cam.CameraSubject = curHum
		cam.CameraType = Enum.CameraType.Custom
	end
end

local function handleCharacterSpawn(char)
	bindCharacterRefs(char)
	clearScope("char")
	measureCharacter()
	prepareCrawlTrack()
	if curHum then
		bindScoped("char", curHum:GetPropertyChangedSignal("WalkSpeed"), function()
			enforceCrawlSpeed()
			if Opts.AntiRagdoll and curHum and curHum.WalkSpeed <= 0 then recoverMovement() end
		end)
		bindScoped("char", curHum:GetPropertyChangedSignal("PlatformStand"), function()
			if not Opts.AntiRagdoll or LegitState.crawling then return end
			if curHum and curHum.PlatformStand then
				local cap = capturedBool(Me)
				if not (cap and cap.Value) then curHum.PlatformStand = false end
			end
		end)
	end
	if Opts.AntiRagdoll then
		stopAntiRagdoll()
		bindRagdollValues()
	end
	ensureActionBox()
	enforceCrawlSpeed()
	refreshCameraSubject()
	if Opts.ThirdPerson then applyThirdPerson() end
end

holdConn(Me.CharacterAdded:Connect(function(char)
	task.wait(0.2)
	handleCharacterSpawn(char)
end))

handleCharacterSpawn(curChar)
installNamecallHook()
syncAntiFail()

holdConn(Me.Idled:Connect(function()
	if Opts.AntiAFK then
		pcall(function()
			VirtUser:CaptureController()
			VirtUser:ClickButton2(Vector2.new())
		end)
	end
end))

---------------------------------------------------------------- Rayfield UI Setup
pcall(setthreadidentity, 8)
Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | Flee the Facility",
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "discord.gg/q7sQ33AHH2",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "BrNHub",
		FileName = "FleeTheFacility_v1"
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true
	},
	KeySystem = false
})

local pages = {}
for _, tabName in ipairs({ "Main", "Combat", "Visual", "Teleport", "Player", "Misc" }) do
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
	pcall(function()
		p:CreateToggle({
			Name = name,
			CurrentValue = defVal == true,
			Flag = flag,
			Callback = function(v) if cb then cb(v) end end
		})
	end)
end

local function dd(page, name, options, defVal, flag, cb)
	local p = pages[page]
	pcall(function()
		p:CreateDropdown({
			Name = name,
			Options = options,
			CurrentOption = { defVal },
			MultipleOptions = false,
			Flag = flag,
			Callback = function(opt)
				local chosen = type(opt) == "table" and opt[1] or opt
				if cb then cb(chosen) end
			end
		})
	end)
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
			Callback = function(v) if cb then cb(v) end end
		})
	end)
end

local function btn(page, name, cb)
	local p = pages[page]
	pcall(function()
		p:CreateButton({
			Name = name,
			Callback = function() task.spawn(cb) end
		})
	end)
end

-- Main Tab
sec("Main", "Overview")
lbl("Main", "BrN Hub | Flee the Facility (v" .. BrN_FTF_Ver .. ") - discord.gg/q7sQ33AHH2")
lbl("Main", "Minigame Hook: " .. (HookMeta.can and "Supported" or "Fallback Active"))
InfoCard = lbl("Main", "Server Info: Collecting data...")

-- Combat Tab (reordered: Survivor & Minigame first, then Beast & Rescue)
sec("Combat", "Minigame & Interaction")
tgl("Combat", "Anti-Fail / Auto Hack", "BrN_FTF_AutoHack", Opts.AntiFail, function(v)
	Opts.AntiFail = v
	syncAntiFail()
end)
dd("Combat", "Anti-Fail Method", { "Default", "Legit" }, "Default", "BrN_FTF_Method", function(opt)
	Opts.FailMethod = opt
	if opt == "Default" then installNamecallHook() end
	syncAntiFail()
end)
tgl("Combat", "Auto Interact", "BrN_FTF_AutoInteract", Opts.AutoInteract, function(v)
	Opts.AutoInteract = v
	if v then
		ensureActionBox()
	else
		clearScope("actionbox")
		clearScope("actionevent")
	end
end)

sec("Combat", "Survivor Protection")
tgl("Combat", "Anti Knockdown / Anti-Rope", "BrN_FTF_AntiRope", Opts.AntiRagdoll, function(v)
	Opts.AntiRagdoll = v
	if v then startAntiRagdoll(); recoverMovement() else stopAntiRagdoll() end
end)
tgl("Combat", "Fast Crawl", "BrN_FTF_FastCrawl", Opts.FastCrawl, function(v)
	Opts.FastCrawl = v
	if v then
		enforceCrawlSpeed()
	elseif crawlVal and crawlVal.Value and curHum then
		curHum.WalkSpeed = 8
	end
end)
sld("Combat", "Crawl Speed", 10, 60, Opts.CrawlSpeed, 1, "BrN_FTF_CrawlSpeed", function(v)
	Opts.CrawlSpeed = v
	enforceCrawlSpeed()
end)
btn("Combat", "Save Random Captured Player", function()
	if RescueState.busy then
		pushNotice("Rescue", "Already rescuing someone.", 2)
		return
	end
	if isBeastPlayer(Me) then
		pushNotice("Rescue", "You are the beast.", 3)
		return
	end
	local list = {}
	for _, p in ipairs(PlrSvc:GetPlayers()) do
		if p ~= Me and not isBeastPlayer(p) then
			local cap = capturedBool(p)
			if cap and cap.Value then list[#list + 1] = p end
		end
	end
	if #list == 0 then
		pushNotice("Rescue", "No captured player found.", 3)
		return
	end
	rescuePlayer(list[math.random(1, #list)])
end)

sec("Combat", "Beast Tools")
tgl("Combat", "Hit Aura", "BrN_FTF_HitAura", Opts.HitAura, function(v)
	Opts.HitAura = v
	if v then startBeastAuraLoop() end
end)
tgl("Combat", "Tie Aura", "BrN_FTF_TieAura", Opts.TieAura, function(v)
	Opts.TieAura = v
	if v then startBeastAuraLoop() end
end)
tgl("Combat", "Beast Camera", "BrN_FTF_BeastCam", Opts.BeastCam, function(v)
	Opts.BeastCam = v
	refreshCameraSubject()
end)

-- Visual Tab (reordered: World & Players first, then Map ESP)
sec("Visual", "World & Players")
tgl("Visual", "Player ESP", "BrN_FTF_PlayerESP", Opts.PlayerESP, function(v)
	Opts.PlayerESP = v
	if v then updateAllPlayerEsp() else clearAllPlayerEsp() end
end)
tgl("Visual", "No Fog", "BrN_FTF_NoFog", Opts.NoFog, function(v)
	Opts.NoFog = v
	if v then applyNoFog() else restoreFog() end
end)

sec("Visual", "Map ESP")
for _, item in ipairs({
	{ cat = "Computer", title = "Computer ESP", flag = "BrN_FTF_ComputerESP" },
	{ cat = "FreezePod", title = "Freeze Pod ESP", flag = "BrN_FTF_FreezePodESP" },
	{ cat = "ExitDoor", title = "Exit Door ESP", flag = "BrN_FTF_ExitESP" },
	{ cat = "Closet", title = "Hiding Spot ESP", flag = "BrN_FTF_ClosetESP" },
	{ cat = "Vent", title = "Air Vent ESP", flag = "BrN_FTF_VentESP" },
}) do
	tgl("Visual", item.title, item.flag, false, function(v)
		toggleCategoryEsp(item.cat, v)
	end)
end

-- Teleport Tab
sec("Teleport", "Map & Entities")
btn("Teleport", "Teleport to Available Computer", function()
	local hrp = getHrp()
	if not hrp then return end
	scanMapObjects(true)
	local total = pcCounters()
	if total == 0 then
		pushNotice("Teleport", "No computers found on this map.", 3)
		return
	end
	local obj, screen = nearestInCategory("Computer", hrp.Position, function(o)
		return screenPartOf(o) ~= nil and not isPcDone(o)
	end)
	if not obj then
		pushNotice("Teleport", "All " .. total .. " computers are complete.", 3)
		return
	end
	local now = os.clock()
	if now - TpCache.complete < 1.9 then
		pushNotice("Cooldown", string.format("Wait %.1fs after completing a PC.", 1.9 - (now - TpCache.complete)), 2)
		return
	end
	if now - TpCache.last < 2.5 then
		pushNotice("Cooldown", string.format("Wait %.1fs before teleporting to another computer.", 2.5 - (now - TpCache.last)), 2)
		return
	end
	task.wait(0.8)
	local cf = CFrame.new(screen.Position + Vector3.new(0, CharMetrics.rootHeight * 0.7, CharMetrics.radius * 2.5))
	placeAtCFrame(cf)
	task.wait(0.3)
	placeAtCFrame(cf)
	TpCache.last = os.clock()
	pushNotice("Teleport", "Teleported to computer.", 2)
end)
btn("Teleport", "Teleport to Freeze Pod", function()
	local hrp = getHrp()
	if not hrp then return end
	scanMapObjects(true)
	local _, root = nearestInCategory("FreezePod", hrp.Position)
	if not root then
		pushNotice("Teleport", "No freeze pod found!", 2)
		return
	end
	local cf = CFrame.new(root.Position + Vector3.new(0, CharMetrics.rootHeight, 0))
	placeAtCFrame(cf)
	task.wait(0.15)
	placeAtCFrame(cf)
	pushNotice("Teleport", "Teleported to freeze pod.", 2)
end)
btn("Teleport", "Teleport to Exit", function()
	local hrp = getHrp()
	if not hrp then return end
	scanMapObjects(true)
	local _, root = nearestInCategory("ExitDoor", hrp.Position)
	if not root then
		pushNotice("Teleport", "No exit door found!", 2)
		return
	end
	local cf = CFrame.new(root.Position + Vector3.new(0, CharMetrics.rootHeight, 0))
	placeAtCFrame(cf)
	task.wait(0.15)
	placeAtCFrame(cf)
	pushNotice("Teleport", "Teleported to exit.", 2)
end)
btn("Teleport", "Teleport to Hiding Spot", function()
	local hrp = getHrp()
	if not hrp then return end
	scanMapObjects(true)
	local bestCF, bestDist
	for _, e in ipairs(lockerEntries) do
		if e.tagged.Parent then
			local cf = computeLockerCFrame(e)
			if cf then
				local d = (hrp.Position - cf.Position).Magnitude
				if not bestDist or d < bestDist then bestCF, bestDist = cf, d end
			end
		end
	end
	if not bestCF then
		pushNotice("Teleport", "No hiding spot found!", 2)
		return
	end
	placeAtCFrame(bestCF)
	task.wait(0.15)
	placeAtCFrame(bestCF)
	task.wait(0.1)
	placeAtCFrame(bestCF)
	pushNotice("Teleport", "Teleported inside the hiding spot.", 2)
end)
btn("Teleport", "Teleport to Beast", function()
	local hrp = getHrp()
	if not hrp then return end
	local beast = findActiveBeast()
	local bhrp = beast and beast.Character and beast.Character:FindFirstChild("HumanoidRootPart")
	if not bhrp then
		pushNotice("Teleport", "No beast found!", 2)
		return
	end
	local look = hrp.Position - bhrp.Position
	look = Vector3.new(look.X, 0, look.Z)
	look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, 1)
	local up = Vector3.new(0, CharMetrics.rootHeight * 0.7, 0)
	local cf = CFrame.lookAt(bhrp.Position + look * (CharMetrics.radius * 5) + up, bhrp.Position + up)
	placeAtCFrame(cf)
	task.wait(0.12)
	placeAtCFrame(cf)
	pushNotice("Teleport", "Teleported to " .. beast.Name .. ".", 2)
end)

-- Player Tab
sec("Player", "Character & Camera")
tgl("Player", "Anti-AFK", "BrN_FTF_AntiAFK", Opts.AntiAFK, function(v)
	Opts.AntiAFK = v
end)
tgl("Player", "Force Third Person", "BrN_FTF_ThirdPerson", Opts.ThirdPerson, function(v)
	Opts.ThirdPerson = v
	if v then applyThirdPerson() else restoreThirdPerson() end
end)
btn("Player", "Force Respawn", function()
	pcall(function()
		if curHum then curHum.Health = 0 end
		Me:LoadCharacter()
	end)
end)

sec("Player", "Server")
btn("Player", "Rejoin Server", function()
	pushNotice("Server", "Reconnecting to current server...", 2)
	task.delay(0.5, function()
		pcall(function() TpSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, Me) end)
	end)
end)
btn("Player", "Join Another Server", function()
	pushNotice("Server", "Joining another server...", 2)
	task.delay(0.5, function()
		pcall(function() TpSvc:Teleport(game.PlaceId, Me) end)
	end)
end)

-- Misc Tab
sec("Misc", "Community & Hub")
lbl("Misc", "Press K to toggle Rayfield UI | Discord: discord.gg/q7sQ33AHH2")
btn("Misc", "Copy Discord Invite", function()
	if setclipboard then
		setclipboard("https://discord.gg/q7sQ33AHH2")
		pushNotice("Discord Copied", "Invite link copied to clipboard!", 3)
	end
end)
btn("Misc", "Unload Hub", function()
	Opts.AntiRagdoll = false
	Opts.HitAura = false
	Opts.TieAura = false
	Opts.BeastCam = false
	Opts.NoFog = false
	Opts.ThirdPerson = false
	Opts.PlayerESP = false
	Opts.AntiFail = false
	Opts.AutoInteract = false
	Opts.FastCrawl = false
	RescueState.busy = false
	for _, cat in ipairs(espCategories) do Opts.ESP[cat] = false end
	SharedState.AntiFail = false
	stopAntiRagdoll()
	for scope in pairs(scopedConns) do clearScope(scope) end
	for _, c in ipairs(lifeConns) do pcall(function() c:Disconnect() end) end
	lifeConns = {}
	for _, cat in ipairs(espCategories) do clearCatHighlights(cat) end
	clearAllPlayerEsp()
	sweepHighlightsByPrefix("BrN_FTF_")
	restoreFog()
	restoreThirdPerson()
	if curHum then
		curHum.WalkSpeed = 16
		curHum.HipHeight = 0
	end
	if crawlAnimTrack then pcall(function() crawlAnimTrack:Stop() end) end
	local cam = Wk.CurrentCamera
	if cam and curHum then
		cam.CameraSubject = curHum
		cam.CameraType = Enum.CameraType.Custom
	end
	rootEnv.BrN_FTF_Cleanup = nil
	rootEnv.BrN_FTF_Unload = nil
	pushNotice("BrN Hub | FTF", "Unloaded.", 3)
	task.delay(0.4, function()
		if Rayfield and Rayfield.Destroy then
			pcall(function() Rayfield:Destroy() end)
		end
	end)
end)

rootEnv.BrN_FTF_Cleanup = function()
	Opts.AntiFail = false
	SharedState.AntiFail = false
	stopAntiRagdoll()
	for scope in pairs(scopedConns) do clearScope(scope) end
	for _, c in ipairs(lifeConns) do pcall(function() c:Disconnect() end) end
	lifeConns = {}
end

local acc = { info = 0, pc = 0, esp = 0, pulse = 0 }
holdConn(RunLoop.Heartbeat:Connect(function(dt)
	acc.info += dt
	acc.pc += dt
	acc.esp += dt
	acc.pulse += dt

	if acc.pulse >= 0.4 then
		acc.pulse = 0
		if Opts.AntiFail and resolveMethod() == "Pulse"
			and animVal and animVal.Value == "Typing"
			and not isBeastPlayer(Me) then
			fireMainRemote("SetPlayerMinigameResult", true)
		end
	end

	if acc.pc >= 1 then
		acc.pc = 0
		if Opts.ESP.Computer then
			for _, obj in ipairs(regObjects.Computer) do
				if obj.Parent then
					watchPcColor(obj)
					local hl = obj:FindFirstChild("BrN_FTF_Computer_HL")
					if hl then hl.FillColor = computerFillColor(obj) end
				end
			end
		end
	end

	if acc.esp >= 1 then
		acc.esp = 0
		if Opts.PlayerESP then
			for _, p in ipairs(PlrSvc:GetPlayers()) do
				if p ~= Me and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
					local rec = playerEspMap[p]
					if not rec or not rec.hl or not rec.hl.Parent or rec.char ~= p.Character then
						syncPlayerEsp(p)
					end
				end
			end
		end
	end

	if acc.info >= 0.5 then
		acc.info = 0
		if InfoCard and InfoCard.Set then
			local ping = 0
			if pingStat then pcall(function() ping = pingStat:GetValue() end) end
			local beast = findActiveBeast()
			local eff = resolveMethod()
			local map = getCachedMap()
			local total, done = pcCounters()
			pcall(function()
				InfoCard:Set(string.format(
					"Ping: %d ms | Players: %d/%d | Map: %s | Beast: %s | Power: %s | Anti-Fail: %s (%s) | PCs: %d/%d",
					math.floor(ping or 0), #PlrSvc:GetPlayers(), PlrSvc.MaxPlayers,
					map and map.Name or "?", beast and beast.Name or "none",
					curPowerVal and tostring(curPowerVal.Value) or "?",
					Opts.AntiFail and "on" or "off",
					eff == "Pulse" and "Pulse (no hook)" or eff,
					done, total
				))
			end)
		end
	end
end))

pushNotice("BrN Hub | Flee the Facility", "Loaded v" .. BrN_FTF_Ver .. " | discord.gg/q7sQ33AHH2", 4)
