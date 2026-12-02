-- BrN Hub (Rayfield)

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")

-- Close the copy from the previous run: its window, loops and connections
local shared_env: any = getgenv and getgenv() or _G
if shared_env.WalkForwardCleanup then
	local ok, err = pcall(shared_env.WalkForwardCleanup)
	if not ok then
		warn("Couldn't close the old window:", err)
	end
	shared_env.WalkForwardCleanup = nil
end

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))() --

local player = Players.LocalPlayer
local playerModule = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")
local controls = require(playerModule):GetControls()

local WALK_DURATION = 1 -- seconds

local isWalking = false

local Window = Rayfield:CreateWindow({ --
	Name = "BrN Hub", --
	LoadingTitle = "BrN Hub", --
	LoadingSubtitle = "Rayfield Interface Suite", --
	ConfigurationSaving = { --
		Enabled = false, --
		FolderName = "BrNHub", --
		FileName = "BrNHubConfig", --
	}, --
	KeySystem = false, --
})

local tab = Window:CreateTab("Main", 0) --

local function notify(content)
	pcall(function()
		Rayfield:Notify({
			Title = "BrN Hub",
			Content = tostring(content),
			Duration = 4,
			Image = 0,
		})
	end)
end

-- True only while this same character is still the player's live character
local function canKeepWalking(character, humanoid, rootPart)
	return player.Character == character
		and character.Parent ~= nil
		and humanoid.Parent == character
		and rootPart.Parent ~= nil
		and humanoid.Health > 0
end

local function walkForward()
	if isWalking then
		notify("A walk is already running.")
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local rootPart = humanoid and humanoid.RootPart

	if not rootPart or not canKeepWalking(character, humanoid, rootPart) then
		notify("Your character isn't ready.")
		return
	end

	if humanoid.SeatPart then
		notify("Stand up first.")
		return
	end

	-- Flatten the facing direction so the target stays level
	local look = rootPart.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.001 then
		notify("Can't tell which way you're facing.")
		return
	end

	-- Nothing above yields, so a second click can't slip in before this is set
	isWalking = true

	local ok, err = pcall(function()
		controls:Disable()

		-- Aim twice as far as one second of walking, so the timer ends the walk
		local distance = humanoid.WalkSpeed * WALK_DURATION * 2
		humanoid:MoveTo(rootPart.Position + flat.Unit * distance)

		local startTime = os.clock()
		while os.clock() - startTime < WALK_DURATION do
			if not canKeepWalking(character, humanoid, rootPart) then
				return
			end
			task.wait()
		end
	end)

	-- Cleanup runs after a normal finish, a death, a respawn, or an error
	if canKeepWalking(character, humanoid, rootPart) then
		humanoid:MoveTo(rootPart.Position) -- cancel the remaining movement
	end

	controls:Enable()
	isWalking = false

	if not ok then
		warn("Walk Forward failed:", err)
	end
end

tab:CreateButton({ --
	Name = "Walk Forward", --
	Callback = function() --
		task.spawn(walkForward)
	end,
})

-- ======================================================================
-- Moving cool: 1-stud grid scanner with walking, jumping and trusses.
-- ======================================================================

-- Tuning values kept in one table: Luau allows at most 200 locals per function
-- and this script has more than that at the top level
local K = {}
local F = {} -- helper functions, kept in a table for the same reason

local BIND_NAME = "MovingCool"
local SCAN_TIMEOUT = 5 -- seconds before using PathfindingService
K.FLEE_GOAL = 60 -- studs gained from the bomb that count as "escaped"
local MIN_BUDGET, MAX_BUDGET = 1, 30 -- milliseconds of scanning per frame
K.STEP_UP, K.STEP_DOWN = 1.2, 3
K.REACH_SPEED = 32 -- jumps are mapped up to this WalkSpeed
K.MAX_PREDICT = 1.2 -- furthest ahead to predict the enemy, in seconds
K.HEIGHT_WEIGHT = 4 -- how much worse height difference is than flat distance
K.MAX_SLOPE = 75 -- steepest surface treated as ground, in degrees
K.JUKE_RANGE = 16 -- studs: never dodge a chaser further away than this
K.MAX_DROP = 500 -- how far below a jump may look for ground
local JUMP_ANGLES = 16
K.GRID_MIN, K.GRID_MAX = 0.25, 1 -- how far apart scanned spots may be (studs)
local gridSize = 1 -- set by the "Grid spacing" slider

-- Snap a coordinate to the scan grid
local function snap(value)
	return math.floor(value / gridSize + 0.5) * gridSize
end
K.HITS_NEEDED = 2 -- enemy body parts the tool must overlap
K.RETREAT_DISTANCE = 18 -- studs to back off after a hit
K.RETREAT_TIME = 1.5 -- longest a retreat can last, in seconds
K.HIT_CONFIRM = 0.8 -- seconds a tool hit waits for the bomb to really leave us
K.BELT_CARRY = 0.5 -- share of a conveyor's push still carried after jumping off it
K.LEDGE_EXTRA = 1.8 -- ledge grabs reach this much higher than a normal jump (8.5 measured vs 7.2)
K.LEDGE_THICKNESS = 1.3 -- only ledges this thin can be grabbed like a ladder rung
K.LEDGE_CLIMB_TIME = 0.6 -- seconds from grabbing the edge to standing on top
K.LEDGE_SQUARE = 0.92 -- how head-on the jump must hit the ledge edge (cos of ~23 degrees)
K.LEDGE_UNPROVEN = 0.8 -- extra seconds charged for a ledge spot that hasn't worked yet
K.PULL_LOOKAHEAD = 14 -- most route spots string-pulling will try to skip in one go
K.PULL_LEVEL = 0.6 -- spots must be within this height of each other to be pulled straight
K.CORNER_SPEED_RADIUS = 0.12 -- extra "reached" radius per stud/s of speed on walk turns
K.STUCK_JUMP_TIME = 0.5 -- seconds of no progress before hopping an obstacle

-- Learning
K.FAIL_HALFLIFE = 30 -- seconds for a recorded failure to count half as much
K.BAN_FAILS = 2 -- (faded) failures that ban a move until they fade again
K.RECENT_FAIL = 10 -- seconds a failure counts as "recent" (extra cost while fleeing)
K.MEMORY_CAP = 4000 -- most moves remembered; the least recently seen go first
K.UNTRIED_COST = { jump = 0.05, leap = 0.15, ledge = K.LEDGE_UNPROVEN, mount = 0.1, drop = 0.03 }
K.FAIL_COST = { walk = 0.3, jump = 0.4, leap = 0.6, ledge = 0.5, mount = 0.6, drop = 0.3, climb = 0.3 }

-- Jump timing: how many seconds early jump is pressed (learned per move)
K.DEFAULT_LEAD = { jump = 0.08, leap = 0.12 }
K.LEAD_MIN, K.LEAD_MAX = 0, 0.5
K.LEAD_SOONER, K.LEAD_LATER = 0.04, 0.03 -- how much one failure moves the timing
K.MIN_LEAD_DISTANCE = 0.3 -- studs before the edge to jump at, at least
K.NARROW_SPOT = 1.6 -- a take-off spot this deep (studs) or less is "tiny": jump at once
K.EDGE_LOOK = 5 -- how far ahead to look for the edge or a wall (studs)

-- Score: passing the bomb on and being caught
K.POINTS_PASS = 10 -- earned when the player we passed the bomb to explodes
K.POINTS_CAUGHT = 10 -- lost when we explode after being caught without running
K.EXPLODE_LEFT = 2 -- seconds left on the timer that count as "it blew up"
K.BAIL_DISTANCE = 24 -- studs: a chaser this close and no route yet = run now
K.HOLD_SAFE_DISTANCE = 30 -- studs: only stay on the "safest spot" while the chaser is further
K.STRICT_STEP = 0.25 -- how much one caught-not-running makes it more careful (0 to 1)

-- Confusion: holding the bomb but not getting anywhere near the opponent
K.POINTS_CONFUSED = 5 -- lost per confused spell (doubled when it then explodes)
K.CONFUSED_AFTER = 6 -- seconds of holding before it can count as confused
K.STALL_TIME = 3.5 -- seconds without getting closer that make a spell
K.NEAR_ENOUGH = 10 -- studs: this close to a player counts as "got near"
K.PROGRESS_STEP = 2 -- studs closer than the best so far that count as progress
K.MAX_CONFUSIONS = 4 -- most spells counted in one holding stretch
K.NO_SCAN_AFTER = 4 -- seconds to stick with a PathfindingService route after confusion

-- Squeeze fling
K.SQUEEZE_GAP_MIN, K.SQUEEZE_GAP_MAX = 4.05, 5.15
K.SQUEEZE_OFFSET = 0.21
K.SQUEEZE_RUNUP = 7
K.SQUEEZE_SPAM_TIME = 2.5
K.SQUEEZE_TRIGGER_MIN, K.SQUEEZE_TRIGGER_MAX = 10, 30
K.SQUEEZE_REACH = 22
K.SQUEEZE_COOLDOWN = 4
K.FLING_UP, K.FLING_SIDE = 57, 24
K.SLIDE_TIME = 0.8

-- Trajectory gate
K.AIR_ACCEL = 100
K.JUMP_GATE_TIME = 0.6
K.LEAP_GATE_TIME = 1.2

-- Juking
K.JUKE_REACTION = 0.12
K.JUKE_WINDOW, K.JUKE_WINDOW_MIN, K.JUKE_WINDOW_MAX = 0.6, 0.35, 1.2
K.JUKE_JUDGE = 1.5

local COLORS = {
	walk = Color3.fromRGB(60, 255, 120),
	jump = Color3.fromRGB(255, 220, 40),
	climb = Color3.fromRGB(60, 160, 255),
	path = Color3.fromRGB(255, 60, 60),
}

local enabled, showScan = false, true
local learning, trajectoryCheck, verboseFlights = true, true, false
local session = 0
local heldHumanoid = nil
local route, routeIndex, routeGoal = nil, 2, nil
local holdSpot = nil
local plannerPaused = false
local plannerWake, plannerReset = false, false
local stepStarted, jumped = 0, false
local stuckSince, stuckNoted = nil, false
local gateStarted, leapHeight = nil, nil
local searchFleeing = false
local statusParagraph, lastStatusLabel = nil, nil
local pendingStatus = nil

local function vprint(text)
	if verboseFlights then print("[Moving cool] " .. text) end
end

-- ---------- Learning memory ----------

local linkMemory = shared_env.MovingCoolLinkMemory or {}
shared_env.MovingCoolLinkMemory = linkMemory

local calibration = shared_env.MovingCoolCalibration or {}
shared_env.MovingCoolCalibration = calibration

for key, old in pairs(shared_env.MovingCoolLedgeMemory or {}) do
	if not linkMemory[key] then
		linkMemory[key] = {
			ok = old.ok or 0, fail = old.fail or 0, failAt = os.clock(),
			streak = 0, seen = os.clock(),
		}
	end
end
shared_env.MovingCoolLedgeMemory = nil

local memoryCount, walkHazards = 0, 0
for key in pairs(linkMemory) do
	memoryCount += 1
	if string.sub(key, 1, 5) == "walk|" then walkHazards += 1 end
end

local function decayedFails(memory)
	if not memory.fail or memory.fail <= 0 then return 0 end
	return memory.fail * 0.5 ^ ((os.clock() - (memory.failAt or 0)) / K.FAIL_HALFLIFE)
end

local function spotKey(pos)
	if gridSize >= 1 then
		return string.format("%d,%d,%d", math.floor(pos.X + 0.5), math.floor(pos.Y + 0.5),
			math.floor(pos.Z + 0.5))
	end
	return string.format("%.2f,%.2f,%.2f", snap(pos.X), math.floor(pos.Y * 4 + 0.5) / 4, snap(pos.Z))
end

local function getLinkKey(from, link)
	if not link.key then
		link.key = link.kind .. "|" .. spotKey(from.pos) .. ">" .. spotKey(link.to.pos)
	end
	return link.key
end

local function pruneMemory()
	if memoryCount <= K.MEMORY_CAP then return end
	local rows = {}
	for key, memory in pairs(linkMemory) do
		table.insert(rows, { key = key, seen = memory.seen or 0 })
	end
	table.sort(rows, function(a, b) return a.seen < b.seen end)
	for i = 1, #rows - math.floor(K.MEMORY_CAP * 0.75) do
		local key = rows[i].key
		linkMemory[key] = nil
		memoryCount -= 1
		if string.sub(key, 1, 5) == "walk|" then walkHazards -= 1 end
	end
end

local function recordOutcome(key, worked, seconds, weight)
	if not key or not learning then return end
	local now = os.clock()
	local memory = linkMemory[key]
	if not memory then
		memory = { ok = 0, fail = 0, failAt = now, streak = 0, seen = now }
		linkMemory[key] = memory
		memoryCount += 1
		if string.sub(key, 1, 5) == "walk|" then walkHazards += 1 end
		pruneMemory()
	end
	memory.seen = now
	if worked then
		memory.ok += 1
		memory.streak = (memory.streak or 0) + 1
		if seconds then
			memory.avg = memory.avg and (memory.avg * 0.7 + seconds * 0.3) or seconds
		end
	else
		memory.fail = decayedFails(memory) + (weight or 1)
		memory.failAt = now
		memory.streak = 0
	end
end

local function memoryText(key)
	local memory = key and linkMemory[key]
	if not memory then return "no record" end
	return string.format("%d ok / %.1f failed", memory.ok, decayedFails(memory))
end

local function learnedCost(key, kind, base)
	local untried = K.UNTRIED_COST[kind] or 0
	if not learning then
		return base + (kind == "ledge" and K.LEDGE_UNPROVEN or 0)
	end
	local memory = key and linkMemory[key]
	if not memory then return base + untried end

	local fails = decayedFails(memory)
	if kind ~= "walk" and fails >= K.BAN_FAILS and fails > memory.ok then
		return nil
	end
	if memory.avg and memory.ok >= 2 then
		base = base * 0.5 + memory.avg * 0.5
	end
	local extra = memory.ok > fails and 0 or untried
	base *= 1 - math.min(memory.streak or 0, 3) * 0.033
	extra += math.min(fails * (K.FAIL_COST[kind] or 0.3), 2)
	if searchFleeing and memory.failAt and fails > 0.3
		and os.clock() - memory.failAt < K.RECENT_FAIL
	then
		extra += 0.5
	end
	return base + extra
end

local function hazardous(key)
	local memory = key and linkMemory[key]
	return memory ~= nil and decayedFails(memory) > 0.4
end

-- ---------- Jump timing and success recipes ----------

function F.leadFor(key, kind)
	local memory = key and linkMemory[key]
	if memory and memory.lead then return memory.lead end
	local c = calibration[kind]
	return c and c.lead or K.DEFAULT_LEAD[kind] or 0.08
end

function F.adjustLead(key, kind, used, change)
	if not learning or not key or not used then return end
	local memory = linkMemory[key]
	if not memory then return end
	local lead = memory.lead or used
	if change > 0 then
		lead = math.max(lead, used) + K.LEAD_SOONER
	elseif change < 0 then
		lead = math.min(lead, used) - K.LEAD_LATER
	else
		lead = lead * 0.8 + used * 0.2
	end
	memory.lead = math.clamp(lead, K.LEAD_MIN, K.LEAD_MAX)
	if change ~= 0 then
		local c = calibration[kind] or {}
		local base = c.lead or K.DEFAULT_LEAD[kind] or 0.08
		c.lead = math.clamp(base + change * 0.012, 0.02, 0.4)
		calibration[kind] = c
	end
	vprint(string.format("%s timing %s: pressed %.2fs early, next time %.2fs",
		kind, change > 0 and "too late" or change < 0 and "too early" or "confirmed",
		used, memory.lead))
end

function F.recipeOf(key)
	local memory = key and linkMemory[key]
	return memory and memory.recipe
end

