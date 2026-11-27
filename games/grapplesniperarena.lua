--[[
    ██████╗ ██████╗ ███╗   ██╗    ██╗  ██╗██╗   ██╗██████╗ 
    ██╔══██╗██╔══██╗████╗  ██║    ██║  ██║██║   ██║██╔══██╗
    ██████╔╝██████╔╝██╔██╗ ██║    ███████║██║   ██║██████╔╝
    ██╔══██╗██╔══██╗██║╚██╗██║    ██╔══██║██║   ██║██╔══██╗
    ██████╔╝██║  ██║██║ ╚████║    ██║  ██║╚██████╔╝██████╔╝
    ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═══╝    ╚═╝  ╚═╝ ╚═════╝ ╚═════╝ 

    BrN Hub™  ·  Grapple Sniper Arena  ·  Rayfield Gen2
    Game: https://www.roblox.com/games/75407502025821/Grapple-Sniper-Arena
]]

if getgenv().BrNHub_Loaded then
    pcall(function() getgenv().BrNHub_Unload() end)
end
getgenv().BrNHub_Loaded = true

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

local Players             = game:GetService("Players")
local RunService          = game:GetService("RunService")
local UserInputService    = game:GetService("UserInputService")
local VirtualUser         = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Lighting            = game:GetService("Lighting")
local TeleportService     = game:GetService("TeleportService")
local HttpService         = game:GetService("HttpService")

local LP = Players.LocalPlayer
local MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local function cam() return workspace.CurrentCamera end

---------------------------------------------------------------------
-- PERFORMANCE STATE
---------------------------------------------------------------------
local Perf = {
    aimHz   = MOBILE and 45 or 120,
    espHz   = MOBILE and 8 or 20,
    botHz   = MOBILE and 1.2 or 0.5,
    restore = {},
}

local Cfg = {
    -- aim
    aimbot        = false,
    aimToggle     = MOBILE,
    silent        = false,
    fullLock      = true,
    headLock      = true,
    sticky        = true,
    syncMouse     = true,
    scriptCam     = false,
    fireMethod    = "Both",
    smooth        = 14,
    fov           = MOBILE and 120 or 160,
    fovCircle     = true,
    aimPart       = "Head",
    sortMode      = "Crosshair",
    maxDistance   = MOBILE and 600 or 900,
    visibleOnly   = false,
    teamCheck     = false,
    targetPlayers = true,
    targetBots    = true,
    prediction    = false,
    predAmount    = 1,
    projSpeed     = 950,
    hitChance     = 100,
    autoShoot     = false,
    fireDelay     = 0.22,
    autoReload    = false,
    reloadAfter   = 1,
    reloadDelay   = 0.35,
    triggerbot    = false,
    triggerDelay  = 0.06,
    autoScope     = false,
    tracer        = not MOBILE,
    -- visuals
    esp           = false,
    espBot        = false,
    espBox        = true,
    espName       = true,
    espHealth     = true,
    espDist       = true,
    espTracer     = false,
    chams         = false,
    espMaxDist    = MOBILE and 500 or 1200,
    watermark     = true,
    -- grapple / combat
    autoGrapple   = false,
    grappleDelay  = 0.45,
    autoDropkick  = false,
    dropkickRange = 22,
    autoSwap      = false,
    swapRange     = 26,
    -- movement
    speed         = 16,
    jumpPower     = 50,
    infJump       = false,
    fly           = false,
    flySpeed      = 90,
    noclip        = false,
    fullbright    = false,
    -- colors
    colEnemy      = Color3.fromRGB(255, 190, 70),
    colTeam       = Color3.fromRGB(120, 255, 150),
    colBot        = Color3.fromRGB(255, 120, 220),
    colFov        = Color3.fromRGB(255, 190, 70),
    colTracer     = Color3.fromRGB(255, 255, 255),
}

local aimHeld, aiming = false, false
local silentSaved, lastShot, shotsFired, lastTrigger, scoped = nil, 0, 0, 0, false
local fps, frameCount, fpsClock = 0, 0, os.clock()

local lockedTarget, lockedScore, lastTargetChar, aimPoint
local savedCamType = nil
local mouseTick = 0

---------------------------------------------------------------------
-- HELPERS
---------------------------------------------------------------------
local function getChar(p)
    local c = p and p.Character
    return (c and c.Parent) and c or nil
end

local function getHum(p)
    local c = getChar(p)
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function alive(p)
    local h = getHum(p)
    return h ~= nil and h.Health > 0
end

local function charAlive(char)
    local h = char and char:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end

local function sameTeam(p)
    return p.Team ~= nil and LP.Team ~= nil and p.Team == LP.Team
end

local function worldToScreen(pos)
    local c = cam()
    if not c then return nil end
    local sp, onScreen = c:WorldToViewportPoint(pos)
    if not onScreen or sp.Z <= 0 then return nil end
    return Vector2.new(sp.X, sp.Y)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function isVisible(pos, char)
    local c = cam()
    if not c then return false end
    rayParams.FilterDescendantsInstances = { LP.Character, char }
    return workspace:Raycast(c.CFrame.Position, pos - c.CFrame.Position, rayParams) == nil
end

local function setCamScriptable(on)
    local c = cam()
    if not c then return end
    if on then
        if c.CameraType ~= Enum.CameraType.Scriptable then
            savedCamType = c.CameraType
            c.CameraType = Enum.CameraType.Scriptable
        end
    elseif savedCamType then
        pcall(function() c.CameraType = savedCamType end)
        savedCamType = nil
    end
end

local function resetLock()
    lockedTarget, lockedScore, aimPoint, lastTargetChar = nil, nil, nil, nil
end

---------------------------------------------------------------------
-- BOT CACHE
---------------------------------------------------------------------
local botCache = {}