function F.vecText(v)
	return v and string.format("(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z) or "?"
end

function F.recipeText(r)
	local parts = {}
	if r.angle then table.insert(parts, string.format("angle %.0f deg", r.angle)) end
	if r.pos then table.insert(parts, "from " .. F.vecText(r.pos)) end
	if r.narrow then
		table.insert(parts, "tiny take-off spot")
	elseif r.edge then
		table.insert(parts, string.format("jumped %.1f studs before the edge", r.edge))
	end
	if r.speed then table.insert(parts, string.format("running %.1f studs/s", r.speed)) end
	if r.lead then table.insert(parts, string.format("jump pressed %.2fs early", r.lead)) end
	if r.height then table.insert(parts, string.format("%.1f studs up the truss", r.height)) end
	if r.rise then table.insert(parts, string.format("rose %.1f", r.rise)) end
	if r.grab then table.insert(parts, "grabbed at " .. F.vecText(r.grab)) end
	if r.land then table.insert(parts, "landed " .. F.vecText(r.land)) end
	if r.offset then table.insert(parts, string.format("body %.2f studs outside the edge", r.offset)) end
	if r.spam then table.insert(parts, string.format("jumped for %.2fs (%d jumps)", r.spam, r.jumps or 0)) end
	if r.fling then
		table.insert(parts, string.format("flung %.0f up / %.0f out", r.fling.Y,
			Vector3.new(r.fling.X, 0, r.fling.Z).Magnitude))
	end
	if r.took then table.insert(parts, string.format("in %.2fs", r.took)) end
	return table.concat(parts, ", ")
end

function F.saveRecipe(key, recipe, label)
	if not learning or not key then return end
	local memory = linkMemory[key]
	if not memory then return end
	local old = memory.recipe
	if old and old.took and recipe.took and recipe.took > old.took * 1.05 then return end
	memory.recipe = recipe
	print(string.format("[Moving cool] %s worked - recipe: %s", label, F.recipeText(recipe)))
end

local bombLabelFor = nil
local scoreLabelFor = nil
local currentMethodLabel = "Route: off"

local function setMethod(label)
	print("[Moving cool] " .. label)
	currentMethodLabel = label
	pendingStatus = true
end

local function buildStatusText()
	local bombStr = bombLabelFor and bombLabelFor() or "Bomb: waiting for the next pass"
	local scoreStr = scoreLabelFor and scoreLabelFor() or "Score: 0 pts"
	return currentMethodLabel .. "\n" .. bombStr .. "\n" .. scoreStr
end

local methodConnection = RunService.Heartbeat:Connect(function()
	local combined = buildStatusText()
	if statusParagraph and combined ~= lastStatusLabel then
		lastStatusLabel = combined
		pendingStatus = nil
		local ok, err = pcall(function()
			statusParagraph:Set({
				Title = "Live Status",
				Content = combined,
			})
		end)
		if not ok then
			warn("Couldn't update status:", err)
		end
	end
end)

local markerFolder = nil
local pathMarkers = {}
local mapping = false
local retreatFrom, retreatUntil = nil, 0
local pendingHit, pendingHitAt = nil, 0
local wasHolding = false

local manualBudget, autoSpeed, autoBudget = 6, true, 4
local mapVersion, mapDirty, lastBump = 0, false, 0
local cache = nil
local mapConnections, partConnections = {}, {}

local function getLiveCharacter()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local rootPart = humanoid and humanoid.RootPart
	if rootPart and canKeepWalking(character, humanoid, rootPart) then
		return character, humanoid, rootPart
	end
	return nil
end

local function getPlayerCharacter(p)
	return p.Character or workspace:FindFirstChild(p.Name)
end

local function hasTimeBomb(character)
	local tool = character and character:FindFirstChild("TimeBomb")
	return tool ~= nil and tool:IsA("Tool")
end

-- ---------- Round state ----------

local bombRemotes = game:GetService("ReplicatedStorage"):FindFirstChild("BombRemotes")
local bombState = { known = false, holderId = nil, holderName = nil, endsAt = 0 }
local roundConnections = {}
local onBombChanged = nil

local function bombSecondsLeft()
	return math.max(bombState.endsAt - os.clock(), 0)
end

local function roundActive()
	return not bombState.known or bombState.holderId ~= nil
end

bombLabelFor = function()
	if not bombState.known then return "Bomb: waiting for the next pass" end
	if not bombState.holderId then return "Bomb: between rounds" end
	local who = bombState.holderId == player.UserId and "YOU"
		or tostring(bombState.holderName)
	return string.format("Bomb: %s (%ds left)", who, math.ceil(bombSecondsLeft()))
end

if bombRemotes then
	local ownerChanged = bombRemotes:FindFirstChild("BombOwnerChanged")
	local timerSync = bombRemotes:FindFirstChild("TimerSync")
	if ownerChanged then
		table.insert(roundConnections, ownerChanged.OnClientEvent:Connect(function(userId, name, seconds)
			local previous, left = bombState.holderId, bombSecondsLeft()
			bombState.known = true
			bombState.holderId, bombState.holderName = userId, name
			bombState.endsAt = os.clock() + (tonumber(seconds) or 15)
			if onBombChanged then onBombChanged(previous, left) end
		end))
	end
	local bombExplode = bombRemotes:FindFirstChild("BombExplode")
	if bombExplode then
		table.insert(roundConnections, bombExplode.OnClientEvent:Connect(function(userId)
			bombState.explodedId, bombState.explodedAt = userId, os.clock()
		end))
	end
	if timerSync then
		table.insert(roundConnections, timerSync.OnClientEvent:Connect(function(seconds)
			if tonumber(seconds) and seconds >= 0 then
				bombState.endsAt = os.clock() + seconds
			end
		end))
	end
end

local function activeMap()
	return workspace:FindFirstChild("ActiveMap")
end

local function isInvisible(part)
	return part:IsA("BasePart") and part.Transparency >= 0.95
end

local function flatten(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function legLength(humanoid, rootPart)
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		return humanoid.HipHeight + rootPart.Size.Y / 2
	end
	return 3
end

-- ---------- Target selection ----------

local function findOtherRoot(onlyBombHolder)
	local _, _, myRoot = getLiveCharacter()
	if not myRoot then return nil end
	local best, bestDist = nil, math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			local char = getPlayerCharacter(p)
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0
				and (not onlyBombHolder or hasTimeBomb(char))
			then
				local offset = hrp.Position - myRoot.Position
				local d = flatten(offset).Magnitude + math.abs(offset.Y) * K.HEIGHT_WEIGHT
				if d < bestDist then
					best, bestDist = hrp, d
				end
			end
		end
	end
	return best
end

local function someoneNear(rootPart, radius)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			local char = getPlayerCharacter(p)
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and (hrp.Position - rootPart.Position).Magnitude < radius then
				return true
			end
		end
	end
	return false
end

local function currentObjective()
	local character = getLiveCharacter()
	if not character or not roundActive() then return nil end
	if hasTimeBomb(character) then
		return findOtherRoot(false), false
	end
	return findOtherRoot(true), true
end

-- ---------- Visuals ----------

local function clearMarkers()
	if markerFolder then
		markerFolder:Destroy()
		markerFolder = nil
	end
end

local markerTemplate = Instance.new("Part")
markerTemplate.Anchored = true
markerTemplate.CanCollide = false
markerTemplate.CanQuery = false
markerTemplate.CanTouch = false
markerTemplate.CastShadow = false
markerTemplate.Material = Enum.Material.Neon
markerTemplate.Transparency = 0.4
markerTemplate.Size = Vector3.new(0.45, 0.1, 0.45)

local function marker(position, color, size)
	if not showScan or not markerFolder then return nil end
	local part = markerTemplate:Clone()
	part.Color = color
	if size then part.Size = size end
	part.Position = position + Vector3.new(0, 0.15, 0)
	part.Parent = markerFolder
	return part
end

-- ---------- Map change watcher ----------

local function isMapPart(part)
	if not part:IsA("BasePart") or part:IsA("Terrain") then return false end
	if workspace.CurrentCamera and part:IsDescendantOf(workspace.CurrentCamera) then
		return false
	end
	local map = activeMap()
	if map and not part:IsDescendantOf(map) then return false end
	local node = part.Parent
	while node and node ~= workspace do
		if node:IsA("Tool") or node:IsA("Accoutrement") then return false end
		if node:IsA("Model") and (node:FindFirstChildOfClass("Humanoid")
			or Players:GetPlayerFromCharacter(node))
		then
			return false
		end
		node = node.Parent
	end
	return true
end

local function watchPart(part)
	if partConnections[part] or not isMapPart(part) then return end
	local list = {}
	for _, property in ipairs({ "CFrame", "Size", "CanCollide", "Anchored", "AssemblyLinearVelocity" }) do
		table.insert(list, part:GetPropertyChangedSignal(property):Connect(function()
			if (property == "CanCollide" or part.CanCollide)
				and (property == "Anchored" or part.Anchored)
				and isMapPart(part)
			then
				mapDirty = true
			end
		end))
	end
	partConnections[part] = list
end

local function unwatchPart(part)
	local list = partConnections[part]
	if list then
		for _, connection in ipairs(list) do
			connection:Disconnect()
		end
		partConnections[part] = nil
	end
end

local function startWatching()
	cache = nil
	table.insert(mapConnections, workspace.DescendantAdded:Connect(function(item)
		if isMapPart(item) then
			watchPart(item)
			if item.CanCollide and item.Anchored then mapDirty = true end
		end
	end))
	table.insert(mapConnections, workspace.DescendantRemoving:Connect(function(item)
		if partConnections[item] then
			if item.CanCollide and item.Anchored and isMapPart(item) then
				mapDirty = true
			end
			unwatchPart(item)
		end
	end))
	for _, item in ipairs((activeMap() or workspace):GetDescendants()) do
		watchPart(item)
	end

	for _, name in ipairs({ "MapChanged", "MapTransition" }) do
		local remote = bombRemotes and bombRemotes:FindFirstChild(name)
		if remote then
			table.insert(mapConnections, remote.OnClientEvent:Connect(function()
				mapDirty, lastBump = true, 0
				task.delay(1.5, function()
					for _, item in ipairs((activeMap() or workspace):GetDescendants()) do
						watchPart(item)
					end
					mapDirty, lastBump = true, 0
				end)
			end))
		end
	end
end

local function stopWatching()
	for _, connection in ipairs(mapConnections) do
		connection:Disconnect()
	end
	table.clear(mapConnections)
	for part in pairs(partConnections) do
		unwatchPart(part)
	end
	cache, mapDirty = nil, false
end

local function applyMapChanges()
	if mapDirty and os.clock() - lastBump > 1 then
		mapDirty, lastBump = false, os.clock()
		mapVersion += 1
		cache = nil
	end
end

-- ---------- Scan speed ----------

local normalFrame = 1 / 60
local smoothFrame = 1 / 60
local scanning = false

local speedConnection = RunService.Heartbeat:Connect(function(dt)
	smoothFrame += (dt - smoothFrame) * 0.2
	if not (scanning or mapping) then
		normalFrame += (math.clamp(dt, 1 / 240, 1 / 30) - normalFrame) * 0.05
	elseif smoothFrame > normalFrame * 1.2 then
		autoBudget = math.max(MIN_BUDGET, autoBudget * 0.85)
	else
		autoBudget = math.min(MAX_BUDGET, autoBudget + 0.75)
	end
end)

local function frameBudget()
	return (autoSpeed and autoBudget or manualBudget) / 1000
end

-- ---------- Priority queue ----------

local function push(heap, node, priority)
	table.insert(heap, { node = node, p = priority })
	local i = #heap
	while i > 1 do
		local parent = i // 2
		if heap[parent].p <= heap[i].p then break end
		heap[parent], heap[i] = heap[i], heap[parent]
		i = parent
	end
end

local function pop(heap)
	local top = heap[1]
	if not top then return nil end
	local last = table.remove(heap)
	if #heap > 0 then
		heap[1] = last
		local i = 1
		while true do
			local l, r, small = i * 2, i * 2 + 1, i
			if heap[l] and heap[l].p < heap[small].p then small = l end
			if heap[r] and heap[r].p < heap[small].p then small = r end
			if small == i then break end
			heap[small], heap[i] = heap[i], heap[small]
			i = small
		end
	end
	return top.node
end

-- ---------- World queries ----------

local function makeContext(humanoid, rootPart)
	local ignore = {}
	if markerFolder then table.insert(ignore, markerFolder) end
	for _, p in ipairs(Players:GetPlayers()) do
		local char = getPlayerCharacter(p)
		if char then table.insert(ignore, char) end
	end

	local map = activeMap()
	local filterType = map and Enum.RaycastFilterType.Include or Enum.RaycastFilterType.Exclude
	local filter = map and { map } or ignore

	local ray = RaycastParams.new()
	ray.FilterType = filterType
	ray.FilterDescendantsInstances = filter
	ray.RespectCanCollide = true

	local overlap = OverlapParams.new()
	overlap.FilterType = filterType
	overlap.FilterDescendantsInstances = filter
	overlap.RespectCanCollide = true

	ray.CollisionGroup = rootPart.CollisionGroup
	overlap.CollisionGroup = rootPart.CollisionGroup

	local gravity = workspace.Gravity
	local velocity = humanoid.UseJumpPower and humanoid.JumpPower
		or math.sqrt(2 * gravity * humanoid.JumpHeight)

	return {
		ray = ray,
		overlap = overlap,
		gravity = gravity,
		velocity = velocity,
		jumpHeight = velocity * velocity / (2 * gravity),
		speed = math.max(humanoid.WalkSpeed, 1),
		legs = legLength(humanoid, rootPart),
		minNormal = math.cos(math.rad(math.min(humanoid.MaxSlopeAngle, K.MAX_SLOPE))),
	}
end

local function steepness(normal)
	return math.sqrt(math.max(1 - normal.Y * normal.Y, 0)) / math.max(normal.Y, 0.2)
end

local function slopeLift(rise)
	return math.min(rise * 1.2, 3)
end

local bodyProbe = Instance.new("Part")
bodyProbe.Name = "BrNHubProbe"
bodyProbe.Anchored = true
bodyProbe.CanCollide = false
bodyProbe.CanQuery = false
bodyProbe.CanTouch = false
bodyProbe.Transparency = 1
bodyProbe.Size = Vector3.new(1.6, 3.6, 1.6)

local function bodyFits(ctx, foot, lift)
	local box = CFrame.new(foot + Vector3.new(0, 3.1 + (lift or 0), 0))
	if #workspace:GetPartBoundsInBox(box, bodyProbe.Size, ctx.overlap) == 0 then
		return true
	end
	bodyProbe.CFrame = box
	return #workspace:GetPartsInPart(bodyProbe, ctx.overlap) == 0
end

local function sweepClear(ctx, a, b, lift)
	local up = Vector3.new(0, 2.9 + (lift or 0), 0)
	return workspace:Blockcast(CFrame.new(a + up), Vector3.new(1.5, 3.4, 1.5), b - a, ctx.ray) == nil
end

local function surfaceAt(ctx, x, z, topY, depth)
	local hit = workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -depth, 0), ctx.ray)
	if hit and hit.Normal.Y >= ctx.minNormal
		and not isInvisible(hit.Instance)
		and bodyFits(ctx, hit.Position, slopeLift(steepness(hit.Normal)))
	then
		return hit.Position, hit
	end
	return nil
end

local function airTimeFor(ctx, dy)
	local v, g = ctx.velocity, ctx.gravity
	return (v + math.sqrt(math.max(v * v - 2 * g * dy, 0))) / g
end

local function jumpClear(ctx, from, to)
	local dy = to.Y - from.Y
	if dy > ctx.jumpHeight - 0.4 then return false end
	local v, g = ctx.velocity, ctx.gravity
	local airTime = airTimeFor(ctx, dy)
	local flat = flatten(to - from)
	if flat.Magnitude > math.max(ctx.speed, K.REACH_SPEED) * airTime * 0.85 then
		return false
	end

	local previous = from
	for i = 1, 10 do
		local t = airTime * i / 10
		local point = from + flat * (i / 10) + Vector3.new(0, v * t - g * t * t / 2, 0)
		if not sweepClear(ctx, previous, point) then return false end
		previous = point
	end
	return true
end

-- ---------- Trajectory prediction ----------

local function launchModel(ctx, kind)
	local c = calibration[kind]
	local vy = ctx.velocity * math.clamp(c and c.vy or 1, 0.7, 1.3)
	local hs = ctx.speed * math.clamp(c and c.h or 1, 0.6, 1.3)
	return vy, hs
end