local function refreshBots()
    local found = {}
    local function consider(obj)
        if obj:IsA("Model") and obj ~= LP.Character and not Players:GetPlayerFromCharacter(obj) then
            local hum = obj:FindFirstChildOfClass("Humanoid")
            if hum and obj:FindFirstChild("HumanoidRootPart") then
                found[#found + 1] = obj
            end
        end
    end
    for _, obj in ipairs(workspace:GetChildren()) do
        consider(obj)
        if obj:IsA("Folder") or obj:IsA("Model") then
            for _, sub in ipairs(obj:GetChildren()) do
                consider(sub)
                if sub:IsA("Folder") then
                    for _, deep in ipairs(sub:GetChildren()) do consider(deep) end
                end
            end
        end
    end
    botCache = found
end

local botConn = task.spawn(function()
    while true do
        task.wait(Perf.botHz)
        if Cfg.targetBots and (Cfg.aimbot or Cfg.espBot) then
            pcall(refreshBots)
        elseif #botCache > 0 and not Cfg.targetBots then
            botCache = {}
        end
    end
end)

---------------------------------------------------------------------
-- TARGET RESOLUTION (head first)
---------------------------------------------------------------------
local function resolvePart(char)
    if not char then return nil end

    if Cfg.headLock or Cfg.aimPart == "Head" then
        local head = char:FindFirstChild("Head")
        if head and head:IsA("BasePart") then return head end
    end

    if Cfg.aimPart == "Nearest" then
        local c = cam()
        if not c then return nil end
        local center = c.ViewportSize / 2
        local best, bestD = nil, math.huge
        for _, d in ipairs(char:GetChildren()) do
            if d:IsA("BasePart") and d.Name ~= "Handle" then
                local sp = worldToScreen(d.Position)
                if sp then
                    local dist = (sp - center).Magnitude
                    if dist < bestD then best, bestD = d, dist end
                end
            end
        end
        return best
    end

    local part = char:FindFirstChild(Cfg.aimPart)
    if part and part:IsA("BasePart") then return part end
    return char:FindFirstChild("HumanoidRootPart")
end

local function nearestEnemy(range)
    local c = cam()
    if not c then return nil end
    local myPos = c.CFrame.Position
    local best, bestD = nil, range or math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and alive(p) and not sameTeam(p) then
            local char = getChar(p)
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if root then
                local d = (root.Position - myPos).Magnitude
                if d < bestD then
                    best, bestD = { player = p, char = char, pos = root.Position }, d
                end
            end
        end
    end
    return best
end

local function buildCandidates()
    local list = {}
    if Cfg.targetPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and alive(p) and (not Cfg.teamCheck or not sameTeam(p)) then
                local char = getChar(p)
                if char then
                    list[#list + 1] = { char = char, name = p.Name, isBot = false }
                end
            end
        end
    end
    if Cfg.targetBots then
        for _, m in ipairs(botCache) do
            if m.Parent and charAlive(m) then
                list[#list + 1] = { char = m, name = m.Name, isBot = true }
            end
        end
    end
    return list
end

local function getTarget(ignoreFov)
    local c = cam()
    if not c then return nil end
    local center = c.ViewportSize / 2
    local camPos = c.CFrame.Position
    local maxSq = Cfg.maxDistance * Cfg.maxDistance
    local best, bestScore = nil, math.huge

    for _, cand in ipairs(buildCandidates()) do
        local char = cand.char
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            local toRoot = root.Position - camPos
            if toRoot.Magnitude ^ 2 <= maxSq * 1.6 then
                local part = resolvePart(char)
                if part then
                    local pos = part.Position
                    local dist = (pos - camPos).Magnitude
                    if dist <= Cfg.maxDistance then
                        local sp = worldToScreen(pos)
                        if sp then
                            local fovDist = (sp - center).Magnitude
                            if ignoreFov or fovDist <= Cfg.fov then
                                if not Cfg.visibleOnly or isVisible(pos, char) then
                                    local score
                                    if Cfg.sortMode == "Distance" then score = dist
                                    elseif Cfg.sortMode == "Health" then
                                        local h = char:FindFirstChildOfClass("Humanoid")
                                        score = h and h.Health or 100
                                    else score = fovDist end
                                    if score < bestScore then
                                        best, bestScore = {
                                            char = char, part = part, pos = pos,
                                            screen = sp, dist = dist,
                                            name = cand.name, isBot = cand.isBot,
                                            score = score,
                                        }, score
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return best
end

local function targetStillValid(t)
    if not t then return false end
    local char = t.char
    if not char or not char.Parent or not charAlive(char) then return false end
    if t.isBot and not Cfg.targetBots then return false end
    if (not t.isBot) and not Cfg.targetPlayers then return false end

    local c = cam()
    if not c then return false end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return false end

    local dist = (root.Position - c.CFrame.Position).Magnitude
    if dist > Cfg.maxDistance then return false end

    local part = resolvePart(char)
    if not part then return false end
    local sp = worldToScreen(part.Position)
    if not sp then return false end
    if (sp - c.ViewportSize / 2).Magnitude > Cfg.fov * 1.4 then return false end
    if Cfg.visibleOnly and not isVisible(part.Position, char) then return false end

    t.part, t.pos, t.screen, t.dist = part, part.Position, sp, dist
    return true
end

local function findTool(keyword)
    local char = LP.Character
    local bag = LP:FindFirstChild("Backpack")
    for _, cont in ipairs({ char, bag }) do
        if cont then
            for _, t in ipairs(cont:GetChildren()) do
                if t:IsA("Tool") and t.Name:lower():find(keyword) then return t end
            end
        end
    end
    return nil
end

local function equip(tool)
    local hum = getHum(LP)
    if hum and tool and tool.Parent ~= LP.Character then
        pcall(function() hum:EquipTool(tool) end)
    end
end

local function pressKey(key)
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, key, false, game)
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(false, key, false, game)
    end)
end

local function mouseBtn(btn, down)
    pcall(function()
        if down then
            if btn == 2 then mouse2press() else mouse1press() end
        else
            if btn == 2 then mouse2release() else mouse1release() end
        end
    end)
end

---------------------------------------------------------------------
-- DRAWINGS
---------------------------------------------------------------------
local hasDrawing = pcall(function() return Drawing.new("Circle") end)
local fovCircle, tracerLine, wmText, wmTarget

if hasDrawing then
    fovCircle = Drawing.new("Circle")
    fovCircle.Thickness = 1.5
    fovCircle.Filled = false

    tracerLine = Drawing.new("Line")
    tracerLine.Thickness = 1

    wmText = Drawing.new("Text")
    wmText.Size = 15
    wmText.Outline = true
    wmText.Position = Vector2.new(12, 10)

    wmTarget = Drawing.new("Text")
    wmTarget.Size = 15
    wmTarget.Outline = true
    wmTarget.Position = Vector2.new(12, 28)
end

local espData, botEspData = {}, {}

local function killEntry(store, key)
    local d = store[key]
    if not d then return end
    store[key] = nil
    for k, obj in pairs(d) do
        if k == "hl" then
            pcall(function() obj:Destroy() end)
        else
            pcall(function() obj:Remove() end)
        end
    end
end

local function ensureESP(d)
    if not hasDrawing then return end

    if Cfg.espBox and not d.box then
        d.box = Drawing.new("Square")
        d.box.Thickness = 1.5
        d.box.Filled = false
    elseif not Cfg.espBox and d.box then
        pcall(function() d.box:Remove() end)
        d.box = nil
    end

    if Cfg.espName and not d.name then
        d.name = Drawing.new("Text")
        d.name.Size = 14
        d.name.Center = true
        d.name.Outline = true
    elseif not Cfg.espName and d.name then
        pcall(function() d.name:Remove() end)
        d.name = nil
    end

    if Cfg.espHealth and not d.hp then
        d.hpBg = Drawing.new("Line")
        d.hpBg.Thickness = 3
        d.hp = Drawing.new("Line")
        d.hp.Thickness = 3
    elseif not Cfg.espHealth and d.hp then
        pcall(function() d.hpBg:Remove() end)
        pcall(function() d.hp:Remove() end)
        d.hpBg, d.hp = nil, nil
    end

    if Cfg.espDist and not d.dist then
        d.dist = Drawing.new("Text")
        d.dist.Size = 13
        d.dist.Center = true
        d.dist.Outline = true
    elseif not Cfg.espDist and d.dist then
        pcall(function() d.dist:Remove() end)
        d.dist = nil
    end

    if Cfg.espTracer and not d.tracer then
        d.tracer = Drawing.new("Line")
        d.tracer.Thickness = 1
    elseif not Cfg.espTracer and d.tracer then
        pcall(function() d.tracer:Remove() end)
        d.tracer = nil
    end
end

local function drawTarget(store, key, char, label, col, c, vp)
    local d = store[key]
    if not d then
        d = {}
        store[key] = d
    end
    ensureESP(d)

    local root = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    local head = char:FindFirstChild("Head") or root
    if not root or not head then return end

    local dist = (root.Position - c.CFrame.Position).Magnitude
    local topS = worldToScreen(head.Position + Vector3.new(0, 0.6, 0))
    local botS = worldToScreen(root.Position - Vector3.new(0, root.Size.Y * 0.5 + 0.5, 0))

    if topS and botS then
        local h = math.abs(botS.Y - topS.Y)
        local w = math.max(h * 0.5, 8)
        local x = topS.X - w / 2

        if d.box then
            d.box.Visible = true
            d.box.Size = Vector2.new(w, h)
            d.box.Position = Vector2.new(x, topS.Y)
            d.box.Color = col
        end
        if d.name then
            d.name.Visible = true
            d.name.Text = label
            d.name.Position = Vector2.new(topS.X, topS.Y - 18)
            d.name.Color = col
        end
        if d.dist then
            d.dist.Visible = true
            d.dist.Text = ("%dm"):format(math.floor(dist))
            d.dist.Position = Vector2.new(topS.X, botS.Y + 2)
            d.dist.Color = col
        end
        if d.hp and d.hpBg and hum then
            local frac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
            d.hpBg.Visible = true
            d.hp.Visible = true
            d.hpBg.From = Vector2.new(x - 5, topS.Y)
            d.hpBg.To = Vector2.new(x - 5, botS.Y)
            d.hpBg.Color = Color3.fromRGB(25, 25, 25)
            d.hp.From = Vector2.new(x - 5, botS.Y - h * frac)
            d.hp.To = Vector2.new(x - 5, botS.Y)
            d.hp.Color = Color3.fromRGB(90, 240, 120):Lerp(Color3.fromRGB(240, 70, 70), 1 - frac)
        end
        if d.tracer then
            d.tracer.Visible = true
            d.tracer.From = Vector2.new(vp.X / 2, vp.Y)
            d.tracer.To = Vector2.new(x + w / 2, botS.Y)
            d.tracer.Color = col
        end
    else
        for k, o in pairs(d) do
            if k ~= "hl" then pcall(function() o.Visible = false end) end
        end
    end

    if Cfg.chams then
        if not d.hl then
            local hl = Instance.new("Highlight")
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.FillTransparency = 0.65
            hl.Parent = char
            d.hl = hl
        end
        d.hl.FillColor = col
        d.hl.OutlineColor = col
    elseif d.hl then
        pcall(function() d.hl:Destroy() end)
        d.hl = nil
    end
end

---------------------------------------------------------------------
-- FIRE
---------------------------------------------------------------------
local function fire(target)
    lastShot = os.clock()
    local char = LP.Character
    local tool = char and char:FindFirstChildOfClass("Tool")

    if Cfg.silent and target and target.screen then
        pcall(function() VirtualUser:ClickButton1(target.screen) end)
    else
        local method = Cfg.fireMethod
        if (method == "Tool" or method == "Both") and tool then
            pcall(function() tool:Activate() end)
        end
        if method == "Mouse" or method == "Both" then
            local c = cam()
            local pos = c and (c.ViewportSize / 2) or Vector2.zero
            pcall(function() VirtualUser:ClickButton1(pos) end)
        end
    end

    if Cfg.autoReload then
        shotsFired += 1
        if shotsFired >= math.max(Cfg.reloadAfter, 1) then
            shotsFired = 0
            task.delay(Cfg.reloadDelay, function() pressKey(Enum.KeyCode.R) end)
        end
    end
end

---------------------------------------------------------------------
-- CAMERA STEP
-- runs AFTER Roblox's own camera update, so position is always current
---------------------------------------------------------------------
local function cameraStep(dt)
    local c = cam()
    if not c then return end

    local active = Cfg.aimbot and (aimHeld or Cfg.aimToggle)
    if not active or Cfg.silent then
        if Cfg.scriptCam then setCamScriptable(false) end
        return
    end

    local t = lockedTarget
    if not t or not t.pos or not t.char or not t.char.Parent then return end

    if Cfg.scriptCam then setCamScriptable(true) end

    local raw = t.pos
    if Cfg.prediction then
        raw += t.part.AssemblyLinearVelocity
- (t.dist / math.max(Cfg.projSpeed, 1))
- Cfg.predAmount
    end

    if aimPoint then
        aimPoint = aimPoint:Lerp(raw, 1 - math.exp(-26 * dt))
    else
        aimPoint = raw
    end

    -- position comes from the live camera, only rotation is applied
    local desired = CFrame.new(c.CFrame.Position, aimPoint)
    local angle = c.CFrame.LookVector:Angle(desired.LookVector)

    if angle > 0.0012 then
        local alpha
        if Cfg.fullLock then
            alpha = 1 - math.exp(-45 * dt)
        else
            alpha = 1 - math.exp(-Cfg.smooth * dt)
        end
        c.CFrame = c.CFrame:Lerp(desired, math.clamp(alpha, 0.05, 1))
    end

    -- cursor parked on the head for mouse-based hitscan, lightly rate limited
    if Cfg.syncMouse and angle > 0.0012 then
        mouseTick += 1
        if mouseTick % 2 == 0 then
            local sp = worldToScreen(aimPoint)
            if sp then
                local delta = sp - UserInputService:GetMouseLocation()
                if delta.Magnitude > 1.5 then
                    pcall(function() mousemoverel(delta.X, delta.Y) end)
                end
            end
        end
    end
end

RunService:BindToRenderStep("BrNAimCam", Enum.RenderPriority.Camera.Value + 1, cameraStep)

---------------------------------------------------------------------
-- MAIN LOOP (target acquisition + firing)
---------------------------------------------------------------------
local aimAcc = 0
local mainConn = RunService.RenderStepped:Connect(function(dt)
    local c = cam()
    if not c then return end

    frameCount += 1
    if os.clock() - fpsClock >= 1 then
        fps = frameCount
        frameCount = 0
        fpsClock = os.clock()
    end

    local vp = c.ViewportSize

    if fovCircle then
        fovCircle.Radius = Cfg.fov
        fovCircle.Position = vp / 2
        fovCircle.Color = Cfg.colFov
        fovCircle.Visible = Cfg.aimbot and Cfg.fovCircle
    end

    if wmText then
        wmText.Visible = Cfg.watermark
        wmText.Text = ("BrN Hub™  |  %d fps  |  %s%s"):format(
            fps,
            Cfg.silent and "SILENT" or (Cfg.fullLock and "LOCK" or "SMOOTH"),
            Cfg.aimbot and "" or "  (idle)")
        wmText.Color = Color3.fromRGB(255, 220, 140)
    end

    aimAcc += dt
    if aimAcc < 1 / Perf.aimHz then return end
    aimAcc = 0

    aiming = Cfg.aimbot and (aimHeld or Cfg.aimToggle)

    local target
    if aiming then
        if Cfg.sticky and targetStillValid(lockedTarget) then
            target = lockedTarget
        else
            local fresh = getTarget(false)
            if fresh then
                if Cfg.sticky and lockedTarget and targetStillValid(lockedTarget)
                    and lockedScore and fresh.score > lockedScore * 0.85 then
                    target = lockedTarget
                else
                    target = fresh
                    if Cfg.sticky then
                        lockedTarget, lockedScore = fresh, fresh.score
                    end
                end
            end
        end
    end

    -- snap on new target so acquisition is instant, no glide-in
    if target and target.char ~= lastTargetChar then
        lastTargetChar = target.char
        aimPoint = target.pos
        local cc = cam()
        if cc and not Cfg.silent then
            cc.CFrame = CFrame.new(cc.CFrame.Position, target.pos)
        end
    end

    if wmTarget then
        wmTarget.Visible = Cfg.watermark
        wmTarget.Text = target
            and ("target: %s%s  [%dm]"):format(target.isBot and "[bot] " or "", target.name, math.floor(target.dist))
            or "target: —"
        wmTarget.Color = target and target.isBot and Cfg.colBot or Cfg.colEnemy
    end

    if tracerLine then
        if Cfg.tracer and target and target.screen then
            tracerLine.From = Vector2.new(vp.X / 2, vp.Y)
            tracerLine.To = target.screen
            tracerLine.Color = Cfg.colTracer
            tracerLine.Visible = true
        else
            tracerLine.Visible = false
        end
    end

    if target then
        if Cfg.silent then
            if not silentSaved then silentSaved = UserInputService:GetMouseLocation() end
            local sp = target.screen or worldToScreen(target.pos)
            if sp then
                local delta = sp - UserInputService:GetMouseLocation()
                if delta.Magnitude > 0.5 then pcall(function() mousemoverel(delta.X, delta.Y) end) end
            end
        end

        if Cfg.autoScope and not scoped then
            scoped = true
            mouseBtn(2, true)
        end

        if Cfg.autoShoot and (os.clock() - lastShot) >= Cfg.fireDelay then
            if Cfg.hitChance >= 100 or math.random(1, 100) <= Cfg.hitChance then
                fire(target)
            end
        end
    else
        if Cfg.silent and silentSaved then
            local back = silentSaved - UserInputService:GetMouseLocation()
            if back.Magnitude > 0.5 then pcall(function() mousemoverel(back.X, back.Y) end) end
            silentSaved = nil
        end
        if not aiming then resetLock() end
    end

    if not aiming and scoped then
        scoped = false
        mouseBtn(2, false)
    end

    if Cfg.triggerbot and (os.clock() - lastTrigger) >= Cfg.triggerDelay then
        local mp = UserInputService:GetMouseLocation()
        local ray = c:ViewportPointToRay(mp.X, mp.Y)
        rayParams.FilterDescendantsInstances = { LP.Character }
        local hit = workspace:Raycast(ray.Origin, ray.Direction * Cfg.maxDistance, rayParams)
        if hit and hit.Instance then
            local model = hit.Instance:FindFirstAncestorOfClass("Model")
            if model then
                local plr = Players:GetPlayerFromCharacter(model)
                local isPlayer = plr ~= nil and plr ~= LP
                local isBot = not plr and charAlive(model)
                if (isPlayer and (not Cfg.teamCheck or not sameTeam(plr))) or (isBot and Cfg.targetBots) then
                    lastTrigger = os.clock()
                    local char = LP.Character
                    local tool = char and char:FindFirstChildOfClass("Tool")
                    if tool then pcall(function() tool:Activate() end) end
                end
            end
        end
    end
end)

---------------------------------------------------------------------
-- ESP LOOP
---------------------------------------------------------------------
local espConn = task.spawn(function()
    while true do
        task.wait(1 / Perf.espHz)
        local c = cam()
        if not c then continue end
        local vp = c.ViewportSize
        local seenP, seenB = {}, {}

        if Cfg.esp and hasDrawing then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LP then
                    local char = getChar(p)
                    if char and charAlive(char) then
                        local root = char:FindFirstChild("HumanoidRootPart")
                        if root and (root.Position - c.CFrame.Position).Magnitude <= Cfg.espMaxDist then
                            seenP[p] = true
                            drawTarget(espData, p, char, p.Name, sameTeam(p) and Cfg.colTeam or Cfg.colEnemy, c, vp)
                        end
                    end
                end
            end
            for k in pairs(espData) do
                if not seenP[k] then killEntry(espData, k) end
            end
        elseif not Cfg.esp then
            for k in pairs(espData) do killEntry(espData, k) end
        end

        if Cfg.espBot and hasDrawing then
            for _, m in ipairs(botCache) do
                if m.Parent and charAlive(m) then
                    local root = m:FindFirstChild("HumanoidRootPart")
                    if root and (root.Position - c.CFrame.Position).Magnitude <= Cfg.espMaxDist then
                        seenB[m] = true
                        drawTarget(botEspData, m, m, "[bot] " .. m.Name, Cfg.colBot, c, vp)
                    end
                end
            end
            for k in pairs(botEspData) do
                if not seenB[k] then killEntry(botEspData, k) end
            end
        elseif not Cfg.espBot then
            for k in pairs(botEspData) do killEntry(botEspData, k) end
        end
    end
end)

---------------------------------------------------------------------
-- GRAPPLE / COMBAT LOOP
---------------------------------------------------------------------
local combatConn = task.spawn(function()
    while true do
        task.wait(0.1)
        local char = LP.Character
        local hum = getHum(LP)

        if char and hum and hum.Health > 0 then
            if Cfg.autoGrapple then
                local tool = findTool("grapple") or findTool("hook")
                if tool then
                    if tool.Parent ~= char then equip(tool) end
                    pcall(function() tool:Activate() end)
                    task.wait(Cfg.grappleDelay)
                end
            end

            if Cfg.autoDropkick then
                if nearestEnemy(Cfg.dropkickRange) then
                    local melee = findTool("knife") or findTool("melee") or findTool("blade")
                    if melee then
                        if melee.Parent ~= char then equip(melee) end
                        pcall(function() melee:Activate() end)
                        task.wait(0.25)
                    end
                end
            end

            if Cfg.autoSwap then
                local near = nearestEnemy(Cfg.swapRange)
                if near then
                    local melee = findTool("knife") or findTool("melee")
                    if melee then equip(melee) end
                else
                    local sniper = findTool("sniper") or findTool("rifle")
                    if sniper then equip(sniper) end
                end
            end
        end
    end
end)

local noclipConn = task.spawn(function()
    while true do
        task.wait(0.25)
        if Cfg.noclip then
            local char = LP.Character
            if char then
                for _, d in ipairs(char:GetDescendants()) do
                    if d:IsA("BasePart") and d.CanCollide then d.CanCollide = false end
                end
            end
        end
    end
end)

-- fly
local flyConn, flyBV, flyBG
local function stopFly()
    if flyConn then flyConn:Disconnect(); flyConn = nil end
    if flyBV then flyBV:Destroy(); flyBV = nil end
    if flyBG then flyBG:Destroy(); flyBG = nil end
    local hum = getHum(LP)
    if hum then hum.PlatformStand = false end
end

local function startFly()
    stopFly()
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    flyBV = Instance.new("BodyVelocity")
    flyBV.MaxForce = Vector3.new(1e6, 1e6, 1e6)
    flyBV.Velocity = Vector3.zero
    flyBV.Parent = root
    flyBG = Instance.new("BodyGyro")
    flyBG.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
    flyBG.P = 2000
    flyBG.Parent = root
    local hum = getHum(LP)
    if hum then hum.PlatformStand = true end
    flyConn = RunService.RenderStepped:Connect(function()
        local c = cam()
        if not c or not flyBV then return end
        local dir = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += c.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= c.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= c.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += c.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
        flyBV.Velocity = dir.Magnitude > 0 and dir.Unit * Cfg.flySpeed or Vector3.zero
        flyBG.CFrame = c.CFrame
    end)
end

local jumpConn = UserInputService.JumpRequest:Connect(function()
    if Cfg.infJump then
        local hum = getHum(LP)
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

local idleConn = LP.Idled:Connect(function()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.zero)
    end)
end)

local removeConn = Players.PlayerRemoving:Connect(function(p) killEntry(espData, p) end)

---------------------------------------------------------------------
-- FX STRIPPING / FPS BOOST
---------------------------------------------------------------------
local function stripClass(cls, prop)
    if Perf.restore[cls] then return end
    local saved = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA(cls) then
            saved[d] = d[prop]
            pcall(function()
                if prop == "Enabled" then d.Enabled = false else d[prop] = 1 end
            end)
        end
    end
    Perf.restore[cls] = saved
end

local function restoreClass(cls)
    local saved = Perf.restore[cls]
    if not saved then return end
    local prop = (cls == "Decal" or cls == "Texture") and "Transparency" or "Enabled"
    for obj, val in pairs(saved) do
        if obj and obj.Parent then
            pcall(function() obj[prop] = val end)
        end
    end
    Perf.restore[cls] = nil
end

local lightSave = {}
local function killLighting()
    if next(lightSave) then return end
    for _, e in ipairs(Lighting:GetChildren()) do
        if e:IsA("PostEffect") then
            lightSave[e] = e.Enabled
            pcall(function() e.Enabled = false end)
        elseif e:IsA("Atmosphere") then
            lightSave[e] = e.Density
            pcall(function() e.Density = 0 end)
        end
    end
    lightSave[Lighting] = { Lighting.GlobalShadows, Lighting.ShadowSoftness }
    Lighting.GlobalShadows = false
    Lighting.ShadowSoftness = 0.02
    pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