local function arcGood(ctx, kind, from, velocity, to, carry)
	local vy, hs = launchModel(ctx, kind)
	local g = ctx.gravity
	local dy = to.Y - from.Y
	if vy * vy < 2 * g * (dy + 0.3) then
		return false, "target too high"
	end
	local tLand = (vy + math.sqrt(vy * vy - 2 * g * dy)) / g
	local flat = flatten(to - from)
	local dist = flat.Magnitude
	if dist < 0.3 then return true end
	local dir = flat.Unit

	local top = math.max(hs + (carry or 0), 1)
	local v0 = math.clamp(flatten(velocity):Dot(dir), -top, top)
	local function covered(t)
		local ramp = (top - v0) / K.AIR_ACCEL
		if t <= ramp then
			return v0 * t + K.AIR_ACCEL * t * t / 2
		end
		return v0 * ramp + K.AIR_ACCEL * ramp * ramp / 2 + top * (t - ramp)
	end
	if covered(tLand) < dist - 0.5 then
		return false, "would fall short"
	end

	local up = Vector3.new(0, 1, 0)
	local previous = from
	for i = 1, 12 do
		local t = tLand * i / 12
		local along = math.min(dist * t / tLand, covered(t))
		local point = from + dir * along + up * (vy * t - g * t * t / 2)
		if not sweepClear(ctx, previous, point) then
			return false, "arc blocked"
		end
		previous = point
	end
	return true
end

local function launchSpot(ctx, foot, dir)
	local up = Vector3.new(0, 1, 0)
	local function ground(d)
		local hit = workspace:Raycast(foot + dir * d + up * 1.5, -up * 4, ctx.ray)
		return hit ~= nil and hit.Position.Y > foot.Y - 1.2
	end

	local edge, behind
	for d = 0.25, K.EDGE_LOOK, 0.25 do
		if not ground(d) then
			edge = d
			break
		end
	end
	local chest = foot + up * 1.2
	local wall = workspace:Raycast(chest, dir * K.EDGE_LOOK, ctx.ray)
	if wall then
		local d = math.max((wall.Position - chest).Magnitude - 0.8, 0)
		if not edge or d < edge then edge = d end
	end
	for d = 0.25, K.NARROW_SPOT, 0.25 do
		if not ground(-d) then
			behind = d
			break
		end
	end
	return edge, behind ~= nil and edge ~= nil and behind + edge <= K.NARROW_SPOT
end

local function walkLineOk(ctx, a, b)
	if not sweepClear(ctx, a, b) then return false end
	local delta = b - a
	local steps = math.max(math.ceil(delta.Magnitude / 1.5), 1)
	for i = 1, steps - 1 do
		local point = a + delta * (i / steps)
		local hit = workspace:Raycast(point + Vector3.new(0, 1.5, 0),
			Vector3.new(0, -4, 0), ctx.ray)
		if not hit or math.abs(hit.Position.Y - point.Y) > 0.8
			or hit.Normal.Y < ctx.minNormal
		then
			return false
		end
	end
	return true
end