end

local function restoreLighting()
    for obj, val in pairs(lightSave) do
        if obj == Lighting then
            Lighting.GlobalShadows = val[1]
            Lighting.ShadowSoftness = val[2]
        elseif obj and obj.Parent then
            if obj:IsA("Atmosphere") then
                pcall(function() obj.Density = val end)
            else
                pcall(function() obj.Enabled = val end)
            end
        end
    end
    table.clear(lightSave)
    pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level08 end)
end

local function restoreAll()
    for cls in pairs(Perf.restore) do restoreClass(cls) end
    restoreLighting()
end

---------------------------------------------------------------------
-- WINDOW
---------------------------------------------------------------------
local window = Rayfield:CreateWindow({
    name = "BrN Hub™",
    subtitle = "Grapple Sniper Arena",
    sidebarLayout = true,
    theme = "cobalt",
    icon = 93364949241311,
    configuration = {
        autoSave = true,
        autoLoad = true,
        fileName = "BrNHub_GSA",
    },
})

window:Toast({
    title = "BrN Hub™ loaded",
    subtitle = "Head lock · players + bots",
    duration = 4,
})

---------------------------------------------------------------------
-- TAB: AIMING
---------------------------------------------------------------------
local aimTab = window:CreateTab({ name = "Aiming", icon = 93364949241311 })

aimTab:CreateSection({ name = "Master" })
aimTab:CreateToggle({
    name = "Aimbot", flag = "aimbot", value = false,
    callback = function(v)
        Cfg.aimbot = v
        if v then pcall(refreshBots) else resetLock() end
    end,
})
aimTab:CreateToggle({
    name = "Aim Toggle (no key needed)", flag = "aimToggle", value = MOBILE,
    callback = function(v) Cfg.aimToggle = v end,
})
aimTab:CreateKeybind({
    name = "Aim Key (hold)", value = Enum.KeyCode.E, hold = true, holdThreshold = 0.05,
    callback = function(v) aimHeld = v end,
})
aimTab:CreateDropdown({
    name = "Aim Mode",
    options = { "Camera Smooth", "Camera Full Lock", "Silent (mouse)" },
    value = "Camera Full Lock",
    callback = function(sel)
        Cfg.silent = sel == "Silent (mouse)"
        Cfg.fullLock = sel == "Camera Full Lock"
        resetLock()
    end,
})
aimTab:CreateToggle({
    name = "Full Lock (hard head lock)", flag = "fullLock", value = true,
    callback = function(v) Cfg.fullLock = v end,
})
aimTab:CreateSlider({
    name = "Smooth Speed", range = { 1, 40 }, increment = 1, value = 14,
    callback = function(v) Cfg.smooth = v end,
})
aimTab:CreateToggle({
    name = "Sticky Target", flag = "sticky", value = true,
    callback = function(v)
        Cfg.sticky = v
        if not v then resetLock() end
    end,
})
aimTab:CreateToggle({
    name = "Head Lock (force Head)", flag = "headLock", value = true,
    callback = function(v) Cfg.headLock = v end,
})
aimTab:CreateToggle({
    name = "Sync Mouse To Target", flag = "syncMouse", value = true,
    callback = function(v) Cfg.syncMouse = v end,
})
aimTab:CreateToggle({
    name = "Scripted Camera (experimental)", flag = "scriptCam", value = false,
    description = "Off = keeps your body turning normally. On = camera fully owned",
    callback = function(v)
        Cfg.scriptCam = v
        if not v then pcall(function() setCamScriptable(false) end) end
    end,
})
aimTab:CreateDropdown({
    name = "Fire Method",
    options = { "Both", "Tool Activate", "Mouse Click" },
    value = "Both",
    callback = function(sel)
        Cfg.fireMethod = (sel == "Tool Activate") and "Tool" or (sel == "Mouse Click") and "Mouse" or "Both"
    end,
})