local function smoothRoute(ctx, list)
	if #list < 3 then return list end

	local function plain(node)
		return not node.climb and not node.belt and (node.rise or 0) <= 0.25
			and not hazardous(node.key)
	end

	local out = { list[1] }
	local i = 1
	while i < #list do
		local anchor = list[i]
		local reach = i + 1
		if plain(anchor) then
			for j = i + 2, math.min(i + K.PULL_LOOKAHEAD, #list) do
				local node, middle = list[j], list[j - 1]
				if node.kind ~= "walk" or middle.kind ~= "walk"
					or not plain(node) or not plain(middle)
					or math.abs(node.pos.Y - anchor.pos.Y) > K.PULL_LEVEL
					or math.abs(middle.pos.Y - anchor.pos.Y) > K.PULL_LEVEL
				then
					break
				end
				if walkLineOk(ctx, anchor.pos, node.pos) then
					reach = j
				end
			end
		end
		table.insert(out, list[reach])
		i = reach
	end
	return out
end

local function predictPosition(targetRoot)
	local _, humanoid, rootPart = getLiveCharacter()
	if not rootPart then return targetRoot.Position end

	local current = targetRoot.Position
	local velocity = flatten(targetRoot.AssemblyLinearVelocity)
	if velocity.Magnitude < 1 then return current end

	local lead = math.min(
		(current - rootPart.Position).Magnitude / math.max(humanoid.WalkSpeed, 1),
		K.MAX_PREDICT
	)
	local ctx = makeContext(humanoid, rootPart)
	local foot = current - Vector3.new(0, 3, 0)

	for _, fraction in ipairs({ 1, 0.75, 0.5, 0.25 }) do
		local offset = velocity * lead * fraction
		local ahead = foot + offset
		if sweepClear(ctx, foot, ahead)
			and workspace:Raycast(ahead + Vector3.new(0, 2, 0),
				Vector3.new(0, -8, 0), ctx.ray)
		then
			return current + offset
		end
	end
	return current
end

local function scanTrusses(ctx)
	local columns = {}
	for _, part in ipairs((activeMap() or workspace):GetDescendants()) do
		if part:IsA("TrussPart") and part.CanCollide then
			local cf, half = part.CFrame, part.Size / 2
			local axes = {
				{ cf.RightVector, half.X },
				{ cf.UpVector, half.Y },
				{ cf.LookVector, half.Z },
			}
			local height = 0
			for _, a in ipairs(axes) do
				height += math.abs(a[1].Y) * a[2]
			end
			for _, a in ipairs(axes) do
				if math.abs(a[1].Y) < 0.3 then
					for _, sign in ipairs({ 1, -1 }) do
						local normal = flatten(a[1] * sign).Unit
						local base = part.Position + normal * (a[2] + 1)
						local column: {any} = {}
						local y = part.Position.Y - height
						while y <= part.Position.Y + height + 2 do
							local foot = Vector3.new(base.X, y, base.Z)
							if bodyFits(ctx, foot - Vector3.new(0, 0.5, 0)) then
								table.insert(column, {
									pos = foot, climb = true, face = -normal, up = {},
								})
							else
								table.insert(column, false)
							end
							y += 1
						end
						table.insert(columns, column)
					end
				end
			end
		end
	end

	local list = {}
	for _, column in ipairs(columns) do
		for i, node in ipairs(column) do
			if node then
				table.insert(list, node)
				if column[i + 1] then
					table.insert(node.up, column[i + 1])
				end
			end
		end
	end
	local byColumn = {}
	for _, node in ipairs(list) do
		local key = math.floor(node.pos.X + 0.5) .. "," .. math.floor(node.pos.Z + 0.5)
		byColumn[key] = byColumn[key] or {}
		table.insert(byColumn[key], node)
	end
	for _, nodes in pairs(byColumn) do
		table.sort(nodes, function(a, b) return a.pos.Y < b.pos.Y end)
		for i = 1, #nodes - 1 do
			local low, high = nodes[i], nodes[i + 1]
			if high.pos.Y - low.pos.Y <= 2.5
				and low.face:Dot(high.face) > 0.9
				and sweepClear(ctx, low.pos, high.pos)
			then
				if not table.find(low.up, high) then
					table.insert(low.up, high)
				end
			end
		end
	end
	return list
end

-- ---------- Scanner ----------

local function bucketKey(x, z)
	return math.floor(x / 4) .. "," .. math.floor(z / 4)
end

local function newMarkers()
	clearMarkers()
	table.clear(pathMarkers)
	markerFolder = Instance.new("Folder")
	markerFolder.Name = "ScanMarkers"
	markerFolder.Parent = workspace.CurrentCamera
end

local function scanSqueezes(ctx)
	local spots = {}
	for _, part in ipairs((activeMap() or workspace):GetDescendants()) do
		if #spots >= 300 then break end
		if part:IsA("BasePart") and not part:IsA("TrussPart") and part.Anchored and part.CanCollide
			and part.Transparency < 0.95 and part.Size.Y <= 4
			and part.Size.X <= 12 and part.Size.Z <= 12
			and math.abs(part.CFrame.UpVector.Y) > 0.95
		then
			local cf, size = part.CFrame, part.Size
			local bottom = part.Position.Y - size.Y / 2
			for _, axis in ipairs({ { cf.RightVector, size.X / 2 }, { cf.LookVector, size.Z / 2 } }) do
				local normal = flatten(axis[1])
				if normal.Magnitude > 0.5 then
					normal = normal.Unit
					for _, sign in ipairs({ 1, -1 }) do
						local n = normal * sign
						local edge = part.Position + n * axis[2]
						local inside = edge - n * 0.6
						local under = workspace:Raycast(Vector3.new(inside.X, bottom - 0.05, inside.Z),
							Vector3.new(0, -8, 0), ctx.ray)
						local gap = under and bottom - under.Position.Y
						if gap and gap >= K.SQUEEZE_GAP_MIN and gap <= K.SQUEEZE_GAP_MAX
							and not isInvisible(under.Instance)
						then
							local floorY = under.Position.Y
							local edgeFoot = Vector3.new(edge.X, floorY, edge.Z)
							local runFrom = edgeFoot + n * K.SQUEEZE_RUNUP
							local ground = workspace:Raycast(runFrom + Vector3.new(0, 1.5, 0),
								Vector3.new(0, -3, 0), ctx.ray)
							if ground and math.abs(ground.Position.Y - floorY) < 0.6
								and sweepClear(ctx, runFrom, edgeFoot + n * 1.2)
							then
								table.insert(spots, {
									edge = edgeFoot, n = n, part = part,
									key = "squeeze|" .. spotKey(edgeFoot) .. string.format(">%d,%d",
										math.floor(n.X * 10 + 0.5), math.floor(n.Z * 10 + 0.5)),
								})
							end
						end
					end
				end
			end
		end
	end
	if #spots > 0 then
		print(string.format("[Moving cool] %d squeeze-fling edges on this map", #spots))
	end
	return spots
end

local function getCache(ctx)
	local physics = string.format("%.0f/%.0f/%.2f", ctx.velocity, ctx.gravity, gridSize)
	if cache and cache.physics == physics and cache.version == mapVersion then
		return cache
	end

	newMarkers()
	local fresh = {
		physics = physics, version = mapVersion,
		grid = {}, trusses = {}, queue = {}, head = 1, maxBelt = 0,
		surf = {},
	}
	for _, node in ipairs(scanTrusses(ctx)) do
		local key = bucketKey(node.pos.X, node.pos.Z)
		fresh.trusses[key] = fresh.trusses[key] or {}
		table.insert(fresh.trusses[key], node)
		table.insert(fresh.queue, node)
	end
	fresh.squeezes = scanSqueezes(ctx)
	cache = fresh
	return fresh
end

local function setSurface(data, node, hit)
	if not hit then return end
	node.rise = steepness(hit.Normal)
	local part = hit.Instance
	if part:IsA("BasePart") and part.Anchored then
		local velocity = part:GetVelocityAtPosition(hit.Position)
		if velocity.Magnitude > 0.5 then
			node.belt = velocity - hit.Normal * velocity:Dot(hit.Normal)
			data.maxBelt = math.max(data.maxBelt, node.belt.Magnitude)
		end
	end
end

local function gridNode(data, pos, hit)
	local key = math.floor(pos.X / gridSize + 0.5) .. "," .. math.floor(pos.Z / gridSize + 0.5)
	local column = data.grid[key]
	if not column then
		column = {}
		data.grid[key] = column
	end
	for _, node in ipairs(column) do
		if math.abs(node.pos.Y - pos.Y) < math.min(1, gridSize * 2) then
			if node.rise == nil then setSurface(data, node, hit) end
			return node
		end
	end
	local node = { pos = pos }
	setSurface(data, node, hit)
	table.insert(column, node)
	table.insert(data.queue, node)
	return node
end

local function expand(ctx, data, node)
	local links = {}
	local pos = node.pos
	local function link(to, kind, penalty)
		to.reached = to.reached or kind
		local need = 0
		if kind == "jump" or kind == "leap" then
			need = flatten(to.pos - pos).Magnitude
				/ (airTimeFor(ctx, to.pos.Y - pos.Y) * 0.85)
		end
		table.insert(links, { to = to, kind = kind, penalty = penalty or 0, need = need })
	end

	local function tryJumps(kind)
		local reach = math.max(ctx.speed, K.REACH_SPEED)
			* (2 * ctx.velocity / ctx.gravity + 0.4)
		for i = 0, JUMP_ANGLES - 1 do
			local angle = i / JUMP_ANGLES * math.pi * 2
			local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local seen = {}
			for d = 2, reach, math.max(gridSize, 0.5) do
				local x = snap(pos.X + dir.X * d)
				local z = snap(pos.Z + dir.Z * d)
				local land, landHit = surfaceAt(ctx, x, z,
					pos.Y + ctx.jumpHeight + 0.5, ctx.jumpHeight + K.MAX_DROP)
				local height = land and math.floor(land.Y + 0.5)
				if not land then
					table.clear(seen)
				end
				if land and not seen[height] and (node.climb or math.abs(land.Y - pos.Y) > K.STEP_UP
					or not sweepClear(ctx, pos, land)
					or not workspace:Raycast((pos + land) / 2 + Vector3.new(0, 1, 0),
						Vector3.new(0, -4, 0), ctx.ray))
					and jumpClear(ctx, pos, land)
				then
					link(gridNode(data, land, landHit), kind, 0.1)
					seen[height] = true
				end
			end
		end
	end

	local function tryDrops()
		for i = 0, JUMP_ANGLES - 1 do
			local angle = i / JUMP_ANGLES * math.pi * 2
			local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
			for d = 2, 6, math.max(gridSize, 0.5) do
				local x = snap(pos.X + dir.X * d)
				local z = snap(pos.Z + dir.Z * d)
				local land, hit = surfaceAt(ctx, x, z, pos.Y + 0.5, K.MAX_DROP)
				if land and pos.Y - land.Y > K.STEP_DOWN then
					local over = Vector3.new(land.X, pos.Y, land.Z)
					if sweepClear(ctx, pos, over) and sweepClear(ctx, over, land) then
						link(gridNode(data, land, hit), "drop", 0.05)
						break
					end
				end
			end
		end
	end

	local function tryLedges()
		local up = Vector3.new(0, 1, 0)
		local reach = ctx.speed * airTimeFor(ctx, 0) * 0.85
		local done = {}
		for i = 0, JUMP_ANGLES - 1 do
			local angle = i / JUMP_ANGLES * math.pi * 2
			local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
			for d = 1, math.floor(reach) do
				local point = pos + dir * d
				local hit = workspace:Raycast(point + up * (ctx.jumpHeight + K.LEDGE_EXTRA + 0.7),
					-up * (ctx.jumpHeight + K.LEDGE_EXTRA + 0.7), ctx.ray)
				local top = hit and hit.Position.Y - pos.Y
				if hit and not isInvisible(hit.Instance) and hit.Normal.Y > 0.9
					and top > ctx.jumpHeight - 0.4
					and top <= ctx.jumpHeight + K.LEDGE_EXTRA
				then
					local under = workspace:Raycast(point + up * 1, up * (top - 1), ctx.ray)
					local bottom = under and under.Position.Y - pos.Y
					local side = bottom and workspace:Raycast(pos + up * ((top + bottom) / 2),
						dir * (d + 1), ctx.ray)
					if bottom and under.Instance == hit.Instance
						and top - bottom <= K.LEDGE_THICKNESS and bottom >= 3
						and side and side.Instance == hit.Instance
						and -side.Normal:Dot(dir) >= K.LEDGE_SQUARE
						and not done[hit.Instance]
					then
						done[hit.Instance] = true
						local square = flatten(-side.Normal).Unit
						local faceDistance = flatten(side.Position - pos):Dot(square)
						local grabDy = math.min(bottom - 2.4, ctx.jumpHeight - 0.5)
						local grab = pos + square * math.max(faceDistance - 1.05, 0.5) + up * grabDy
						local over = pos + square * (faceDistance + 1.5)
						local land, landHit = surfaceAt(ctx,
							snap(over.X), snap(over.Z),
							hit.Position.Y + 1, 2)
						if land and jumpClear(ctx, pos, grab) then
							local target = gridNode(data, land, landHit)
							target.reached = target.reached or "ledge"
							table.insert(links, {
								to = target, kind = "ledge", penalty = 0.4, need = 0,
								dir = square, grabDy = grabDy,
								key = spotKey(pos) .. string.format(">%d,%d",
									math.floor(square.X * 10 + 0.5), math.floor(square.Z * 10 + 0.5)),
							})
						end
					end
					break
				elseif hit and hit.Position.Y - pos.Y > ctx.jumpHeight + K.LEDGE_EXTRA then
					break
				end
			end
		end
	end

	local function tryGrabs(kind)
		local reach = math.max(ctx.speed, K.REACH_SPEED) * (2 * ctx.velocity / ctx.gravity)
		local cells = math.ceil(reach / 4)
		for bx = -cells, cells do
			for bz = -cells, cells do
				local bucket = data.trusses[bucketKey(pos.X + bx * 4, pos.Z + bz * 4)]
				local taken = {}
				for _, t in ipairs(bucket or {}) do
					local column = t.pos.X .. "," .. t.pos.Z
					local gap = flatten(t.pos - pos).Magnitude
					if not taken[column] and gap >= 2.5 and gap <= reach
						and t.pos.Y - pos.Y > -8 and jumpClear(ctx, pos, t.pos)
					then
						taken[column] = true
						link(t, kind, 0.4)
					end
				end
			end
		end
	end

	if node.climb then
		for _, up in ipairs(node.up) do
			link(up, "climb", 0.05)
		end
		tryJumps("leap")
		tryGrabs("leap")
	else
		local edge = false
		for dx = -1, 1 do
			for dz = -1, 1 do
				if dx ~= 0 or dz ~= 0 then
					local x = snap(pos.X + dx * gridSize)
					local z = snap(pos.Z + dz * gridSize)
					local nkey = math.floor(x / gridSize + 0.5) .. "," .. math.floor(z / gridSize + 0.5)
						.. "," .. math.floor(pos.Y * 2 + 0.5)
					local cached = data.surf[nkey]
					if cached == nil then
						local p, h = surfaceAt(ctx, x, z, pos.Y + 3.5, 8)
						cached = p and { p, h } or false
						data.surf[nkey] = cached
					end
					local nextPos, nextHit
					if cached then nextPos, nextHit = cached[1], cached[2] end
					local gap = Vector3.new(x - pos.X, 0, z - pos.Z).Magnitude
					local walkable = false
					if nextPos and gap > gridSize * 0.1 and gap < gridSize * 2 then
						local rise = math.max(node.rise or 0, steepness(nextHit.Normal))
						local limit = rise * gap + 0.6
						local change = nextPos.Y - pos.Y
						local flatStep = rise < 0.1 and math.abs(change) < 0.25 and gap <= 1.5
						walkable = change <= math.max(K.STEP_UP, limit)
							and -change <= math.max(K.STEP_DOWN, limit)
							and (flatStep or sweepClear(ctx, pos, nextPos, slopeLift(rise)))
					end
					if walkable then
						link(gridNode(data, nextPos, nextHit), "walk")
					else
						edge = true
					end
				end
			end
		end
		local period = math.max(math.floor(2 / gridSize + 0.5), 1)
		local sampled = math.floor(pos.X / gridSize + 0.5) % period == 0
			and math.floor(pos.Z / gridSize + 0.5) % period == 0
		if edge or sampled or node.belt then
			tryJumps("jump")
			tryLedges()
		end
		if edge or node.belt then
			tryGrabs("jump")
			tryDrops()
		end
		for bx = -1, 1 do
			for bz = -1, 1 do
				local bucket = data.trusses[bucketKey(pos.X + bx * 4, pos.Z + bz * 4)]
				for _, t in ipairs(bucket or {}) do
					local rise = t.pos.Y - pos.Y
					if rise > -1 and rise < ctx.jumpHeight - 0.5
						and flatten(t.pos - pos).Magnitude < 2.5
						and sweepClear(ctx, pos + Vector3.new(0, math.max(rise, 0), 0), t.pos)
					then
						link(t, "mount", 0.2)
					end
				end
			end
		end
	end

	node.links = links
end

local function drawSpot(node)
	if node.drawn or not showScan or not markerFolder then return end
	node.drawn = true
	local jumpedTo = node.reached == "jump" or node.reached == "leap"
		or node.reached == "drop"
	local size = math.clamp(0.45 * gridSize, 0.12, 0.45)
	marker(node.pos, node.climb and COLORS.climb
		or jumpedTo and COLORS.jump
		or COLORS.walk, Vector3.new(size, 0.1, size))
end

local function mapper(mySession)
	local lastGroundAt = 0
	while enabled and session == mySession do
		applyMapChanges()
		local _, humanoid, rootPart = getLiveCharacter()
		mapping = false

		if rootPart and not scanning then
			local ok, err = pcall(function()
				local ctx = makeContext(humanoid, rootPart)
				local data = getCache(ctx)
				if humanoid.FloorMaterial ~= Enum.Material.Air
					and os.clock() - lastGroundAt > 0.25
				then
					lastGroundAt = os.clock()
					local ground, hit = surfaceAt(ctx,
						snap(rootPart.Position.X),
						snap(rootPart.Position.Z),
						rootPart.Position.Y - ctx.legs + 2, 5)
					if ground then gridNode(data, ground, hit) end
				end

				data.lastProgress = data.lastProgress or os.clock()
				if data.head <= #data.queue then
					data.lastProgress = os.clock()
					data.announced = false
				elseif not data.announced and os.clock() - data.lastProgress >= SCAN_TIMEOUT then
					data.announced = true
					notify("Scan finished: nothing new to expand for 5 seconds.")
				end

				local sliceStart = os.clock()
				while data.head <= #data.queue and os.clock() - sliceStart < frameBudget() do
					mapping = true
					local node = data.queue[data.head]
					data.head += 1
					if not node.links then
						expand(ctx, data, node)
					end
					drawSpot(node)
				end
			end)
			if not ok then
				warn("Mapping failed:", err)
				task.wait(1)
			end
		end
		task.wait()
	end
	mapping = false
end

local function travelTime(ctx, from, link)
	local to = link.to
	local delta = to.pos - from.pos
	local base
	if link.kind == "ledge" then
		base = airTimeFor(ctx, link.grabDy) + K.LEDGE_CLIMB_TIME + link.penalty
	elseif link.kind == "jump" or link.kind == "leap" then
		local speed = ctx.speed
		local flatDelta = flatten(delta)
		if from.belt and flatDelta.Magnitude > 0.1 then
			speed += flatten(from.belt):Dot(flatDelta.Unit) * K.BELT_CARRY
		end
		if link.need > speed then return nil end
		base = airTimeFor(ctx, delta.Y) + link.penalty
	elseif link.kind == "drop" then
		base = flatten(delta).Magnitude / ctx.speed
			+ math.sqrt(math.max(-2 * delta.Y / ctx.gravity, 0)) + link.penalty
	else
		local speed = ctx.speed
		local belt = from.belt or to.belt
		if link.kind == "walk" and belt and delta.Magnitude > 0 then
			speed += belt:Dot(delta.Unit)
			if speed < 1 then return nil end
		end
		base = delta.Magnitude / speed + link.penalty
	end

	if link.kind == "walk" and (walkHazards <= 0 or not learning) then
		return base
	end
	return learnedCost(getLinkKey(from, link), link.kind, base)
end

local function scan(targetRoot, fleeing, mySession, deadline)
	local _, humanoid, rootPart = getLiveCharacter()
	if not rootPart then return nil, false end

	for _, part in ipairs(pathMarkers) do
		part:Destroy()
	end
	table.clear(pathMarkers)

	local ctx = makeContext(humanoid, rootPart)
	local rootPos = rootPart.Position
	local ground = workspace:Raycast(rootPos, Vector3.new(0, -ctx.legs - 2, 0), ctx.ray)
	if not ground then return nil, false end

	local sx = snap(rootPos.X)
	local sz = snap(rootPos.Z)
	local startPos, startHit = surfaceAt(ctx, sx, sz, ground.Position.Y + 2, 5)
	if not startPos then
		startPos, startHit = ground.Position, ground
	end

	local data = getCache(ctx)
	local version = mapVersion
	local start = gridNode(data, startPos, startHit)
	searchFleeing = fleeing

	local aim = fleeing and targetRoot.Position or predictPosition(targetRoot)
	local targetFoot = aim - Vector3.new(0, 3, 0)

	local function holderReach(pos)
		local gap = pos - targetFoot
		return flatten(gap).Magnitude + math.abs(gap.Y) * K.HEIGHT_WEIGHT
	end
	local startDistance = fleeing and holderReach(start.pos) or (start.pos - targetFoot).Magnitude
	local function heuristic(pos)
		if fleeing then return 0 end
		return (pos - targetFoot).Magnitude / (ctx.speed + data.maxBelt)
	end

	local cost, parent, kinds, closed = { [start] = 0 }, {}, {}, {}
	local via = {}
	local heap = {}
	push(heap, start, 0)
	local best, bestScore = start, -math.huge
	local found = false
	local sliceStart = os.clock()
	local spots = 0

	local realFoot = targetRoot.Position - Vector3.new(0, 3, 0)
	local function near(foot, pos)
		local gap = foot - pos
		return flatten(gap).Magnitude < 3 and math.abs(gap.Y) < 4
	end

	while os.clock() < deadline do
		if not enabled or session ~= mySession then return nil, false end
		if plannerReset then return nil, false end
		applyMapChanges()
		if mapVersion ~= version then return nil, false end

		local current = pop(heap)
		if not current then break end
		if not closed[current] then
			closed[current] = true
			spots += 1
			local pos = current.pos
			local distance = fleeing and holderReach(pos) or (pos - targetFoot).Magnitude
			local score
			if fleeing then
				score = distance - cost[current] * 4
			else
				local gap = targetFoot - pos
				score = -(flatten(gap).Magnitude + math.abs(gap.Y) * K.HEIGHT_WEIGHT)
			end
			if not current.climb then
				if score > bestScore then
					best, bestScore = current, score
				end
				if fleeing and distance - startDistance >= K.FLEE_GOAL then
					best, found = current, true
					break
				elseif not fleeing and (near(targetFoot, pos) or near(realFoot, pos)) then
					best, found = current, true
					break
				end
			end

			if not current.links then
				expand(ctx, data, current)
			end
			drawSpot(current)
			for _, link in ipairs(current.links) do
				local node = link.to
				local seconds = not closed[node] and travelTime(ctx, current, link)
				if seconds then
					local total = cost[current] + seconds
					if not cost[node] or total < cost[node] then
						cost[node], parent[node], kinds[node] = total, current, link.kind
						via[node] = link
						push(heap, node, total + heuristic(node.pos))
					end
				end
			end

			if os.clock() - sliceStart > frameBudget() then
				task.wait()
				sliceStart = os.clock()
			end
		end
	end

	local reason = string.format("%s, %d spots",
		found and "reached goal" or os.clock() >= deadline and "timed out"
			or "no more reachable spots", spots)

	if not found and not fleeing then
		local nearest, nearestDist = nil, math.huge
		for node in pairs(closed) do
			local d = (node.pos - realFoot).Magnitude
			if d < nearestDist then nearest, nearestDist = node, d end
		end
		local hit = workspace:Raycast(targetRoot.Position, Vector3.new(0, -12, 0), ctx.ray)
		local floor = "no ground within 12 studs (enemy in the air?)"
		if hit then
			floor = string.format("%s normalY=%.2f bodyFits=%s",
				hit.Instance:GetFullName(), hit.Normal.Y,
				tostring(bodyFits(ctx, hit.Position, slopeLift(steepness(hit.Normal)))))
		end
		if nearest then
			local gap = realFoot - nearest.pos
			print(string.format(
				"[Moving cool] enemy unreached: closest explored spot is %.1f flat / %.1f up (reached by %s). Enemy floor: %s",
				flatten(gap).Magnitude, gap.Y, tostring(kinds[nearest] or "start"), floor))
		end
	end

	if fleeing and not found and os.clock() < deadline then
		found = true
		reason ..= ", best escape on the map"
	end

	if fleeing and holderReach(best.pos) - startDistance >= 15 then
		found = true
	end
	if best == start and fleeing and found then
		return nil, true, reason .. ", already on the safest spot"
	end
	if best == start then return nil, false, reason .. ", never left start" end

	local result = {}
	local node = best
	while node do
		local link, from = via[node], parent[node]
		table.insert(result, 1, {
			pos = node.pos, face = node.face, climb = node.climb, kind = kinds[node],
			rise = node.rise, belt = node.belt, link = link,
			key = link and from and getLinkKey(from, link),
			canUp = node.climb and node.up ~= nil and #node.up > 0,
		})
		local dot = marker(node.pos + Vector3.new(0, 0.1, 0), COLORS.path)
		if dot then table.insert(pathMarkers, dot) end
		node = from
	end
	local pulled, smoothed = pcall(smoothRoute, ctx, result)
	if pulled then result = smoothed end
	return result, found, reason
end

-- ---------- PathfindingService fallback ----------

local function serviceRoute(targetRoot, fleeing)
	local _, humanoid, rootPart = getLiveCharacter()
	if not rootPart then return nil end
	local from = rootPart.Position
	local ctx = makeContext(humanoid, rootPart)

	local goals = {}
	if not fleeing then
		goals[1] = predictPosition(targetRoot)
		goals[2] = targetRoot.Position
	else
		local spots = {}
		for _, d in ipairs({ 60, 35, 18 }) do
			for a = 0, 345, 15 do
				local dir = CFrame.Angles(0, math.rad(a), 0).LookVector
				local origin = from + dir * d + Vector3.new(0, 10, 0)
				local hit = workspace:Raycast(origin, Vector3.new(0, -60, 0), ctx.ray)
				for _ = 1, 3 do
					if not (hit and isInvisible(hit.Instance)) then break end
					local below = hit.Position - Vector3.new(0, 0.05, 0)
					hit = workspace:Raycast(below, Vector3.new(0, below.Y - origin.Y - 60, 0), ctx.ray)
				end
				if hit then
					table.insert(spots, hit.Position)
				end
			end
		end
		local bomb = targetRoot.Position
		table.sort(spots, function(a, b)
			return (a - bomb).Magnitude > (b - bomb).Magnitude
		end)
		for i = 1, math.min(#spots, 4) do
			goals[i] = spots[i]
		end
	end

	for _, goal in ipairs(goals) do
		local path = PathfindingService:CreatePath({
			AgentRadius = 2,
			AgentHeight = 5,
			AgentCanJump = true,
			AgentCanClimb = true,
			WaypointSpacing = 4,
		})
		local ok = pcall(function()
			path:ComputeAsync(from, goal)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			local result = {}
			for _, wp in ipairs(path:GetWaypoints()) do
				table.insert(result, {
					pos = wp.Position,
					kind = wp.Action == Enum.PathWaypointAction.Jump and "jump" or "walk",
				})
			end
			if #result > 1 then
				local pulled, smoothed = pcall(smoothRoute, ctx, result)
				return pulled and smoothed or result
			end
		end
	end
	return nil
end

-- ---------- Following the route ----------

local function release()
	if heldHumanoid then
		heldHumanoid:Move(Vector3.zero)
		heldHumanoid.AutoRotate = true
		heldHumanoid = nil
		controls:Enable()
	end
end

local function setStep(index)
	routeIndex, stepStarted, jumped = index, os.clock(), false
	stuckSince, stuckNoted = nil, false
	gateStarted, leapHeight = nil, nil
end

local function nearestStep(list)
	local _, humanoid, rootPart = getLiveCharacter()
	if not rootPart then return 2 end
	local foot = rootPart.Position - Vector3.new(0, legLength(humanoid, rootPart), 0)
	local best, bestDist = 2, math.huge
	for i = 2, math.min(#list, 12) do
		local node = list[i]
		local d = (node.pos - foot).Magnitude
		if d < bestDist then best, bestDist = i, d end
		if node.kind ~= "walk" then break end
	end
	return best
end

local function remainingRoute(foot)
	local node = route and route[routeIndex]
	if not node then return nil end
	local total = (node.pos - foot).Magnitude
	for i = routeIndex + 1, #route do
		total += (route[i].pos - route[i - 1].pos).Magnitude
	end
	return total
end

local shiftlockTurning = true

local function face(humanoid, rootPart, direction)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if not shiftlockTurning or flat.Magnitude < 0.1 then
		humanoid.AutoRotate = true
		return
	end
	humanoid.AutoRotate = false
	local position = rootPart.Position
	rootPart.CFrame = CFrame.lookAt(position, position + flat.Unit)
end

-- ---------- Watching what really happens ----------

local flight = nil
local trussRun = nil
local lastGroundY, groundedSince = nil, nil
local lastGrab, wasClimbing = nil, false

local function launchJump(humanoid, node, foot, distance, forced, why, info)
	if node.kind ~= "leap" then humanoid.Jump = true end
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	jumped, stepStarted = true, os.clock()
	local gravity = workspace.Gravity
	flight = {
		kind = node.kind, key = node.key, launchAt = os.clock(),
		launchY = foot.Y, maxY = foot.Y, maxH = 0, distance = distance,
		forced = forced, why = why,
		vy0 = humanoid.UseJumpPower and humanoid.JumpPower
			or math.sqrt(2 * gravity * humanoid.JumpHeight),
		speed = math.max(humanoid.WalkSpeed, 1),
		info = info or {},
		height = trussRun and (foot.Y - trussRun.floorY) or nil,
	}
	if node.kind == "leap" and trussRun then
		trussRun.leapAt = os.clock()
	end
	vprint(string.format("%s launched%s: %.1f studs across, %.1f up",
		node.kind, forced and (" anyway (" .. tostring(why) .. ")") or " on a good arc",
		distance, node.pos.Y - foot.Y))
end

local function finishFlight(worked, why, change, landFoot)
	local f = flight
	flight = nil
	if not f then return end
	local took = os.clock() - f.launchAt
	local info = f.info or {}
	if worked then
		recordOutcome(f.key, true, took)
		F.adjustLead(f.key, f.kind, info.tLead, 0)
		F.saveRecipe(f.key, {
			angle = info.dir and math.deg(math.atan2(info.dir.X, info.dir.Z)) or nil,
			pos = info.pos, edge = info.edge, narrow = info.narrow, speed = info.along,
			lead = info.tLead, took = took, rise = f.maxY - f.launchY, land = landFoot,
			grab = f.grab, height = f.height,
		}, f.kind)
		if not f.crowded and learning then
			local c = calibration[f.kind] or {}
			if f.kind == "leap" then
				local rise = f.maxY - f.launchY
				if rise > 0.5 then
					local ratio = math.sqrt(2 * workspace.Gravity * rise) / math.max(f.vy0, 1)
					c.vy = (c.vy or 1) * 0.7 + ratio * 0.3
				end
			end
			if f.distance > 4 and f.maxH > 1 then
				c.h = (c.h or 1) * 0.7 + (f.maxH / f.speed) * 0.3
			end
			if f.forced and f.why == "would fall short" then
				c.h = math.min((c.h or 1) * 1.05, 1.3)
			elseif f.forced and f.why == "target too high" then
				c.vy = math.min((c.vy or 1) * 1.05, 1.3)
			end
			calibration[f.kind] = c
		end
		vprint(string.format("%s landed as planned in %.2fs (%s)", f.kind, took, memoryText(f.key)))
	else
		if not f.crowded then
			recordOutcome(f.key, false, nil, 1)
			F.adjustLead(f.key, f.kind, info.tLead, change or 1)
		end
		print(string.format("[Moving cool] %s failed: %s%s (%s)", f.kind, tostring(why),
			f.crowded and " - a player was in the way, not counted" or "", memoryText(f.key)))
	end
end

local function finishTrussRun(foot)
	local run = trussRun
	trussRun = nil
	if not run or run.ledge then return end
	local gain = foot.Y - run.floorY
	local took = os.clock() - run.startedAt
	if gain > 2 and run.purposeful then
		local how = run.grabbed and "grabbed higher ground by climbing and got over"
			or "jumped out to higher ground"
		for _, key in ipairs(run.keys) do
			recordOutcome(key, true)
		end
		print(string.format("[Moving cool] truss success: %s (+%.1f studs in %.1fs)", how, gain, took))
	elseif math.abs(gain) <= 1.5 then
		local why = not run.purposeful and "went in the truss for no reason"
			or run.grabbed and "grabbed the higher ground but slipped back to the floor it left"
			or run.leapAt and "fell back to the ground it left for the truss"
			or "went in the truss for no reason"
		for _, key in ipairs(run.keys) do
			recordOutcome(key, false, nil, run.purposeful and 1 or 0.5)
		end
		print(string.format("[Moving cool] truss fail: %s (after %.1fs)", why, took))
	end
end

local function watchMotion(humanoid, rootPart)
	local foot = rootPart.Position - Vector3.new(0, legLength(humanoid, rootPart), 0)
	local now = os.clock()
	local climbing = humanoid:GetState() == Enum.HumanoidStateType.Climbing
	local grounded = not climbing and humanoid.FloorMaterial ~= Enum.Material.Air
	if climbing and not wasClimbing then
		lastGrab = { pos = foot, at = now }
	end
	wasClimbing = climbing

	if flight then
		flight.maxY = math.max(flight.maxY, foot.Y)
		if now - flight.launchAt < 0.35 then
			flight.maxH = math.max(flight.maxH, flatten(rootPart.AssemblyLinearVelocity).Magnitude)
		end
		if not flight.crowded and someoneNear(rootPart, 4) then
			flight.crowded = true
		end
		if now - flight.launchAt > 4 then
			flight = nil
		end
	end

	if climbing then
		groundedSince = nil
		if not trussRun then
			local node = route and route[routeIndex]
			local kind = node and node.kind
			local purposeful = node ~= nil and (kind == "mount" or kind == "climb"
				or kind == "ledge" or node.climb == true)
			trussRun = {
				floorY = lastGroundY or foot.Y, startedAt = now, trussPos = foot,
				keys = {}, purposeful = purposeful, ledge = kind == "ledge",
			}
			if node and node.key then
				table.insert(trussRun.keys, node.key)
			end
			if not purposeful then
				vprint("started climbing without a plan (walked into a truss?)")
			end
		elseif trussRun.leapAt then
			if flatten(foot - trussRun.trussPos).Magnitude > 2.5 then
				trussRun.grabbed = true
			end
		else
			trussRun.trussPos = foot
		end
	elseif grounded then
		groundedSince = groundedSince or now
		if trussRun and now - groundedSince > 0.2 then
			finishTrussRun(foot)
		end
		lastGroundY = foot.Y
	end
end

-- ---------- Backing off after a tool hit ----------

local function findToolHit(character)
	local tool = character:FindFirstChild("TimeBomb")
	if not tool or not tool:IsA("Tool") then return nil end

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local enemies = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p ~= player and getPlayerCharacter(p)
		if char then table.insert(enemies, char) end
	end
	params.FilterDescendantsInstances = enemies

	local counted, totals = {}, {}
	for _, piece in ipairs(tool:GetDescendants()) do
		if piece:IsA("BasePart") then
			for _, hit in ipairs(workspace:GetPartsInPart(piece, params)) do
				local char = hit.Parent
				if not counted[hit] and char and char:FindFirstChildOfClass("Humanoid") then
					counted[hit] = true
					totals[char] = (totals[char] or 0) + 1
					if totals[char] >= K.HITS_NEEDED then
						return char:FindFirstChild("HumanoidRootPart")
					end
				end
			end
		end
	end
	return nil
end

local function isRetreating()
	return retreatFrom ~= nil and os.clock() < retreatUntil
end

local function retreatDirection(humanoid, rootPart, away)
	local ctx = makeContext(humanoid, rootPart)
	local foot = rootPart.Position - Vector3.new(0, ctx.legs, 0)
	for offset = 0, 8 do
		for _, side in ipairs({ 1, -1 }) do
			local angle = offset * side * math.pi / 8
			local dir = CFrame.Angles(0, angle, 0):VectorToWorldSpace(away)
			local ahead = foot + dir * 4
			if sweepClear(ctx, foot, ahead)
				and workspace:Raycast(ahead + Vector3.new(0, 1, 0),
					Vector3.new(0, -6, 0), ctx.ray)
			then
				return dir
			end
		end
	end
	return nil
end

local function takeControl(humanoid)
	if heldHumanoid ~= humanoid then
		release()
		heldHumanoid = humanoid
		controls:Disable()
		setStep(routeIndex)
	end
end

-- ---------- Score ----------

local score = shared_env.MovingCoolScore or { points = 0, rewards = 0, penalties = 0 }
score.confusions = score.confusions or 0
shared_env.MovingCoolScore = score
local fleeStrictness = shared_env.MovingCoolFlee or 0
local holdKeys, fleeKeys, chaseTrack = {}, {}, {}
local jukeDir, jukeUntil, jukeSide = nil, 0, 1
local gotAt = 0
local tagInfo, myPass = nil, nil
local noScanUntil = 0
local confusion = { holding = false, reached = false, bestGap = math.huge, lastProgress = 0, checkedAt = 0, flags = 0 }

scoreLabelFor = function()
	return string.format("Score: %d pts (%d passes paid off, %d caught not running, %d confused, caution x%.2f)",
		score.points, score.rewards, score.penalties, score.confusions, 1 + fleeStrictness)
end

function F.userName(id)
	local p = id and Players:GetPlayerByUserId(id)
	return p and p.Name or tostring(id)
end

function F.sampleChase(rootPart)
	local now = os.clock()
	local last = chaseTrack[#chaseTrack]
	if last and now - last.t < 0.1 then return end
	local holder = findOtherRoot(true)
	if not holder then return end
	local toMe = flatten(rootPart.Position - holder.Position)
	if toMe.Magnitude > 35 or toMe.Magnitude < 0.1 then return end
	local away = flatten(rootPart.AssemblyLinearVelocity):Dot(toMe.Unit)
	local closing = flatten(holder.AssemblyLinearVelocity):Dot(toMe.Unit)
	local mode = jukeDir and "dodging" or route and "following a route"
		or holdSpot and "holding a spot" or scanning and "scanning" or "idle"
	table.insert(chaseTrack, { t = now, gap = toMe.Magnitude, away = away, closing = closing, mode = mode })
	while chaseTrack[1] and now - chaseTrack[1].t > 4 do
		table.remove(chaseTrack, 1)
	end
end

function F.judgeEscape()
	local now = os.clock()
	local _, humanoid = getLiveCharacter()
	local limit = 0.4 * (humanoid and humanoid.WalkSpeed or 16)
	local total, slow, modes = 0, 0, {}
	for _, s in ipairs(chaseTrack) do
		if now - s.t <= 3 and s.closing > 3 then
			total += 1
			if s.away < limit then
				slow += 1
				modes[s.mode] = (modes[s.mode] or 0) + 1
			end
		end
	end
	if total < 5 then return false, "no clear chase before the tag" end
	local worst, count = "standing", 0
	for mode, n in pairs(modes) do
		if n > count then worst, count = mode, n end
	end
	return slow / total >= 0.5,
		string.format("moving away too slowly in %d of %d chased moments (mostly while %s)",
			slow, total, worst)
end

function F.recentFleeKeys()
	local list, now = {}, os.clock()
	for _, entry in ipairs(fleeKeys) do
		if now - entry.t <= 4 then table.insert(list, entry.key) end
	end
	return list
end

function F.rewardPass(info)
	score.points += K.POINTS_PASS
	score.rewards += 1
	for _, key in ipairs(info.keys) do
		recordOutcome(key, true)
	end
	print(string.format(
		"[Moving cool] SCORE +%d: %s blew up with our bomb, held %.1fs before passing it - %d chase moves rewarded (total %d)",
		K.POINTS_PASS, F.userName(info.to), info.heldFor, #info.keys, score.points))
end

function F.penalizeCaught(info)
	score.points -= K.POINTS_CAUGHT
	score.penalties += 1
	for _, key in ipairs(info.keys) do
		recordOutcome(key, false, nil, 0.5)
	end
	if learning then
		fleeStrictness = math.min(1, fleeStrictness + K.STRICT_STEP)
		shared_env.MovingCoolFlee = fleeStrictness
	end
	print(string.format(
		"[Moving cool] PENALTY -%d: %s tagged us and we blew up - %s. %d flee moves penalized, caution now x%.2f (total %d)",
		K.POINTS_CAUGHT, F.userName(info.from), info.detail, #info.keys, 1 + fleeStrictness, score.points))
end

function F.penalizeConfused(why, exploded)
	local points = exploded and K.POINTS_CONFUSED * 2 or K.POINTS_CONFUSED
	score.points -= points
	score.confusions += 1
	local keys = table.clone(holdKeys)
	if route then
		for i = routeIndex, #route do
			if route[i].key then table.insert(keys, route[i].key) end
		end
	end
	for _, key in ipairs(keys) do
		recordOutcome(key, false, nil, 0.7)
	end
	print(string.format("[Moving cool] PENALTY -%d: confused - %s. %d moves penalized (total %d)",
		points, why, #keys, score.points))
	if not exploded then
		route = nil
		noScanUntil = os.clock() + K.NO_SCAN_AFTER
		plannerReset, plannerWake = true, true
	end
end

function F.watchConfusion(holding, rootPart)
	if not holding then
		confusion.holding = false
		return
	end
	local now = os.clock()
	if now - confusion.checkedAt < 0.25 then return end
	confusion.checkedAt = now

	local target = findOtherRoot(false)
	if not target then
		confusion.lastProgress = now
		return
	end
	local toTarget = target.Position - rootPart.Position
	local gap = toTarget.Magnitude
	if gap <= K.NEAR_ENOUGH then
		confusion.reached = true
		confusion.lastProgress = now
		return
	end

	local flat = flatten(toTarget)
	local closing = flat.Magnitude > 0.1
		and flatten(rootPart.AssemblyLinearVelocity):Dot(flat.Unit) or 0
	local _, humanoid = getLiveCharacter()
	local walk = humanoid and humanoid.WalkSpeed or 16
	if gap < confusion.bestGap - K.PROGRESS_STEP or closing > 0.6 * walk then
		confusion.bestGap = math.min(confusion.bestGap, gap)
		confusion.lastProgress = now
		return
	end

	if confusion.reached or confusion.flags >= K.MAX_CONFUSIONS
		or now - gotAt < K.CONFUSED_AFTER
		or now - confusion.lastProgress < K.STALL_TIME
	then
		return
	end
	confusion.flags += 1
	confusion.lastProgress = now
	F.penalizeConfused(string.format("held the bomb %.1fs and is still %.0f studs from %s with no progress",
		now - gotAt, gap, target.Parent and target.Parent.Name or "the opponent"), false)
end

function F.handleBombScoring(previous, left)
	local me = player.UserId
	local holder = bombState.holderId
	local now = os.clock()

	if holder ~= nil then
		if previous == me and holder ~= me then
			myPass = { to = holder, at = now, keys = table.clone(holdKeys), heldFor = now - gotAt }
			print(string.format("[Moving cool] passed the bomb to %s after %.1fs", F.userName(holder), now - gotAt))
		elseif myPass and previous == myPass.to and holder ~= myPass.to then
			print(string.format("[Moving cool] no score: %s passed it on before blowing up", F.userName(myPass.to)))
			myPass = nil
		end
		if holder == me and previous ~= nil and previous ~= me then
			local didntRun, detail = F.judgeEscape()
			tagInfo = { at = now, from = previous, didntRun = didntRun, detail = detail, keys = F.recentFleeKeys() }
			table.clear(chaseTrack)
			print(string.format("[Moving cool] caught by %s: %s%s", F.userName(previous), detail,
				didntRun and " (not running away)" or ""))
		end
	elseif previous ~= nil then
		local who = Players:GetPlayerByUserId(previous)
		local char = who and getPlayerCharacter(who)
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local exploded = left <= K.EXPLODE_LEFT or not humanoid or humanoid.Health <= 0
			or (bombState.explodedId == previous and now - (bombState.explodedAt or 0) < 5)
		if previous == me then
			if exploded and confusion.holding and not confusion.reached and now - gotAt >= 3 then
				F.penalizeConfused(string.format("exploded after holding it %.1fs without ever getting near anyone",
					now - gotAt), true)
			end
			confusion.holding = false
			if exploded and tagInfo and now - tagInfo.at < 40 and tagInfo.didntRun then
				F.penalizeCaught(tagInfo)
			end
		elseif myPass and myPass.to == previous then
			if exploded then
				F.rewardPass(myPass)
			else
				print("[Moving cool] no score: the round ended before they blew up")
			end
		end
		myPass, tagInfo = nil, nil
	end
end

function F.bailStep(humanoid, rootPart)
	local holder = findOtherRoot(true)
	if not holder then return false end
	local toMe = flatten(rootPart.Position - holder.Position)
	local velocity = flatten(holder.AssemblyLinearVelocity)
	if toMe.Magnitude > K.BAIL_DISTANCE * (1 + fleeStrictness) or toMe.Magnitude < 0.5 then
		return false
	end
	if toMe.Magnitude > 8 and velocity.Magnitude > 3 and velocity.Unit:Dot(toMe.Unit) < 0.2 then
		return false
	end
	local dir = retreatDirection(humanoid, rootPart, toMe.Unit)
	if not dir then return false end
	face(humanoid, rootPart, dir)
	humanoid:Move(dir, false)
	return true
end

-- ---------- Escape tricks ----------

local escape = nil
local escapeCooldown = 0
local ledgeBoost = nil
K.SQUEEZE_TRIES = { 0, 0.12, -0.12, 0.25, -0.05 }

function F.squeezeOffset(key)
	local memory = key and linkMemory[key]
	return memory and memory.offset or K.SQUEEZE_OFFSET
end

function F.trickBanned(key)
	local memory = key and linkMemory[key]
	if not memory then return false end
	local fails = decayedFails(memory)
	return fails >= K.BAN_FAILS and fails > memory.ok
end

function F.pickSqueeze(humanoid, rootPart, threat)
	if not cache or not cache.squeezes or #cache.squeezes == 0 then return nil end
	local ctx = makeContext(humanoid, rootPart)
	local foot = rootPart.Position - Vector3.new(0, ctx.legs, 0)
	local away = flatten(rootPart.Position - threat)
	if away.Magnitude < 0.1 then return nil end
	away = away.Unit
	local best, bestScore = nil, math.huge
	for _, spot in ipairs(cache.squeezes) do
		local runFrom = spot.edge + spot.n * K.SQUEEZE_RUNUP
		local d = flatten(runFrom - foot).Magnitude
		if d <= K.SQUEEZE_REACH and math.abs(runFrom.Y - foot.Y) < 0.8
			and spot.n:Dot(away) > 0.2
			and flatten(threat - runFrom).Magnitude > d + 4
			and spot.part.Parent and not F.trickBanned(spot.key)
		then
			local memory = linkMemory[spot.key]
			local score = d
			if memory then
				score += decayedFails(memory) * 6 - math.min(memory.ok, 3) * 2
			end
			if score < bestScore and (d < 1
				or walkLineOk(ctx, foot, Vector3.new(runFrom.X, foot.Y, runFrom.Z)))
			then
				best, bestScore = spot, score
			end
		end
	end
	return best
end

function F.startSqueeze(spot, chaser)
	escape = {
		spot = spot, phase = "approach", phaseAt = os.clock(), startedAt = os.clock(),
		chaser = chaser, offset = F.squeezeOffset(spot.key), jumps = 0,
	}
	route = nil
	print(string.format("[Moving cool] squeeze fling: going for the overhang at %s (%s)",
		F.vecText(spot.edge), memoryText(spot.key)))
end

function F.finishSqueeze(worked, why)
	local e = escape
	escape = nil
	escapeCooldown = os.clock() + K.SQUEEZE_COOLDOWN
	route = nil
	plannerReset, plannerWake = true, true
	if not e then return end
	local key = e.spot.key
	if worked == nil then
		print("[Moving cool] squeeze fling stopped: " .. why)
		return
	end
	recordOutcome(key, worked, worked and os.clock() - e.startedAt or nil)
	local memory = linkMemory[key]
	if memory and learning then
		if worked then
			memory.offset = e.offset
		else
			memory.tries = (memory.tries or 0) + 1
			memory.offset = K.SQUEEZE_OFFSET + K.SQUEEZE_TRIES[memory.tries % #K.SQUEEZE_TRIES + 1]
		end
	end
	if worked then
		F.saveRecipe(key, {
			angle = math.deg(math.atan2(e.spot.n.X, e.spot.n.Z)), pos = e.spot.edge,
			offset = e.offset, spam = e.spamTime, jumps = e.jumps, fling = e.flingVel,
			rise = e.rise, land = e.land, took = os.clock() - e.startedAt,
		}, "squeeze fling")
	else
		print(string.format("[Moving cool] squeeze fling failed: %s (%s), next try %.2f studs outside",
			why, memoryText(key), memory and memory.offset or e.offset))
	end
end

function F.escapeStep(humanoid, rootPart)
	local e = escape
	local spot = e.spot
	local now = os.clock()
	local foot = rootPart.Position - Vector3.new(0, legLength(humanoid, rootPart), 0)
	local offset = flatten(foot - spot.edge):Dot(spot.n)
	local vel = rootPart.AssemblyLinearVelocity
	local speed = flatten(vel).Magnitude
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local along = Vector3.new(spot.n.Z, 0, -spot.n.X)
	local elapsed = now - e.phaseAt
	local chaser = e.chaser and e.chaser.Parent and e.chaser or nil
	local tooClose = chaser and flatten(chaser.Position - rootPart.Position).Magnitude < 3

	if not spot.part.Parent then
		F.finishSqueeze(nil, "the map changed")
		return false
	end

	if e.phase == "approach" then
		if tooClose then
			F.finishSqueeze(nil, "the chaser got too close first")
			return false
		end
		local to = flatten(spot.edge + spot.n * K.SQUEEZE_RUNUP - foot)
		if to.Magnitude < 0.8 then
			e.phase, e.phaseAt = "run", now
		elseif elapsed > 3 then
			F.finishSqueeze(nil, "couldn't reach the run-up spot")
			return false
		else
			face(humanoid, rootPart, to.Unit)
			humanoid:Move(to.Unit * math.clamp(to.Magnitude / 1.5, 0.3, 1), false)
			return true
		end
	end

	if e.phase == "run" then
		face(humanoid, rootPart, -spot.n)
		humanoid:Move(-spot.n, false)
		if offset <= 0.35 or (elapsed > 0.5 and speed < 1) or elapsed > 1.5 then
			e.phase, e.phaseAt, e.reached = "turn", now, offset
		end
		return true
	elseif e.phase == "turn" then
		face(humanoid, rootPart, along)
		local err = e.offset - offset
		humanoid:Move((err > 0 and spot.n or -spot.n) * math.clamp(math.abs(err) / 1.5, 0.15, 1), false)
		if math.abs(err) < 0.08 or elapsed > 1.2 then
			e.phase, e.phaseAt, e.spamFrom = "spam", now, rootPart.Position
		end
		return true
	elseif e.phase == "spam" then
		face(humanoid, rootPart, along)
		humanoid:Move(Vector3.zero, false)
		humanoid.Jump = true
		local state = humanoid:GetState()
		if state == Enum.HumanoidStateType.Jumping and e.lastState ~= state then
			e.jumps += 1
		end
		e.lastState = state
		if (vel.Y > K.FLING_UP or speed > K.FLING_SIDE) and (rootPart.Position - e.spamFrom).Magnitude < 3 then
			e.phase, e.phaseAt = "fly", now
			e.spamTime, e.flingVel = elapsed, vel
			e.flingY, e.apexY = rootPart.Position.Y, rootPart.Position.Y
			print(string.format("[Moving cool] squeeze fling! %.0f up, %.0f out after %.2fs (%d jumps)",
				vel.Y, speed, elapsed, e.jumps))
		elseif elapsed > K.SQUEEZE_SPAM_TIME then
			humanoid.Jump = false
			F.finishSqueeze(false, string.format("no fling after %.1fs of jumping (%d jumps, reached %.2f outside)",
				elapsed, e.jumps, e.reached or offset))
			return false
		end
		return true
	elseif e.phase == "fly" then
		humanoid.Jump = false
		local out = spot.n
		if chaser then
			local away = flatten(rootPart.Position - chaser.Position)
			local mix = away.Magnitude > 0.1 and spot.n + away.Unit or spot.n
			if mix.Magnitude > 0.1 then out = mix.Unit end
		end
		face(humanoid, rootPart, out)
		humanoid:Move(out, false)
		e.apexY = math.max(e.apexY, rootPart.Position.Y)
		if (elapsed > 0.3 and grounded) or elapsed > 3 then
			e.rise, e.land = e.apexY - e.flingY, foot
			F.finishSqueeze(true, "landed")
			return false
		end
		return true
	end
	return false
end

function F.maybeStartEscape(humanoid, rootPart)
	if os.clock() < escapeCooldown or humanoid.FloorMaterial == Enum.Material.Air then
		return false
	end
	local chaser = findOtherRoot(true)
	if not chaser then return false end
	local gap = flatten(chaser.Position - rootPart.Position).Magnitude
	if gap < K.SQUEEZE_TRIGGER_MIN or gap > K.SQUEEZE_TRIGGER_MAX
		or math.abs(chaser.Position.Y - rootPart.Position.Y) > 4
	then
		return false
	end
	local spot = F.pickSqueeze(humanoid, rootPart, chaser.Position)
	if not spot then
		escapeCooldown = os.clock() + 1
		return false
	end
	F.startSqueeze(spot, chaser)
	return true
end

function F.slidePush()
	local c = calibration.slide
	return c and c.push or 0.35
end

-- ---------- Juking ----------

local jukeWindow = shared_env.MovingCoolJukeWindow or K.JUKE_WINDOW
local jukeRun = nil
local jukeRng = Random.new()

local function networkLead()
	local ok, ping = pcall(function()
		return player:GetNetworkPing()
	end)
	ping = ok and tonumber(ping) or 0.1
	return math.clamp(ping, 0, 0.5) + K.JUKE_REACTION
end

local function finishJuke(worked, why)
	if not jukeRun then return end
	jukeRun = nil
	if worked == true then
		jukeWindow = math.max(K.JUKE_WINDOW_MIN, jukeWindow - 0.02)
		if learning and fleeStrictness > 0 then
			fleeStrictness = math.max(0, fleeStrictness - 0.05)
			shared_env.MovingCoolFlee = fleeStrictness
		end
	elseif worked == false then
		jukeWindow = math.min(K.JUKE_WINDOW_MAX, jukeWindow + 0.08)
	end
	if learning then shared_env.MovingCoolJukeWindow = jukeWindow end
	local verdict = worked == true and "success" or worked == false and "fail" or "even"
	print(string.format("[Moving cool] juke %s: %s (dodge window now %.2fs)", verdict, why, jukeWindow))
end

local function watchJuke(character, rootPart)
	if not jukeRun then return end
	if hasTimeBomb(character) then
		finishJuke(false, "got tagged")
		return
	end
	if os.clock() - jukeRun.at < K.JUKE_JUDGE then return end
	local holder = jukeRun.holder
	if not holder.Parent then
		jukeRun = nil
		return
	end
	local gap = flatten(rootPart.Position - holder.Position).Magnitude
	local text = string.format("gap %.1f -> %.1f studs", jukeRun.gap, gap)
	if gap >= jukeRun.gap then
		finishJuke(true, "got away, " .. text)
	elseif gap < jukeRun.gap * 0.6 then
		finishJuke(false, "chaser closed in, " .. text)
	else
		finishJuke(nil, text)
	end
end

local function jukeStep(humanoid, rootPart)
	local holder = findOtherRoot(true)
	if not holder then
		jukeDir = nil
		return false
	end

	local lead = networkLead()
	local velocity = flatten(holder.AssemblyLinearVelocity)
	local gap = flatten(rootPart.Position - holder.Position).Magnitude
	local predicted = holder.Position + velocity * lead
	local toMe = flatten(rootPart.Position - predicted)
	if gap > K.JUKE_RANGE or toMe.Magnitude < 0.5 or velocity.Magnitude < 4
		or velocity.Unit:Dot(toMe.Unit) < 0.5
	then
		jukeDir = nil
		return false
	end
	local closing = velocity:Dot(toMe.Unit)
	local contact = math.max(toMe.Magnitude - 3, 0) / math.max(closing, 0.1)
	local dodging = jukeDir ~= nil and os.clock() < jukeUntil
	if not dodging and contact > jukeWindow then
		jukeDir = nil
		return false
	end

	if not dodging then
		local ctx = makeContext(humanoid, rootPart)
		local foot = rootPart.Position - Vector3.new(0, ctx.legs, 0)
		local away, heading = toMe.Unit, velocity.Unit
		local candidates = {}

		for i = 0, 15 do
			local dir = CFrame.Angles(0, i / 16 * math.pi * 2, 0):VectorToWorldSpace(away)
			local awayPart = dir:Dot(away)
			local ahead = foot + dir * 5
			if awayPart > -0.2
				and sweepClear(ctx, foot, ahead)
				and workspace:Raycast(ahead + Vector3.new(0, 1, 0),
					Vector3.new(0, -6, 0), ctx.ray)
			then
				local score = (1 - math.abs(dir:Dot(heading))) * 2 + awayPart * 0.5
				if away:Cross(dir).Y * jukeSide > 0 then
					score += 0.3
				end
				table.insert(candidates, { dir = dir, score = score })
			end
		end

		if #candidates == 0 then
			jukeDir = nil
			return false
		end
		table.sort(candidates, function(a, b) return a.score > b.score end)
		local pool, total = math.min(3, #candidates), 0
		for i = 1, pool do
			candidates[i].weight = math.exp(candidates[i].score * 2)
			total += candidates[i].weight
		end
		local roll = jukeRng:NextNumber() * total
		local bestDir = candidates[1].dir
		for i = 1, pool do
			roll -= candidates[i].weight
			if roll <= 0 then
				bestDir = candidates[i].dir
				break
			end
		end
		local hold = math.clamp(lead * 2 + 0.15, 0.25, 0.6) * jukeRng:NextNumber(0.6, 1.4)
		if jukeRng:NextNumber() < 0.2 then
			hold = jukeRng:NextNumber(0.12, 0.18)
		end
		jukeDir, jukeUntil = bestDir, os.clock() + hold
		jukeSide = -jukeSide
		if not jukeRun then
			jukeRun = { holder = holder, gap = gap, at = os.clock() }
			vprint(string.format("juke: contact in %.2fs, lead %.2fs", contact, lead))
		end
	end

	face(humanoid, rootPart, jukeDir)
	humanoid:Move(jukeDir, false)
	return true
end

local function gotTheBomb()
	retreatFrom, pendingHit, jukeDir, holdSpot = nil, nil, nil, nil
	table.clear(holdKeys)
	gotAt = os.clock()
	confusion.holding, confusion.reached, confusion.flags = true, false, 0
	confusion.bestGap, confusion.lastProgress = math.huge, gotAt
	if jukeRun then finishJuke(false, "got tagged") end
	if route and (not routeGoal or routeGoal.fleeing) then
		route = nil
	end
	plannerReset, plannerWake = true, true
	print("[Moving cool] got the bomb: going for the opponent now")
end

-- ---------- Never run away with our own bomb ----------

local chaseSamples = {}

local function watchBombChase(character, humanoid, rootPart)
	if not hasTimeBomb(character) or jumped then
		table.clear(chaseSamples)
		return
	end
	local now = os.clock()
	local last = chaseSamples[#chaseSamples]
	if last and now - last.t < 0.25 then return end
	local target = findOtherRoot(false)
	if not target then
		table.clear(chaseSamples)
		return
	end
	local foot = rootPart.Position - Vector3.new(0, legLength(humanoid, rootPart), 0)
	local sample = {
		t = now, pos = rootPart.Position, route = route,
		toTarget = flatten(target.Position - rootPart.Position), left = remainingRoute(foot),
	}
	table.insert(chaseSamples, sample)
	while chaseSamples[1] and now - chaseSamples[1].t > 1.6 do
		table.remove(chaseSamples, 1)
	end
	local old = chaseSamples[1]
	if old.route ~= route then
		table.clear(chaseSamples)
		table.insert(chaseSamples, sample)
		return
	end
	if now - old.t < 1.4 or old.toTarget.Magnitude < 0.5 then return end

	local away = -flatten(rootPart.Position - old.pos):Dot(old.toTarget.Unit)
	local progressing = route ~= nil and old.left ~= nil and sample.left ~= nil
		and old.left - sample.left >= 3
	if away > 5 and not progressing then
		local node = route and route[routeIndex]
		recordOutcome(node and node.key, false, nil, 1)
		print(string.format(
			"[Moving cool] fail: running away with our own bomb (%.1f studs the wrong way) - turning back now", away))
		table.clear(chaseSamples)
		route = nil
		plannerReset, plannerWake = true, true
	end
end

local function pickLeapHeight(ctx, foot, node, takeoff)
	local floor = (trussRun and trussRun.floorY or -math.huge) + 2
	for _, offset in ipairs({ 0.5, -0.5, 1, -1, 1.5, -1.5, 2, -2 }) do
		local allowed = offset < 0 and foot.Y + offset > floor
			or offset > 0 and takeoff and takeoff.canUp
		if allowed then
			local from = foot + Vector3.new(0, offset, 0)
			if arcGood(ctx, "leap", from, Vector3.zero, node.pos, 0) then
				return from.Y
			end
		end
	end
	return nil
end

local function follow()
	local character, humanoid, rootPart = getLiveCharacter()
	if character then
		watchMotion(humanoid, rootPart)
		watchJuke(character, rootPart)
		if ledgeBoost and os.clock() - ledgeBoost.at > 0.5 then
			local away = flatten(rootPart.Position - ledgeBoost.from):Dot(ledgeBoost.dir)
			recordOutcome(ledgeBoost.key, away > 4)
			print(string.format("[Moving cool] ledge boost %s: %.1f studs away from the wall in 0.5s",
				away > 4 and "worked" or "fell flat", away))
			ledgeBoost = nil
		end
	end
	if character and not humanoid.SeatPart and not isWalking then
		local holding = hasTimeBomb(character)
		if not holding then F.sampleChase(rootPart) end
		F.watchConfusion(holding, rootPart)
		if holding ~= wasHolding then
			wasHolding = holding
			if holding then gotTheBomb() end
		end

		local hitRoot = holding and findToolHit(character)
		if hitRoot then
			pendingHit, pendingHitAt = hitRoot, os.clock()
		end
		if pendingHit and os.clock() - pendingHitAt > K.HIT_CONFIRM then
			pendingHit = nil
		end
		if pendingHit and not holding then
			retreatFrom, retreatUntil = pendingHit, os.clock() + K.RETREAT_TIME
			pendingHit, route = nil, nil
		end
		if holding then
			retreatFrom = nil
		end

		if isRetreating() and retreatFrom.Parent then
			local away = flatten(rootPart.Position - retreatFrom.Position)
			if away.Magnitude < K.RETREAT_DISTANCE then
				takeControl(humanoid)
				away = away.Magnitude > 0.1 and away.Unit
					or -flatten(rootPart.CFrame.LookVector).Unit
				local dir = retreatDirection(humanoid, rootPart, away)
				face(humanoid, rootPart, -away)
				humanoid:Move(dir or Vector3.zero, false)
				route = nil
				return
			end
		end
		retreatFrom = nil

		local trickAhead = humanoid:GetState() == Enum.HumanoidStateType.Climbing
		if route then
			for i = routeIndex, math.min(routeIndex + 4, #route) do
				if route[i].kind == "ledge" then
					trickAhead = true
					break
				end
			end
			local current = route[routeIndex]
			if current and current.kind ~= "walk" and jumped then trickAhead = true end
			if current and (current.kind == "mount" or current.kind == "climb"
				or current.kind == "leap")
			then
				trickAhead = true
			end
		end
		if escape and holding then
			F.finishSqueeze(nil, "we got the bomb")
		elseif escape then
			takeControl(humanoid)
			if F.escapeStep(humanoid, rootPart) then
				stepStarted = os.clock()
				return
			end
		elseif not holding and not trickAhead and F.maybeStartEscape(humanoid, rootPart) then
			takeControl(humanoid)
			F.escapeStep(humanoid, rootPart)
			return
		end

		if not holding and not trickAhead and jukeStep(humanoid, rootPart) then
			takeControl(humanoid)
			stepStarted = os.clock()
			stuckSince = nil
			return
		end

		if not holding and not route and not trickAhead and F.bailStep(humanoid, rootPart) then
			takeControl(humanoid)
			return
		end

		watchBombChase(character, humanoid, rootPart)
	end

	local node = route and route[routeIndex]
	local climbingNow = character ~= nil
		and humanoid:GetState() == Enum.HumanoidStateType.Climbing
	if not character or humanoid.SeatPart or isWalking or not node then
		route = nil
		if not isWalking then release() end
		if climbingNow and not isWalking and trussRun
			and os.clock() - trussRun.startedAt > 0.5
		then
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		end
		return
	end

	takeControl(humanoid)

	if climbingNow and not (node.climb or node.kind == "mount" or node.kind == "climb"
		or node.kind == "leap" or node.kind == "ledge")
	then
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	end

	local legs = legLength(humanoid, rootPart)
	local foot = rootPart.Position - Vector3.new(0, legs, 0)
	local delta = node.pos - foot
	local flat = flatten(delta)
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local elapsed = os.clock() - stepStarted
	local move = flat.Magnitude > 0.1 and flat.Unit or Vector3.zero
	local facing = move
	local arrived = false
	local speedNow = flatten(rootPart.AssemblyLinearVelocity).Magnitude
	local takeoff = route[routeIndex - 1]

	if node.kind == "walk" then
		local after = route[routeIndex + 1]
		local radius = 0.9
		if after and after.kind == "walk" then
			radius = math.clamp(speedNow * K.CORNER_SPEED_RADIUS, 1.4, 2.6)
		end
		arrived = flat.Magnitude < radius and math.abs(delta.Y) < 3.5
		if after and flat.Magnitude < 4 and math.abs(delta.Y) < 3.5
			and flat:Dot(flatten(after.pos - node.pos)) < 0
		then
			arrived = true
		end
		local ramp = (node.rise or 0) > 0.25
		if delta.Y > (ramp and 3.5 or 0.8) and grounded then humanoid.Jump = true end

		if grounded and flat.Magnitude > 1.5 and speedNow < 1 then
			stuckSince = stuckSince or os.clock()
			if os.clock() - stuckSince > K.STUCK_JUMP_TIME then
				humanoid.Jump = true
				if not stuckNoted then
					stuckNoted = true
					recordOutcome(node.key, false, nil, 0.5)
				end
			end
		else
			stuckSince = nil
		end
	elseif node.kind == "mount" then
		if not node.exitChecked then
			node.exitChecked = true
			local exit = false
			for i = routeIndex + 1, #route do
				if route[i].kind == "leap" then
					exit = true
					break
				end
			end
			if not exit then
				recordOutcome(node.key, false, nil, 1)
				print("[Moving cool] skipped a truss: the route has no way off it")
				route = nil
				return
			end
		end
		facing = node.face
		if delta.Y > 1 and grounded then humanoid.Jump = true end
		if flat.Magnitude < 0.6 then move = node.face end
		arrived = flat.Magnitude < 1.5 and math.abs(delta.Y) < 1.5
	elseif node.kind == "climb" then
		move, facing = node.face, node.face
		arrived = delta.Y < 0.4
	elseif node.kind == "drop" then
		if flat.Magnitude < 0.5 then move = Vector3.zero end
		arrived = grounded and flat.Magnitude < 1.8 and math.abs(delta.Y) < 2
		if arrived then
			recordOutcome(node.key, true, elapsed)
		elseif grounded and elapsed > 0.4 and takeoff
			and foot.Y < takeoff.pos.Y - 2 and flat.Magnitude > 3
		then
			recordOutcome(node.key, false, nil, 1)
			print(string.format("[Moving cool] drop failed: landed %.1f studs off (%s)",
				flat.Magnitude, memoryText(node.key)))
			route = nil
			return
		end
	elseif node.kind == "ledge" then
		local link = node.link
		local dir = link and link.dir or move
		if not jumped then
			local toTakeoff = takeoff and flatten(takeoff.pos - foot) or Vector3.zero
			if toTakeoff.Magnitude > 0.5 then
				move = toTakeoff.Unit * math.clamp(toTakeoff.Magnitude / 1.5, 0.25, 1)
				facing = dir
			elseif speedNow > 2.5 and elapsed < 1 then
				move, facing = Vector3.zero, dir
			elseif grounded then
				facing, move = dir, dir
				humanoid.Jump = true
				humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
				jumped = true
				stepStarted = os.clock()
			end
		else
			move, facing = dir, dir
			local now = os.clock()
			local hanging = humanoid:GetState() == Enum.HumanoidStateType.Climbing
			local chaser = hanging and not hasTimeBomb(character) and findOtherRoot(true)
			if chaser and not node.boosted
				and flatten(chaser.Position - node.pos).Magnitude < 6
				and math.abs(chaser.Position.Y - legs - node.pos.Y) < 2
			then
				node.boosted = true
				face(humanoid, rootPart, -dir)
				humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
				humanoid:Move(-dir, false)
				ledgeBoost = { at = now, dir = -dir, from = rootPart.Position, key = "boost|" .. tostring(node.key) }
				print("[Moving cool] ledge boost: the chaser waits on top - kicking off the wall")
				route = nil
				return
			end
			if chaser and not node.slideUntil
				and flatten(chaser.Position - rootPart.Position).Magnitude < 10
			then
				local tangent = Vector3.new(-dir.Z, 0, dir.X)
				if tangent:Dot(flatten(rootPart.Position - chaser.Position)) < 0 then
					tangent = -tangent
				end
				node.slideUntil, node.slideDir = now + K.SLIDE_TIME, tangent
				print("[Moving cool] edge slide along the ledge")
			end
			if node.slideUntil and now < node.slideUntil then
				move = (node.slideDir * 0.85 + dir * F.slidePush()).Unit
				facing = dir
			end
			arrived = elapsed > 0.3 and grounded
				and flat.Magnitude < 2.5 and math.abs(delta.Y) < 1.5
			if arrived and node.slideUntil then
				print("[Moving cool] edge slide held on and climbed over")
			end
			if arrived then
				recordOutcome(node.key, true, elapsed)
				F.saveRecipe(node.key, {
					angle = math.deg(math.atan2(dir.X, dir.Z)),
					pos = takeoff and takeoff.pos or foot,
					grab = lastGrab and lastGrab.at >= stepStarted - 0.05 and lastGrab.pos or nil,
					land = foot, took = elapsed,
				}, "ledge trick")
				print(string.format("[Moving cool] ledge trick worked: up %.1f studs in %.1fs (%s)",
					node.pos.Y - (takeoff and takeoff.pos.Y or foot.Y), elapsed, memoryText(node.key)))
			end
			local fellShort = elapsed > 0.5 and grounded and delta.Y > 2
			if fellShort and node.slideUntil and learning then
				local c = calibration.slide or {}
				c.push = math.min((c.push or 0.35) + 0.1, 0.8)
				calibration.slide = c
				print(string.format("[Moving cool] edge slide lost the grip - next time pushing in %.2f", c.push))
			end
			if fellShort or elapsed > 3 + (node.slideUntil and K.SLIDE_TIME or 0) then
				recordOutcome(node.key, false, nil, 1)
				print(string.format("[Moving cool] ledge trick failed (%s), spot record %s",
					fellShort and "fell short" or "took too long", memoryText(node.key)))
				route = nil
				return
			end
		end
	else
		local gating = false
		if not jumped then
			local ready = node.kind == "leap" or grounded
			local info = {
				tLead = F.leadFor(node.key, node.kind), pos = foot,
				dir = flat.Magnitude > 0.1 and flat.Unit or nil,
			}
			if ready and not trajectoryCheck then
				launchJump(humanoid, node, foot, flat.Magnitude, false, nil, info)
			elseif ready then
				gateStarted = gateStarted or os.clock()
				local ctx = makeContext(humanoid, rootPart)
				local carry = 0
				if takeoff and takeoff.belt and flat.Magnitude > 0.1 then
					carry = flatten(takeoff.belt):Dot(flat.Unit) * K.BELT_CARRY
				end
				local limit = node.kind == "leap" and K.LEAP_GATE_TIME or K.JUMP_GATE_TIME

				local from, atEdge = foot, true
				if node.kind == "leap" then
					from = foot + Vector3.new(0,
						math.clamp(rootPart.AssemblyLinearVelocity.Y, 0, 12) * info.tLead, 0)
				elseif info.dir then
					local recipe = F.recipeOf(node.key)
					local dirv = info.dir
					if recipe and recipe.angle then
						local rad = math.rad(recipe.angle)
						local saved = Vector3.new(math.sin(rad), 0, math.cos(rad))
						if saved:Dot(dirv) > 0.87 then dirv = saved end
					end
					local edge, narrow = launchSpot(ctx, foot, dirv)
					local along = math.max(flatten(rootPart.AssemblyLinearVelocity):Dot(dirv), 0)
					info.dir, info.edge, info.narrow, info.along = dirv, edge, narrow, along
					local trigger = recipe and recipe.edge and recipe.edge + 0.1
						or math.max(along * info.tLead, K.MIN_LEAD_DISTANCE)
					atEdge = edge == nil or narrow or edge <= trigger
					if not atEdge then
						move, facing = dirv, dirv
						vprint(string.format("running on: %.1f studs to the edge, jump at %.1f", edge, trigger))
					elseif narrow then
						move, facing = dirv, dirv
					end
				end

				local good, why = false, nil
				if atEdge then
					good, why = arcGood(ctx, node.kind, from,
						rootPart.AssemblyLinearVelocity, node.pos, carry)
				end
				if not atEdge and os.clock() - gateStarted <= limit * 2 then
					gating = true
				elseif good then
					launchJump(humanoid, node, foot, flat.Magnitude, false, nil, info)
				elseif os.clock() - gateStarted > limit then
					launchJump(humanoid, node, foot, flat.Magnitude, true, why, info)
				elseif node.kind ~= "leap" and why ~= "arc blocked" then
					launchJump(humanoid, node, foot, flat.Magnitude, true, why, info)
				elseif node.kind == "leap" then
					gating = true
					local faceDir = takeoff and takeoff.face
					if faceDir then
						leapHeight = leapHeight or pickLeapHeight(ctx, foot, node, takeoff) or foot.Y
						local off = leapHeight - foot.Y
						move = math.abs(off) > 0.3 and faceDir * (off > 0 and 1 or -1) or Vector3.zero
						facing = faceDir
					else
						move = Vector3.zero
					end
				else
					gating = true
					local toTakeoff = takeoff and flatten(takeoff.pos - foot) or Vector3.zero
					if toTakeoff.Magnitude > 0.6 then
						move = toTakeoff.Unit * math.clamp(toTakeoff.Magnitude / 1.5, 0.25, 1)
					else
						move = Vector3.zero
					end
				end
			end
			stepStarted = os.clock()
		end
		if not gating then
			if flat.Magnitude < 0.5 then
				move = Vector3.zero
			elseif flat.Magnitude < 1.5 then
				move = flat.Unit * (flat.Magnitude / 1.5)
			end
		end
		arrived = jumped and elapsed > 0.2 and grounded
			and flat.Magnitude < 1.8 and math.abs(delta.Y) < 2
		if node.climb then
			arrived = jumped and flat.Magnitude < 1.5 and math.abs(delta.Y) < 2.5
				and humanoid:GetState() == Enum.HumanoidStateType.Climbing
			if flat.Magnitude < 1.5 then move, facing = node.face, node.face end
		end
		if arrived then
			if flight and node.climb then flight.grab = foot end
			finishFlight(true, nil, nil, foot)
			if node.climb and trussRun then
				trussRun.leapAt, trussRun.grabbed, trussRun.trussPos = nil, false, foot
			end
		end
		if jumped and elapsed > 0.4 and grounded and not arrived
			and (flat.Magnitude > 3 or delta.Y > 2)
		then
			local why
			local change = 1
			if trussRun and math.abs(foot.Y - trussRun.floorY) <= 1.5 then
				why = trussRun.grabbed
					and "grabbed the higher ground but slipped back to the floor it left"
					or "fell back to the ground it left for the truss"
			elseif delta.Y > 2 then
				why = "fell short"
			else
				why = "landed off target"
				local dirv = flight and flight.info and flight.info.dir
				if dirv then
					change = flat:Dot(dirv) > 0 and 1 or -1
				else
					change = 0
				end
			end
			finishFlight(false, why, change)
			route = nil
			return
		end
	end

	local previous = route[routeIndex - 1]
	local belt = grounded and previous and previous.belt
	if belt and move.Magnitude > 0.1 then
		local walkSpeed = math.max(humanoid.WalkSpeed, 1)
		local side = flatten(belt) - move * flatten(belt):Dot(move)
		local ratio = math.min(side.Magnitude / walkSpeed, 0.95)
		if ratio > 0.01 then
			move = move * math.sqrt(1 - ratio * ratio) - side.Unit * ratio
			if node.kind ~= "mount" and node.kind ~= "climb" then facing = move end
		end
	end

	if move.Magnitude < 0.1 and facing.Magnitude > 0.1
		and (node.kind == "mount" or node.kind == "climb")
	then
		move = facing
	end
	face(humanoid, rootPart, facing)
	humanoid:Move(move, false)

	if arrived then
		if node.key then
			if hasTimeBomb(character) then
				table.insert(holdKeys, node.key)
				if #holdKeys > 40 then table.remove(holdKeys, 1) end
			else
				table.insert(fleeKeys, { key = node.key, t = os.clock() })
				if #fleeKeys > 40 then table.remove(fleeKeys, 1) end
			end
		end
		setStep(routeIndex + 1)
	elseif elapsed > 2 then
		if node.kind ~= "walk" then
			recordOutcome(node.key, false, nil, 1)
			print(string.format("[Moving cool] %s step stuck for 2s (%s)", tostring(node.kind),
				memoryText(node.key)))
		end
		flight = nil
		route = nil
	end
end

local function directRoute(targetRoot)
	local _, humanoid, rootPart = getLiveCharacter()
	if not rootPart then return nil, "your character isn't ready" end
	local ctx = makeContext(humanoid, rootPart)
	local foot = rootPart.Position - Vector3.new(0, ctx.legs, 0)
	local goal = predictPosition(targetRoot) - Vector3.new(0, 3, 0)
	local delta = goal - foot
	if delta.Magnitude > 15 then
		return nil, string.format("too far (%.1f studs, limit 15)", delta.Magnitude)
	end
	if math.abs(delta.Y) > 2 then
		return nil, string.format("height difference %.1f studs (limit 2)", delta.Y)
	end
	if not sweepClear(ctx, foot, goal) then
		return nil, "something solid blocks the straight line"
	end
	for i = 1, 4 do
		local point = foot + delta * (i / 4) + Vector3.new(0, 1, 0)
		if not workspace:Raycast(point, Vector3.new(0, -4, 0), ctx.ray) then
			return nil, string.format("no ground under the line at %d/4 of the way", i)
		end
	end
	return { { pos = foot }, { pos = goal, kind = "walk" } }
end

onBombChanged = function(previous, left)
	local scored, scoreErr = pcall(F.handleBombScoring, previous or nil, tonumber(left) or 99)
	if not scored then warn("Score check failed:", scoreErr) end
	route, holdSpot = nil, nil
	if bombState.holderId == player.UserId then
		retreatFrom, pendingHit, jukeDir = nil, nil, nil
	end
	plannerReset, plannerWake = true, true
end

local function planner(mySession)
	local searchStarted = nil

	while enabled and session == mySession do
		while plannerPaused and enabled do task.wait(0.1) end
		applyMapChanges()
		if plannerReset then
			plannerReset, searchStarted = false, nil
		end
		local targetRoot, fleeing = currentObjective()
		local _, humanoid, myRoot = getLiveCharacter()
		local onTruss = humanoid ~= nil
			and humanoid:GetState() == Enum.HumanoidStateType.Climbing

		if isRetreating() then
			searchStarted = nil
		elseif escape then
			searchStarted = nil
		elseif not targetRoot then
			route, searchStarted = nil, nil
		elseif onTruss and route then
			-- Mid-climb: finish the truss move first
		elseif humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
			local aim = fleeing and targetRoot.Position or predictPosition(targetRoot)
			local moved = routeGoal
				and (aim - routeGoal.pos).Magnitude
					> (fleeing and math.max(8, 20 * (1 - 0.5 * fleeStrictness)) or 8)
			local outdated = route and routeGoal.version
				and routeGoal.version ~= mapVersion
			local direct = not fleeing and directRoute(targetRoot)
			local jumping = route and route[routeIndex]
				and route[routeIndex].kind ~= "walk"
			local holdingStill = fleeing and not route and holdSpot
				and os.clock() < holdSpot.untilTime
				and (aim - holdSpot.aim).Magnitude < 8
				and (not myRoot or flatten(targetRoot.Position - myRoot.Position).Magnitude
					> K.HOLD_SAFE_DISTANCE * (1 + fleeStrictness))
			local upgrade = route and routeGoal and routeGoal.upgrade
				and os.clock() >= noScanUntil

			if holdingStill then
				searchStarted = nil
			elseif direct and not jumping then
				routeGoal = { pos = aim, fleeing = fleeing }
				route, searchStarted = direct, nil
				setStep(2)
				setMethod("Route: direct run")
			elseif jumping and jumped then
				-- Mid-air or mid-climb: finish the move before planning again
			elseif not route or routeGoal.fleeing ~= fleeing or moved or outdated or upgrade then
				local goal = { pos = aim, fleeing = fleeing }
				local version = mapVersion

				local keepMoving = false
				if not fleeing then
					if not route or routeGoal.fleeing then
						local quick = serviceRoute(targetRoot, false)
						if quick and enabled and session == mySession and not isRetreating() then
							routeGoal = { pos = aim, fleeing = false, upgrade = true }
							route = quick
							setStep(2)
							setMethod("Route: PathfindingService (moving while the scan runs)")
						end
					end
					keepMoving = route ~= nil
				end
				if not keepMoving then
					route = nil
					release()
				end
				searchStarted = searchStarted or os.clock()

				local ok, result, found, info
				if keepMoving and os.clock() < noScanUntil then
					ok, result, found, info = true, nil, false, "scan paused after confusion"
					task.wait(0.3)
				else
					scanning = true
					ok, result, found, info = pcall(scan, targetRoot, fleeing,
						mySession, searchStarted + SCAN_TIMEOUT)
					scanning = false
				end
				if not ok then
					warn("Scan failed:", result)
					result, found = nil, false
				end

				local timedOut = os.clock() - searchStarted >= SCAN_TIMEOUT
				local newRoute, method = nil, nil
				if found and not result and fleeing then
					holdSpot = { aim = aim, untilTime = os.clock() + 1.5 }
					searchStarted = nil
					setMethod("Route: holding the safest spot")
				elseif found then
					newRoute, goal.version, method = result, version, "Route: scan"
				elseif keepMoving and route then
					if moved then
						newRoute = serviceRoute(targetRoot, false)
						method = "Route: PathfindingService (scan: " .. tostring(info) .. ")"
					end
					if not newRoute and routeGoal then
						routeGoal.upgrade = os.clock() < noScanUntil
						routeGoal.pos = aim
					end
					searchStarted = nil
				elseif timedOut or (ok and version == mapVersion) then
					newRoute = serviceRoute(targetRoot, fleeing)
					method = "Route: PathfindingService (scan: " .. tostring(info) .. ")"
					if not newRoute and result then
						newRoute, goal.version, method = result, version, "Route: scan partial (" .. tostring(info) .. ")"
					end
					searchStarted = nil
				end

				local _, nowFleeing = currentObjective()
				if newRoute and not plannerReset and nowFleeing == fleeing
					and enabled and session == mySession and not isRetreating()
				then
					routeGoal, route, searchStarted = goal, newRoute, nil
					setStep(keepMoving and nearestStep(newRoute) or 2)
					setMethod(method)
				end
			end
		end
		local wakeAt = os.clock() + 0.15
		repeat
			task.wait()
		until plannerWake or os.clock() >= wakeAt or not enabled
		plannerWake = false
	end
	if not enabled then clearMarkers() end
end

local function startMovingCool()
	if enabled then return end
	enabled = true
	session += 1
	route = nil
	startWatching()
	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Character.Value, follow)
	task.spawn(planner, session)
	task.spawn(mapper, session)
end

local function stopMovingCool()
	if not enabled then return end
	enabled = false
	RunService:UnbindFromRenderStep(BIND_NAME)
	release()
	route, retreatFrom, pendingHit = nil, nil, nil
	flight, trussRun, jukeRun = nil, nil, nil
	escape, ledgeBoost = nil, nil
	setMethod("Route: off")
	stopWatching()
	clearMarkers()
end

tab:CreateToggle({ --
	Name = "Moving cool", --
	CurrentValue = false, --
	Flag = "MovingCool", --
	Callback = function(value) --
		if value then
			startMovingCool()
		else
			stopMovingCool()
		end
	end,
})

statusParagraph = tab:CreateParagraph({ --
	Title = "Live Status", --
	Content = buildStatusText(), --
})
lastStatusLabel = buildStatusText()

tab:CreateToggle({ --
	Name = "Show scan", --
	CurrentValue = true, --
	Flag = "ShowScan", --
	Callback = function(value) --
		showScan = value
		if cache then
			if value then
				newMarkers()
			else
				clearMarkers()
			end
			for _, column in pairs(cache.grid) do
				for _, node in ipairs(column) do
					node.drawn = false
					drawSpot(node)
				end
			end
			for _, bucket in pairs(cache.trusses) do
				for _, node in ipairs(bucket) do
					node.drawn = false
					drawSpot(node)
				end
			end
		elseif not value then
			clearMarkers()
		end
	end,
})

local collisionConnection = nil

local function setPlayerCollisions(disabled)
	if collisionConnection then
		collisionConnection:Disconnect()
		collisionConnection = nil
	end
	if not disabled then return end
	collisionConnection = RunService.Stepped:Connect(function()
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player then
				local char = getPlayerCharacter(p)
				if char then
					for _, part in ipairs(char:GetChildren()) do
						if part:IsA("BasePart") and part.CanCollide then
							part.CanCollide = false
						end
					end
				end
			end
		end
	end)
end

tab:CreateToggle({ --
	Name = "Disable player collisions", --
	CurrentValue = false, --
	Flag = "DisablePlayerCollisions", --
	Callback = function(value) --
		setPlayerCollisions(value)
	end,
})

tab:CreateToggle({ --
	Name = "Automatic scan speed", --
	CurrentValue = true, --
	Flag = "AutoScanSpeed", --
	Callback = function(value) --
		autoSpeed = value
	end,
})

tab:CreateSlider({ --
	Name = "Grid spacing", --
	Range = { K.GRID_MIN, K.GRID_MAX }, --
	Increment = 0.05, --
	Suffix = " studs", --
	CurrentValue = gridSize, --
	Flag = "GridSpacing", --
	Callback = function(value) --
		value = math.clamp(tonumber(value) or 1, K.GRID_MIN, K.GRID_MAX)
		if math.abs(value - gridSize) < 0.001 then return end
		gridSize = value
		mapVersion += 1
		cache = nil
		plannerWake = true
		print(string.format("[Moving cool] grid spacing %.2f studs - rescanning", gridSize))
	end,
})

tab:CreateSlider({ --
	Name = "Scan speed", --
	Range = { MIN_BUDGET, MAX_BUDGET }, --
	Increment = 1, --
	Suffix = " ms", --
	CurrentValue = manualBudget, --
	Flag = "ScanSpeed", --
	Callback = function(value) --
		manualBudget = value
	end,
})

-- ---------- Debug tab ----------

local debugTab = Window:CreateTab("Debug", 0) --

debugTab:CreateButton({ --
	Name = "Test direct run", --
	Callback = function() --
		task.spawn(function()
			local targetRoot = findOtherRoot(false)
			if not targetRoot then
				print("[Direct run test] no other player found")
				notify("Direct run test: no other player found.")
				return
			end
			local result, reason = directRoute(targetRoot)
			local text = result and "Direct run would work: clear straight line to the nearest player."
				or "Direct run would NOT be used: " .. tostring(reason) .. "."
			print("[Direct run test] " .. targetRoot.Parent.Name .. ": " .. text)
			notify(text)
		end)
	end,
})

debugTab:CreateToggle({ --
	Name = "Verbose flight log", --
	CurrentValue = false, --
	Flag = "VerboseFlights", --
	Callback = function(value) --
		verboseFlights = value
	end,
})

debugTab:CreateButton({ --
	Name = "Print learned moves", --
	Callback = function() --
		task.spawn(function()
			local rows = {}
			for key, memory in pairs(linkMemory) do
				table.insert(rows, { key = key, memory = memory, fails = decayedFails(memory) })
			end
			print(string.format("[Moving cool] %d learned moves. Most failing:", #rows))
			table.sort(rows, function(a, b) return a.fails > b.fails end)
			for i = 1, math.min(8, #rows) do
				local row = rows[i]
				if row.fails < 0.05 then break end
				print(string.format("   %s   %d ok / %.1f failed%s", row.key, row.memory.ok, row.fails,
					row.memory.avg and string.format(", takes %.2fs", row.memory.avg) or ""))
			end
			print("[Moving cool] Most proven:")
			table.sort(rows, function(a, b) return a.memory.ok > b.memory.ok end)
			for i = 1, math.min(8, #rows) do
				local row = rows[i]
				if row.memory.ok == 0 then break end
				print(string.format("   %s   %d ok / %.1f failed%s", row.key, row.memory.ok, row.fails,
					row.memory.avg and string.format(", takes %.2fs", row.memory.avg) or ""))
			end
			for kind, c in pairs(calibration) do
				print(string.format("[Moving cool] calibration %s: jump x%.2f, speed x%.2f, jump pressed %.2fs early",
					kind, c.vy or 1, c.h or 1, c.lead or K.DEFAULT_LEAD[kind] or 0.08))
			end
			print("[Moving cool] Recipes (how the best try of each move was done):")
			local shown = 0
			for _, row in ipairs(rows) do
				if row.memory.recipe and shown < 8 then
					shown += 1
					print(string.format("   %s: %s", row.key, F.recipeText(row.memory.recipe)))
				end
			end
			print(string.format("[Moving cool] dodge window %.2fs", jukeWindow))
			print("[Moving cool] " .. scoreLabelFor())
			notify(string.format("%d learned moves printed to the console.", #rows))
		end)
	end,
})

debugTab:CreateButton({ --
	Name = "Forget learned moves", --
	Callback = function() --
		table.clear(linkMemory)
		table.clear(calibration)
		memoryCount, walkHazards = 0, 0
		jukeWindow = K.JUKE_WINDOW
		shared_env.MovingCoolJukeWindow = nil
		score.points, score.rewards, score.penalties, score.confusions = 0, 0, 0, 0
		fleeStrictness = 0
		shared_env.MovingCoolFlee = 0
		notify("Learned moves forgotten.")
	end,
})

-- Lets an outside test switch the bot on or off without clicking the toggle
shared_env.MovingCoolSet = function(value)
	if value then startMovingCool() else stopMovingCool() end
end

-- Read-only peek at the scanner's memory, for debugging from outside
shared_env.MovingCoolDebug = function()
	local _, humanoid, rootPart = getLiveCharacter()
	return {
		cache = cache, route = route, routeIndex = routeIndex,
		ctx = rootPart and makeContext(humanoid, rootPart),
		travelTime = travelTime,
		linkMemory = linkMemory, calibration = calibration, jukeWindow = jukeWindow,
		pausePlanner = function(value) plannerPaused = value end,
		runRoute = function(newRoute)
			route = newRoute
			setStep(2)
		end,
		forceSqueeze = function(threatPos)
			local _, hum, root = getLiveCharacter()
			if not root then return "no character" end
			local data = getCache(makeContext(hum, root))
			if not data.squeezes or #data.squeezes == 0 then return "no squeeze edges on this map" end
			local spot
			if threatPos then
				spot = F.pickSqueeze(hum, root, threatPos)
			else
				local best = math.huge
				for _, s in ipairs(data.squeezes) do
					local d = flatten(s.edge + s.n * K.SQUEEZE_RUNUP - root.Position).Magnitude
					if d < best and s.part.Parent then spot, best = s, d end
				end
			end
			if not spot then return "no usable squeeze edge" end
			F.startSqueeze(spot, nil)
			return "started at " .. F.vecText(spot.edge) .. " fling " .. F.vecText(spot.n)
		end,
		escapeState = function() return escape and escape.phase or "none" end,
	}
end

-- The next run of this script calls this before opening its own window
shared_env.WalkForwardCleanup = function()
	stopMovingCool()
	setPlayerCollisions(false)
	bodyProbe:Destroy()
	markerTemplate:Destroy()
	speedConnection:Disconnect()
	methodConnection:Disconnect()
	for _, connection in ipairs(roundConnections) do
		connection:Disconnect()
	end
	pcall(function()
		Rayfield:Destroy()
	end)
end