aimTab:CreateSection({ name = "Targeting" })
aimTab:CreateToggle({
    name = "Target Players", flag = "targetPlayers", value = true,
    callback = function(v) Cfg.targetPlayers = v end,
})
aimTab:CreateToggle({
    name = "Target Bots", flag = "targetBots", value = true,
    callback = function(v)
        Cfg.targetBots = v
        if v then pcall(refreshBots) end
    end,
})
aimTab:CreateSlider({
    name = "FOV Radius", range = { 20, 700 }, increment = 5, value = Cfg.fov, suffix = "px",
    callback = function(v) Cfg.fov = v end,
})
aimTab:CreateToggle({
    name = "Show FOV Circle", flag = "fovCircle", value = true,
    callback = function(v) Cfg.fovCircle = v end,
})
aimTab:CreateColorPicker({
    name = "FOV Circle Color", color = Color3.fromRGB(255, 190, 70),
    callback = function(c) Cfg.colFov = c end,
})
aimTab:CreateDropdown({
    name = "Aim Part (if Head Lock off)",
    options = { "Head", "UpperTorso", "HumanoidRootPart", "Nearest" },
    value = "Head",
    callback = function(sel) Cfg.aimPart = sel end,
})
aimTab:CreateDropdown({
    name = "Target Priority",
    options = { "Crosshair", "Distance", "Health" },
    value = "Crosshair",
    callback = function(sel) Cfg.sortMode = sel end,
})
aimTab:CreateSlider({
    name = "Max Distance", range = { 50, 2500 }, increment = 50, value = Cfg.maxDistance, suffix = " studs",
    callback = function(v) Cfg.maxDistance = v end,
})
aimTab:CreateToggle({
    name = "Visible Only (wall check)", flag = "visibleOnly", value = false,
    callback = function(v) Cfg.visibleOnly = v end,
})
aimTab:CreateToggle({
    name = "Team Check", flag = "teamCheck", value = false,
    callback = function(v) Cfg.teamCheck = v end,
})
aimTab:CreateToggle({
    name = "Prediction", flag = "prediction", value = false,
    callback = function(v) Cfg.prediction = v end,
})
aimTab:CreateSlider({
    name = "Prediction Strength", range = { 0.1, 3 }, increment = 0.1, value = 1,
    callback = function(v) Cfg.predAmount = v end,
})
aimTab:CreateSlider({
    name = "Projectile Speed", range = { 200, 5000 }, increment = 50, value = 950, suffix = " s/s",
    callback = function(v) Cfg.projSpeed = v end,
})

aimTab:CreateSection({ name = "Firing" })
aimTab:CreateToggle({
    name = "Auto Shoot", flag = "autoShoot", value = false,
    callback = function(v) Cfg.autoShoot = v end,
})
aimTab:CreateSlider({
    name = "Fire Delay", range = { 0.05, 1.5 }, increment = 0.01, value = 0.22, suffix = "s",
    callback = function(v) Cfg.fireDelay = v end,
})
aimTab:CreateToggle({
    name = "Auto Reload", flag = "autoReload", value = false,
    callback = function(v) Cfg.autoReload = v end,
})
aimTab:CreateSlider({
    name = "Reload After Shots", range = { 1, 10 }, increment = 1, value = 1,
    callback = function(v) Cfg.reloadAfter = v end,
})
aimTab:CreateSlider({
    name = "Hit Chance", range = { 0, 100 }, increment = 5, value = 100, suffix = "%",
    callback = function(v) Cfg.hitChance = v end,
})
aimTab:CreateToggle({
    name = "Triggerbot", flag = "triggerbot", value = false,
    callback = function(v) Cfg.triggerbot = v end,
})
aimTab:CreateSlider({
    name = "Trigger Delay", range = { 0.01, 0.5 }, increment = 0.01, value = 0.06, suffix = "s",
    callback = function(v) Cfg.triggerDelay = v end,
})
aimTab:CreateToggle({
    name = "Auto Scope", flag = "autoScope", value = false,
    callback = function(v) Cfg.autoScope = v end,
})
aimTab:CreateToggle({
    name = "Aim Tracer", flag = "tracer", value = not MOBILE,
    callback = function(v) Cfg.tracer = v end,
})
aimTab:CreateColorPicker({
    name = "Tracer Color", color = Color3.fromRGB(255, 255, 255),
    callback = function(c) Cfg.colTracer = c end,
})

---------------------------------------------------------------------
-- TAB: VISUALS
---------------------------------------------------------------------
local visTab = window:CreateTab({ name = "Visuals", icon = 6023426926 })

visTab:CreateSection({ name = "Player ESP" })
visTab:CreateToggle({
    name = "Player ESP", flag = "esp", value = false,
    callback = function(v) Cfg.esp = v end,
})
visTab:CreateSection({ name = "Bot ESP" })
visTab:CreateToggle({
    name = "Bot ESP", flag = "espBot", value = false,
    callback = function(v)
        Cfg.espBot = v
        if v then pcall(refreshBots) end
    end,
})

visTab:CreateSection({ name = "Elements" })
visTab:CreateToggle({
    name = "Box", flag = "espBox", value = true,
    callback = function(v) Cfg.espBox = v end,
})
visTab:CreateToggle({
    name = "Name", flag = "espName", value = true,
    callback = function(v) Cfg.espName = v end,
})
visTab:CreateToggle({
    name = "Health Bar", flag = "espHealth", value = true,
    callback = function(v) Cfg.espHealth = v end,
})
visTab:CreateToggle({
    name = "Distance", flag = "espDist", value = true,
    callback = function(v) Cfg.espDist = v end,
})
visTab:CreateToggle({
    name = "Tracers", flag = "espTracer", value = false,
    callback = function(v) Cfg.espTracer = v end,
})
visTab:CreateToggle({
    name = "Chams (Highlight)", flag = "chams", value = false,
    callback = function(v) Cfg.chams = v end,
})
visTab:CreateSlider({
    name = "ESP Max Distance", range = { 100, 3000 }, increment = 50, value = Cfg.espMaxDist, suffix = " studs",
    callback = function(v) Cfg.espMaxDist = v end,
})

visTab:CreateSection({ name = "Colors" })
visTab:CreateColorPicker({
    name = "Enemy Color", color = Color3.fromRGB(255, 190, 70),
    callback = function(c) Cfg.colEnemy = c end,
})
visTab:CreateColorPicker({
    name = "Teammate Color", color = Color3.fromRGB(120, 255, 150),
    callback = function(c) Cfg.colTeam = c end,
})
visTab:CreateColorPicker({
    name = "Bot Color", color = Color3.fromRGB(255, 120, 220),
    callback = function(c) Cfg.colBot = c end,
})

visTab:CreateSection({ name = "Overlay" })
visTab:CreateToggle({
    name = "Watermark", flag = "watermark", value = true,
    callback = function(v) Cfg.watermark = v end,
})

---------------------------------------------------------------------
-- TAB: GRAPPLE
---------------------------------------------------------------------
local grTab = window:CreateTab({ name = "Grapple", icon = 6035047379 })

grTab:CreateSection({ name = "Automation" })
grTab:CreateToggle({
    name = "Auto Grapple (spam hook)", flag = "autoGrapple", value = false,
    callback = function(v) Cfg.autoGrapple = v end,
})
grTab:CreateSlider({
    name = "Grapple Interval", range = { 0.15, 1.2 }, increment = 0.05, value = 0.45, suffix = "s",
    callback = function(v) Cfg.grappleDelay = v end,
})
grTab:CreateToggle({
    name = "Auto Dropkick", flag = "autoDropkick", value = false,
    callback = function(v) Cfg.autoDropkick = v end,
})
grTab:CreateSlider({
    name = "Dropkick Range", range = { 8, 60 }, increment = 1, value = 22, suffix = " studs",
    callback = function(v) Cfg.dropkickRange = v end,
})
grTab:CreateToggle({
    name = "Auto Weapon Swap", flag = "autoSwap", value = false,
    callback = function(v) Cfg.autoSwap = v end,
})
grTab:CreateSlider({
    name = "Swap Range", range = { 10, 80 }, increment = 1, value = 26, suffix = " studs",
    callback = function(v) Cfg.swapRange = v end,
})

grTab:CreateSection({ name = "Manual" })
grTab:CreateButton({
    name = "Equip Grapple",
    callback = function()
        local t = findTool("grapple") or findTool("hook")
        if t then equip(t) end
    end,
})
grTab:CreateButton({
    name = "Grapple To Nearest Enemy",
    callback = function()
        local t = findTool("grapple") or findTool("hook")
        local near = nearestEnemy(600)
        local c = cam()
        if t and near and c then
            equip(t)
            task.wait(0.1)
            c.CFrame = CFrame.new(c.CFrame.Position, near.pos)
            task.wait(0.05)
            pcall(function() t:Activate() end)
        end
    end,
})
grTab:CreateButton({
    name = "Equip Knife",
    callback = function()
        local t = findTool("knife") or findTool("melee")
        if t then equip(t) end
    end,
})
grTab:CreateButton({
    name = "Rescan Bots",
    callback = function()
        pcall(refreshBots)
        window:Notify({ title = "Bots scanned", content = ("%d bot(s) found."):format(#botCache), duration = 3 })
    end,
})

---------------------------------------------------------------------
-- TAB: MOVEMENT
---------------------------------------------------------------------
local mvTab = window:CreateTab({ name = "Movement", icon = 6023426926 })

mvTab:CreateSection({ name = "Character" })
mvTab:CreateSlider({
    name = "Walk Speed", range = { 8, 300 }, increment = 1, value = 16,
    callback = function(v)
        Cfg.speed = v
        local hum = getHum(LP)
        if hum then hum.WalkSpeed = v end
    end,
})
mvTab:CreateSlider({
    name = "Jump Power", range = { 20, 300 }, increment = 1, value = 50,
    callback = function(v)
        Cfg.jumpPower = v
        local hum = getHum(LP)
        if hum then hum.JumpPower = v end
    end,
})
mvTab:CreateToggle({
    name = "Infinite Jump", flag = "infJump", value = false,
    callback = function(v) Cfg.infJump = v end,
})
mvTab:CreateToggle({
    name = "Noclip", flag = "noclip", value = false,
    callback = function(v) Cfg.noclip = v end,
})

mvTab:CreateSection({ name = "Fly" })
mvTab:CreateToggle({
    name = "Fly (WASD / Space / LCTRL)", flag = "fly", value = false,
    callback = function(v)
        Cfg.fly = v
        if v then startFly() else stopFly() end
    end,
})
mvTab:CreateSlider({
    name = "Fly Speed", range = { 10, 400 }, increment = 5, value = 90,
    callback = function(v) Cfg.flySpeed = v end,
})

---------------------------------------------------------------------
-- TAB: PERFORMANCE
---------------------------------------------------------------------
local pfTab = window:CreateTab({ name = "Performance", icon = 6035047379 })

pfTab:CreateSection({ name = "Loop Budget" })
pfTab:CreateSlider({
    name = "Aim Updates / sec", range = { 20, 240 }, increment = 5, value = Perf.aimHz,
    callback = function(v) Perf.aimHz = v end,
})
pfTab:CreateSlider({
    name = "ESP Updates / sec", range = { 2, 60 }, increment = 1, value = Perf.espHz,
    callback = function(v) Perf.espHz = v end,
})
pfTab:CreateSlider({
    name = "Bot Scan / sec", range = { 0.5, 5 }, increment = 0.1, value = 1 / Perf.botHz,
    callback = function(v) Perf.botHz = 1 / math.max(v, 0.5) end,
})

pfTab:CreateSection({ name = "FPS Boost" })
pfTab:CreateToggle({
    name = "Remove Particles", value = false,
    callback = function(v)
        if v then
            stripClass("ParticleEmitter", "Enabled")
            stripClass("Beam", "Enabled")
            stripClass("Trail", "Enabled")
            stripClass("Smoke", "Enabled")
            stripClass("Fire", "Enabled")
            stripClass("Sparkles", "Enabled")
        else
            for _, c in ipairs({ "ParticleEmitter", "Beam", "Trail", "Smoke", "Fire", "Sparkles" }) do
                restoreClass(c)
            end
        end
    end,
})
pfTab:CreateToggle({
    name = "Remove Textures & Decals", value = false,
    callback = function(v)
        if v then
            stripClass("Texture", "Transparency")
            stripClass("Decal", "Transparency")
        else
            restoreClass("Texture")
            restoreClass("Decal")
        end
    end,
})
pfTab:CreateToggle({
    name = "Kill Lighting Effects & Shadows", value = false,
    callback = function(v)
        if v then killLighting() else restoreLighting() end
    end,
})
pfTab:CreateToggle({
    name = "Fullbright", flag = "fullbright", value = false,
    callback = function(v)
        Cfg.fullbright = v
        Lighting.Brightness = v and 3 or 2
        Lighting.Ambient = v and Color3.fromRGB(160, 160, 160) or Color3.fromRGB(70, 70, 70)
        if v then Lighting.ClockTime = 14 end
    end,
})
pfTab:CreateSlider({
    name = "FPS Cap", range = { 30, 240 }, increment = 10, value = 60,
    callback = function(v) pcall(function() setfpscap(v) end) end,
})
pfTab:CreateButton({
    name = "Apply 60 FPS Cap",
    callback = function()
        pcall(function() setfpscap(60) end)
        window:Notify({ title = "FPS cap set", content = "60 FPS applied.", duration = 3 })
    end,
})

pfTab:CreateSection({ name = "Presets" })
pfTab:CreateButton({
    name = "Low Graphics Preset",
    callback = function()
        stripClass("ParticleEmitter", "Enabled")
        stripClass("Trail", "Enabled")
        stripClass("Beam", "Enabled")
        stripClass("Texture", "Transparency")
        stripClass("Decal", "Transparency")
        killLighting()
        Perf.aimHz = 40
        Perf.espHz = 6
        Cfg.chams = false
        Cfg.tracer = false
        Cfg.espTracer = false
        Cfg.visibleOnly = false
        window:Notify({ title = "Low graphics applied", content = "Effects stripped, loops throttled.", duration = 4 })
    end,
})
pfTab:CreateButton({
    name = "Restore Everything",
    callback = function()
        restoreAll()
        window:Notify({ title = "Restored", content = "Effects and lighting returned.", duration = 3 })
    end,
})

---------------------------------------------------------------------
-- TAB: CONFIG
---------------------------------------------------------------------
local cfTab = window:CreateTab({ name = "Config", icon = 93364949241311 })

cfTab:CreateSection({ name = "Session" })
cfTab:CreateButton({
    name = "Rejoin Server",
    callback = function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
    end,
})
cfTab:CreateButton({
    name = "Server Hop",
    callback = function()
        local ok, list = pcall(function()
            return HttpService:JSONDecode(
                game:HttpGet(
                    "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"
                )
            )
        end)
        if not ok or not list or not list.data then
            window:Notify({ title = "Hop failed", content = "Could not fetch servers.", duration = 3 })
            return
        end
        for _, s in ipairs(list.data) do
            if s.playing < s.maxPlayers and s.id ~= game.JobId then
                TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, LP)
                return
            end
        end
        window:Notify({ title = "Hop failed", content = "No open servers.", duration = 3 })
    end,
})
cfTab:CreateButton({
    name = "Copy Job ID",
    callback = function()
        pcall(function() setclipboard(game.JobId) end)
        window:Notify({ title = "Copied", content = game.JobId, duration = 4 })
    end,
})
cfTab:CreateButton({
    name = "Reset Character",
    callback = function()
        local char = LP.Character
        if char then char:BreakJoints() end
    end,
})

cfTab:CreateSection({ name = "Interface" })
cfTab:CreateButton({
    name = "Unload BrN Hub™",
    callback = function()
        pcall(function() getgenv().BrNHub_Unload() end)
        window:Unload()
    end,
})

---------------------------------------------------------------------
-- UNLOAD
---------------------------------------------------------------------
getgenv().BrNHub_Unload = function()
    pcall(function() RunService:UnbindFromRenderStep("BrNAimCam") end)
    pcall(function() mainConn:Disconnect() end)
    pcall(function() jumpConn:Disconnect() end)
    pcall(function() idleConn:Disconnect() end)
    pcall(function() removeConn:Disconnect() end)
    pcall(function() task.cancel(espConn) end)
    pcall(function() task.cancel(combatConn) end)
    pcall(function() task.cancel(noclipConn) end)
    pcall(function() task.cancel(botConn) end)
    pcall(function() stopFly() end)
    pcall(function() restoreAll() end)
    pcall(function() setCamScriptable(false) end)
    for p in pairs(espData) do killEntry(espData, p) end
    for m in pairs(botEspData) do killEntry(botEspData, m) end
    botCache = {}
    if fovCircle then pcall(function() fovCircle:Remove() end) end
    if tracerLine then pcall(function() tracerLine:Remove() end) end
    if wmText then pcall(function() wmText:Remove() end) end
    if wmTarget then pcall(function() wmTarget:Remove() end) end
    getgenv().BrNHub_Loaded = false
end
