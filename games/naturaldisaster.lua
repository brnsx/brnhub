if _G.BrNHub_Unload then pcall(_G.BrNHub_Unload) end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local SoundService = game:GetService("SoundService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")
local Mouse = Players.LocalPlayer:GetMouse()
local LP = Players.LocalPlayer

local Rayfield
do
    local ok, res = pcall(function()
        return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
    end)
    if ok and type(res) == "table" then
        Rayfield = res
    else
        Rayfield = loadstring(game:HttpGet("https://raw.githubusercontent.com/sirius-menu/rayfield/refs/heads/main/source.lua"))()
    end
end

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub, By BreNo",
    Icon = "cloud-lightning",
    LoadingTitle = "BrN Hub, By BreNo",
    LoadingSubtitle = "By BreNo",
    Theme = "Default",
    DisableRayfieldPrompts = true,
    ConfigurationSaving = { Enabled = true, FolderName = "BrNHub", FileName = "config" },
    KeySystem = false
})

local function getChar()
    local c = LP.Character
    if c and c.Parent and c:FindFirstChild("HumanoidRootPart") and c:FindFirstChildOfClass("Humanoid") then
        return c
    end
    return nil
end

local function getHRP()
    local c = getChar()
    return c and c.HumanoidRootPart or nil
end

local function getHum()
    local c = getChar()
    return c and c:FindFirstChildOfClass("Humanoid") or nil
end

local function notify(t, c)
    pcall(function()
        Rayfield:Notify({
            Title = t,
            Content = c,
            Duration = 4,
            Image = "cloud-lightning"
        })
    end)
end

local loops, conns = {}, {}

local function startLoop(name, fn)
    if loops[name] then loops[name]:Disconnect() end
    loops[name] = RunService.Heartbeat:Connect(function(dt)
        local ok, err = pcall(fn, dt)
        if not ok then warn("[BrN Hub, By BreNo] " .. name .. ": " .. tostring(err)) end
    end)
end

local function stopLoop(name)
    if loops[name] then loops[name]:Disconnect() loops[name] = nil end
end

local function setConn(name, conn)
    if conns[name] then conns[name]:Disconnect() end
    conns[name] = conn
end

local function killConn(name)
    if conns[name] then conns[name]:Disconnect() conns[name] = nil end
end

local function tp(pos)
    local hrp = getHRP()
    if not hrp then return end
    pcall(function()
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.CFrame = CFrame.new(pos)
    end)
end

local function inAnyCharacter(part)
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character and part:IsDescendantOf(p.Character) then return true end
    end
    return false
end

local wallCheckEnabled = true

local function hasLineOfSight(originPos, targetPos, targetInstance)
    local cam = Workspace.CurrentCamera
    if not originPos or not targetPos then return true end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignoreList = {}
    if LP.Character then table.insert(ignoreList, LP.Character) end
    if cam then table.insert(ignoreList, cam) end
    params.FilterDescendantsInstances = ignoreList

    local direction = targetPos - originPos
    local result = Workspace:Raycast(originPos, direction, params)

    if not result then
        return true
    end

    if targetInstance and (result.Instance == targetInstance or result.Instance:IsDescendantOf(targetInstance)) then
        return true
    end

    if (result.Position - targetPos).Magnitude <= 3 then
        return true
    end

    return false
end

local SAFE_BASE = Vector3.new(0, 100000, 0)
local SAFE_TOP = SAFE_BASE + Vector3.new(0, 6, 0)
local safePad

local function buildPad()
    if safePad and safePad.Parent then return end
    local p = Instance.new("Part")
    p.Name = "BrNSafePad"
    p.Size = Vector3.new(70, 2, 70)
    p.Position = SAFE_BASE
    p.Anchored = true
    p.CanCollide = true
    p.Transparency = 0.4
    p.Color = Color3.fromRGB(45, 155, 255)
    p.Material = Enum.Material.SmoothPlastic
    p.Parent = Workspace
    safePad = p
end
buildPad()

local speedValue, jumpValue = 16, 50
local flyActive = false
local originalLight = {
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime,
    FogEnd = Lighting.FogEnd,
    GlobalShadows = Lighting.GlobalShadows,
    Ambient = Lighting.Ambient,
    FogStart = Lighting.FogStart
}
local originalGravity = Workspace.Gravity

local function applySpeed(v)
    local h = getHum()
    if h then h.WalkSpeed = v end
end

local function applyJump(v)
    local h = getHum()
    if h then h.UseJumpPower = true h.JumpPower = v end
end

setConn("respawn", LP.CharacterAdded:Connect(function()
    task.wait(1.2)
    applySpeed(speedValue)
    applyJump(jumpValue)
end))

local TabMain = Window:CreateTab("Main", "shield")
local TabPlayer = Window:CreateTab("Player", "move")
local TabTP = Window:CreateTab("Teleports", "map-pin")
local TabVisual = Window:CreateTab("Visual", "sun")
local TabESP = Window:CreateTab("ESP", "eye")
local TabFun = Window:CreateTab("Fun", "wand-2")
local TabSrv = Window:CreateTab("Server", "globe")
local TabInfo = Window:CreateTab("Info", "info")
local TabCfg = Window:CreateTab("Config", "settings")

TabMain:CreateSection("Survival")

local autoSurvive = false

TabMain:CreateToggle({
    Name = "Auto Survive (Auto Win)",
    CurrentValue = false,
    Flag = "AutoSurvive",
    Callback = function(v)
        autoSurvive = v
        if v then
            buildPad()
            startLoop("survive", function()
                if not autoSurvive then return end
                local hrp = getHRP()
                if not hrp then return end
                if (hrp.Position - SAFE_TOP).Magnitude > 6 then
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    hrp.CFrame = CFrame.new(SAFE_TOP)
                end
            end)
            notify("Auto Survive", "Enabled.")
        else
            stopLoop("survive")
        end
    end
})

TabMain:CreateToggle({
    Name = "God Mode",
    CurrentValue = false,
    Flag = "GodMode",
    Callback = function(v)
        if v then
            startLoop("god", function()
                local h = getHum()
                if not h then return end
                if h.MaxHealth < 5000 then h.MaxHealth = math.huge end
                if h.Health < h.MaxHealth then h.Health = h.MaxHealth end
            end)
            notify("God Mode", "Enabled.")
        else
            stopLoop("god")
            local h = getHum()
            if h then h.MaxHealth = 100 h.Health = math.min(h.Health, 100) end
        end
    end
})

TabMain:CreateToggle({
    Name = "Anti Fall Damage",
    CurrentValue = false,
    Flag = "AntiFall",
    Callback = function(v)
        if v then
            setConn("fall", getHum() and getHum().StateChanged:Connect(function(_, new)
                if new == Enum.HumanoidStateType.Landed then
                    task.delay(0.06, function()
                        local h = getHum()
                        if h then h.Health = h.MaxHealth end
                    end)
                end
            end) or nil)
            notify("Anti Fall Damage", "Enabled.")
        else
            killConn("fall")
        end
    end
})

TabMain:CreateToggle({
    Name = "Anti Void",
    CurrentValue = false,
    Flag = "AntiVoid",
    Callback = function(v)
        if v then
            startLoop("void", function()
                local hrp = getHRP()
                if hrp and hrp.Position.Y < -80 then tp(SAFE_TOP) end
            end)
        else
            stopLoop("void")
        end
    end
})

TabMain:CreateToggle({
    Name = "Anti Ragdoll",
    CurrentValue = false,
    Flag = "AntiRagdoll",
    Callback = function(v)
        if v then
            startLoop("ragdoll", function()
                local h = getHum()
                if h and h.PlatformStand and not flyActive then h.PlatformStand = false end
            end)
        else
            stopLoop("ragdoll")
        end
    end
})

TabMain:CreateSection("Utilities")

TabMain:CreateToggle({
    Name = "Anti AFK",
    CurrentValue = false,
    Flag = "AntiAFK",
    Callback = function(v)
        if v then
            startLoop("afk", function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
            end)
        else
            stopLoop("afk")
        end
    end
})

TabMain:CreateToggle({
    Name = "Auto Rejoin on Death",
    CurrentValue = false,
    Flag = "AutoRejoin",
    Callback = function(v)
        if v then
            setConn("rejoin", LP.CharacterAdded:Connect(function(c)
                local h = c:WaitForChild("Humanoid", 10)
                if not h then return end
                h.Died:Connect(function()
                    task.wait(3)
                    pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
                end)
            end))
            notify("Auto Rejoin", "Enabled.")
        else
            killConn("rejoin")
        end
    end
})

TabMain:CreateButton({
    Name = "Rejoin Now",
    Callback = function()
        pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
    end
})

TabMain:CreateButton({
    Name = "Teleport to Safe Platform",
    Callback = function()
        buildPad()
        tp(SAFE_TOP)
    end
})

TabPlayer:CreateSection("Movement")

TabPlayer:CreateSlider({
    Name = "WalkSpeed", Range = { 16, 500 }, Increment = 2, Suffix = "studs/s",
    CurrentValue = 16, Flag = "Speed",
    Callback = function(v) speedValue = v applySpeed(v) end
})

TabPlayer:CreateSlider({
    Name = "Jump Power", Range = { 50, 500 }, Increment = 10, Suffix = "power",
    CurrentValue = 50, Flag = "Jump",
    Callback = function(v) jumpValue = v applyJump(v) end
})

TabPlayer:CreateSlider({
    Name = "Hip Height", Range = { 0, 10 }, Increment = 0.5, Suffix = "studs",
    CurrentValue = 2, Flag = "Hip",
    Callback = function(v)
        local h = getHum()
        if h then h.HipHeight = v end
    end
})

TabPlayer:CreateSlider({
    Name = "Character Scale", Range = { 0.5, 3 }, Increment = 0.1, Suffix = "x",
    CurrentValue = 1, Flag = "Scale",
    Callback = function(v)
        local h = getHum()
        if not h then return end
        pcall(function()
            h.BodyWidthScale = v
            h.BodyHeightScale = v
            h.BodyDepthScale = v
            h.HeadScale = v
        end)
    end
})

local flyBV, flyBG, flySpeed = nil, nil, 90

TabPlayer:CreateToggle({
    Name = "Fly",
    CurrentValue = false,
    Flag = "Fly",
    Callback = function(v)
        local hrp, hum = getHRP(), getHum()
        if v then
            if not hrp or not hum then notify("Fly", "No character found.") return end
            flyActive = true
            flyBV = Instance.new("BodyVelocity")
            flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
            flyBV.Velocity = Vector3.zero
            flyBV.Parent = hrp
            flyBG = Instance.new("BodyGyro")
            flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
            flyBG.P = 90000
            flyBG.Parent = hrp
            hum.PlatformStand = true
            startLoop("fly", function()
                local h = getHRP()
                if not h or not flyBV or not flyBG then return end
                local cam = Workspace.CurrentCamera
                local dir = Vector3.zero
                if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
                if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
                if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
                if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
                if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
                if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.yAxis end
                flyBV.Velocity = dir.Magnitude > 0 and dir.Unit * flySpeed or Vector3.zero
                flyBG.CFrame = cam.CFrame
            end)
        else
            flyActive = false
            stopLoop("fly")
            if flyBV then flyBV:Destroy() flyBV = nil end
            if flyBG then flyBG:Destroy() flyBG = nil end
            local h = getHum()
            if h then h.PlatformStand = false end
        end
    end
})

TabPlayer:CreateSlider({
    Name = "Fly Speed", Range = { 20, 400 }, Increment = 10, Suffix = "studs/s",
    CurrentValue = 90, Flag = "FlySpeed",
    Callback = function(v) flySpeed = v end
})

TabPlayer:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "Noclip",
    Callback = function(v)
        if v then
            startLoop("noclip", function()
                local c = getChar()
                if not c then return end
                for _, p in ipairs(c:GetDescendants()) do
                    if p:IsA("BasePart") then p.CanCollide = false end
                end
            end)
        else
            stopLoop("noclip")
            local c = getChar()
            if c then
                for _, p in ipairs(c:GetDescendants()) do
                    if p:IsA("BasePart") then p.CanCollide = true end
                end
            end
        end
    end
})

TabPlayer:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfJump",
    Callback = function(v)
        if v then
            setConn("jump", UIS.JumpRequest:Connect(function()
                local h = getHum()
                if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
            end))
        else
            killConn("jump")
        end
    end
})

local waterParts = {}

TabPlayer:CreateToggle({
    Name = "Walk on Water",
    CurrentValue = false,
    Flag = "WalkWater",
    Callback = function(v)
        if v then
            startLoop("water", function()
                local hrp = getHRP()
                if not hrp then return end
                local p = Instance.new("Part")
                p.Size = Vector3.new(14, 1, 14)
                p.Anchored = true
                p.CanCollide = true
                p.Transparency = 0.5
                p.Color = Color3.fromRGB(80, 190, 255)
                p.CFrame = hrp.CFrame * CFrame.new(0, -3.2, 0)
                p.Parent = Workspace
                table.insert(waterParts, p)
                task.delay(0.6, function() if p then p:Destroy() end end)
            end)
        else
            stopLoop("water")
            for _, p in ipairs(waterParts) do if p and p.Parent then p:Destroy() end end
            waterParts = {}
        end
    end
})

local hitboxSize

TabPlayer:CreateToggle({
    Name = "Large Hitbox",
    CurrentValue = false,
    Flag = "Hitbox",
    Callback = function(v)
        local hrp = getHRP()
        if not hrp then return end
        if v then
            hitboxSize = hrp.Size
            hrp.Size = Vector3.new(8, 8, 8)
            notify("Hitbox", "Expanded.")
        else
            if hitboxSize then hrp.Size = hitboxSize end
        end
    end
})

TabPlayer:CreateToggle({
    Name = "Anchor Character",
    CurrentValue = false,
    Flag = "Anchor",
    Callback = function(v)
        local hrp = getHRP()
        if hrp then hrp.Anchored = v end
    end
})

TabPlayer:CreateSection("Actions")

TabPlayer:CreateButton({
    Name = "Sit",
    Callback = function()
        local h = getHum()
        if h then h.Sit = true end
    end
})

TabPlayer:CreateButton({
    Name = "Stand Up",
    Callback = function()
        local h = getHum()
        if h then h.Sit = false h.Jump = true end
    end
})

TabPlayer:CreateButton({
    Name = "Reset Character",
    Callback = function()
        local h = getHum()
        if h then h.Health = 0 end
    end
})

TabPlayer:CreateButton({
    Name = "Respawn",
    Callback = function()
        pcall(function() LP:LoadCharacter() end)
    end
})

TabPlayer:CreateButton({
    Name = "Default WalkSpeed",
    Callback = function()
        speedValue = 16
        applySpeed(16)
    end
})

TabPlayer:CreateButton({
    Name = "Default Jump Power",
    Callback = function()
        jumpValue = 50
        applyJump(50)
    end
})

TabTP:CreateSection("Map")

TabTP:CreateButton({ Name = "Safe Platform", Callback = function() buildPad() tp(SAFE_TOP) end })
TabTP:CreateButton({ Name = "Lobby", Callback = function() tp(Vector3.new(-281, 179.5, 343)) end })
TabTP:CreateButton({ Name = "Central Island", Callback = function() tp(Vector3.new(-77, 47.4, -3)) end })

TabTP:CreateButton({
    Name = "Highest Point on Map",
    Callback = function()
        local best, bestY = nil, -math.huge
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") and not inAnyCharacter(obj) then
                if obj.Position.Y > bestY then best, bestY = obj, obj.Position.Y end
            end
        end
        if best then tp(best.Position + Vector3.new(0, 6, 0)) else notify("Teleport", "No point found.") end
    end
})

TabTP:CreateToggle({
    Name = "Auto Climb (Avoid Ground)",
    CurrentValue = false,
    Flag = "AutoClimb",
    Callback = function(v)
        if v then
            startLoop("climb", function()
                local hrp = getHRP()
                if not hrp then return end
                local best, bestY = nil, hrp.Position.Y
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("BasePart") and not inAnyCharacter(obj) then
                        if obj.Position.Y > bestY and (obj.Position - hrp.Position).Magnitude < 400 then
                            best, bestY = obj, obj.Position.Y
                        end
                    end
                end
                if best and (best.Position.Y - hrp.Position.Y) > 12 then
                    tp(best.Position + Vector3.new(0, 6, 0))
                end
            end)
        else
            stopLoop("climb")
        end
    end
})

TabTP:CreateSection("Items")

TabTP:CreateButton({
    Name = "Teleport to Balloon",
    Callback = function()
        local b = Workspace:FindFirstChild("Balloon", true)
        if b and b:IsA("BasePart") then
            tp(b.Position + Vector3.new(0, 3, 0))
        else
            notify("Balloon", "No balloon found on map.")
        end
    end
})

TabTP:CreateToggle({
    Name = "Auto Collect Balloon",
    CurrentValue = false,
    Flag = "AutoBalloon",
    Callback = function(v)
        if v then
            startLoop("balloon", function()
                local b = Workspace:FindFirstChild("Balloon", true)
                if b and b:IsA("BasePart") then tp(b.Position + Vector3.new(0, 3, 0)) end
            end)
        else
            stopLoop("balloon")
        end
    end
})

TabTP:CreateSection("Players")

local playerList = {}

local function refreshPlayers()
    playerList = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then table.insert(playerList, p.Name) end
    end
end
refreshPlayers()

local playerDropdown = TabTP:CreateDropdown({
    Name = "Select Player", Options = playerList, CurrentOption = {},
    MultipleOptions = false, Flag = "PlayerTP", Callback = function() end
})

Players.PlayerAdded:Connect(function()
    task.wait(1)
    refreshPlayers()
    pcall(function() playerDropdown:Refresh(playerList) end)
end)

Players.PlayerRemoving:Connect(function()
    task.wait(0.2)
    refreshPlayers()
    pcall(function() playerDropdown:Refresh(playerList) end)
end)

TabTP:CreateButton({
    Name = "Teleport to Player",
    Callback = function()
        local sel = playerDropdown.CurrentOption
        local name = type(sel) == "table" and sel[1] or sel
        if not name then notify("Teleport", "Select a player first.") return end
        local t = Players:FindFirstChild(name)
        local hrp = t and t.Character and t.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            tp(hrp.Position + Vector3.new(0, 4, 0))
        else
            notify("Teleport", "Player has no character.")
        end
    end
})

TabTP:CreateButton({
    Name = "Random Player",
    Callback = function()
        local list = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                table.insert(list, p)
            end
        end
        if #list == 0 then notify("Teleport", "No players available.") return end
        local t = list[math.random(1, #list)]
        tp(t.Character.HumanoidRootPart.Position + Vector3.new(0, 4, 0))
    end
})

TabTP:CreateSection("Click TP & Waypoints")

TabTP:CreateToggle({
    Name = "Click Teleport",
    CurrentValue = false,
    Flag = "ClickTP",
    Callback = function(v)
        if v then
            setConn("clicktp", UIS.InputBegan:Connect(function(input, gp)
                if gp then return end
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    local hit = Mouse.Hit
                    if hit then tp(hit.Position + Vector3.new(0, 4, 0)) end
                end
            end))
            notify("Click TP", "Enabled.")
        else
            killConn("clicktp")
        end
    end
})

local waypoints, waypointNames = {}, {}

local waypointDropdown = TabTP:CreateDropdown({
    Name = "Saved Waypoint", Options = {}, CurrentOption = {},
    MultipleOptions = false, Flag = "Waypoint", Callback = function() end
})

TabTP:CreateButton({
    Name = "Save Current Position",
    Callback = function()
        local hrp = getHRP()
        if not hrp then return end
        local name = "WP " .. (#waypointNames + 1)
        waypoints[name] = hrp.Position
        table.insert(waypointNames, name)
        pcall(function() waypointDropdown:Refresh(waypointNames) end)
        notify("Waypoint", name .. " saved.")
    end
})

TabTP:CreateButton({
    Name = "Teleport to Waypoint",
    Callback = function()
        local sel = waypointDropdown.CurrentOption
        local name = type(sel) == "table" and sel[1] or sel
        if name and waypoints[name] then
            tp(waypoints[name] + Vector3.new(0, 4, 0))
        else
            notify("Waypoint", "No waypoint selected.")
        end
    end
})

TabVisual:CreateSection("Lighting")

TabVisual:CreateToggle({
    Name = "Fullbright",
    CurrentValue = false,
    Flag = "Fullbright",
    Callback = function(v)
        if v then
            Lighting.Brightness = 3
            Lighting.ClockTime = 14
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 100000
            Lighting.Ambient = Color3.fromRGB(178, 178, 178)
        else
            Lighting.Brightness = originalLight.Brightness
            Lighting.ClockTime = originalLight.ClockTime
            Lighting.GlobalShadows = originalLight.GlobalShadows
            Lighting.FogEnd = originalLight.FogEnd
            Lighting.Ambient = originalLight.Ambient
        end
    end
})

TabVisual:CreateToggle({
    Name = "No Fog",
    CurrentValue = false,
    Flag = "NoFog",
    Callback = function(v)
        if v then
            Lighting.FogStart = 0
            Lighting.FogEnd = 1000000
        else
            Lighting.FogStart = originalLight.FogStart
            Lighting.FogEnd = originalLight.FogEnd
        end
    end
})

TabVisual:CreateToggle({
    Name = "No Shadows",
    CurrentValue = false,
    Flag = "NoShadow",
    Callback = function(v)
        Lighting.GlobalShadows = not v
    end
})

TabVisual:CreateSlider({
    Name = "Time of Day", Range = { 0, 24 }, Increment = 1, Suffix = "h",
    CurrentValue = 14, Flag = "Clock",
    Callback = function(v) Lighting.ClockTime = v end
})

TabVisual:CreateSlider({
    Name = "Brightness", Range = { 0, 5 }, Increment = 0.5, Suffix = "x",
    CurrentValue = 2, Flag = "Bright",
    Callback = function(v) Lighting.Brightness = v end
})

TabVisual:CreateSection("Camera")

TabVisual:CreateSlider({
    Name = "FOV", Range = { 40, 120 }, Increment = 5, Suffix = "fov",
    CurrentValue = 70, Flag = "FOV",
    Callback = function(v)
        local cam = Workspace.CurrentCamera
        if cam then cam.FieldOfView = v end
    end
})

TabVisual:CreateSlider({
    Name = "Max Zoom", Range = { 20, 2000 }, Increment = 20, Suffix = "studs",
    CurrentValue = 128, Flag = "Zoom",
    Callback = function(v) LP.CameraMaxZoomDistance = v end
})

TabVisual:CreateToggle({
    Name = "Shift Lock",
    CurrentValue = false,
    Flag = "ShiftLock",
    Callback = function(v)
        LP.DevCameraOcclusionMode = v and Enum.DevCameraOcclusionMode.Invisicam or Enum.DevCameraOcclusionMode.Zoom
        local h = getHum()
        if h then
            pcall(function()
                h.CameraOffset = v and Vector3.new(0, 2, -6) or Vector3.zero
            end)
        end
    end
})

TabVisual:CreateSection("Environment & FPS")

TabVisual:CreateSlider({
    Name = "Gravity", Range = { 0, 500 }, Increment = 5, Suffix = "g",
    CurrentValue = 196, Flag = "Gravity",
    Callback = function(v) Workspace.Gravity = v end
})

TabVisual:CreateToggle({
    Name = "Hide Players",
    CurrentValue = false,
    Flag = "HidePlayers",
    Callback = function(v)
        if v then
            startLoop("hide", function()
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP and p.Character then
                        for _, part in ipairs(p.Character:GetDescendants()) do
                            if part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
                        end
                    end
                end
            end)
        else
            stopLoop("hide")
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LP and p.Character then
                    for _, part in ipairs(p.Character:GetDescendants()) do
                        if part:IsA("BasePart") then part.LocalTransparencyModifier = 0 end
                    end
                end
            end
        end
    end
})

TabVisual:CreateToggle({
    Name = "Mute Sounds",
    CurrentValue = false,
    Flag = "Mute",
    Callback = function(v)
        if v then
            for _, s in ipairs(SoundService:GetDescendants()) do
                if s:IsA("Sound") and s.Volume > 0 then
                    s:SetAttribute("BrNVol", s.Volume)
                    s.Volume = 0
                end
            end
        else
            for _, s in ipairs(SoundService:GetDescendants()) do
                if s:IsA("Sound") and s:GetAttribute("BrNVol") then
                    s.Volume = s:GetAttribute("BrNVol")
                end
            end
        end
    end
})

TabVisual:CreateToggle({
    Name = "FPS Boost (Low Quality)",
    CurrentValue = false,
    Flag = "FPSBoost",
    Callback = function(v)
        pcall(function()
            if v then
                settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
                Lighting.GlobalShadows = false
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") then
                        obj.Enabled = false
                    end
                end
            else
                settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic
                Lighting.GlobalShadows = true
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") then
                        obj.Enabled = true
                    end
                end
            end
        end)
    end
})

local highlights, tags, tracers = {}, {}, {}

local function clearESP()
    for _, h in pairs(highlights) do if h and h.Parent then h:Destroy() end end
    for _, t in pairs(tags) do if t and t.Parent then t:Destroy() end end
    for _, d in pairs(tracers) do pcall(function() d:Remove() end) end
    highlights, tags, tracers = {}, {}, {}
end

TabESP:CreateToggle({
    Name = "Wall Check (ESP Visibility)",
    CurrentValue = true,
    Flag = "WallCheck",
    Callback = function(v)
        wallCheckEnabled = v
    end
})

TabESP:CreateToggle({
    Name = "Player ESP",
    CurrentValue = false,
    Flag = "PlayerESP",
    Callback = function(v)
        if v then
            startLoop("esp", function()
                local cam = Workspace.CurrentCamera
                local camPos = cam and cam.CFrame.Position
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP and p.Character and p.Character:FindFirstChild("Head") then
                        local head = p.Character.Head
                        local visible = not wallCheckEnabled or hasLineOfSight(camPos, head.Position, p.Character)
                        if visible then
                            if not highlights[p] or not highlights[p].Parent then
                                local hl = Instance.new("Highlight")
                                hl.FillColor = Color3.fromRGB(255, 70, 70)
                                hl.FillTransparency = 0.55
                                hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                                hl.Adornee = p.Character
                                hl.Parent = p.Character
                                highlights[p] = hl
                            end
                            highlights[p].Enabled = true
                        elseif highlights[p] then
                            highlights[p].Enabled = false
                        end
                    end
                end
            end)
        else
            stopLoop("esp")
            clearESP()
        end
    end
})

TabESP:CreateToggle({
    Name = "Name & Distance",
    CurrentValue = false,
    Flag = "NameTags",
    Callback = function(v)
        if v then
            startLoop("tags", function()
                local hrp = getHRP()
                local cam = Workspace.CurrentCamera
                local camPos = cam and cam.CFrame.Position
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP and p.Character then
                        local head = p.Character:FindFirstChild("Head")
                        local theirHRP = p.Character:FindFirstChild("HumanoidRootPart")
                        if head and theirHRP and hrp then
                            local visible = not wallCheckEnabled or hasLineOfSight(camPos, head.Position, p.Character)
                            if not tags[p] or not tags[p].Parent then
                                local bg = Instance.new("BillboardGui")
                                bg.Size = UDim2.new(0, 160, 0, 40)
                                bg.StudsOffset = Vector3.new(0, 2.4, 0)
                                bg.AlwaysOnTop = true
                                local lbl = Instance.new("TextLabel")
                                lbl.Size = UDim2.fromScale(1, 1)
                                lbl.BackgroundTransparency = 1
                                lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
                                lbl.TextStrokeTransparency = 0.2
                                lbl.TextScaled = true
                                lbl.Font = Enum.Font.GothamBold
                                lbl.Parent = bg
                                bg.Parent = head
                                tags[p] = bg
                            end
                            tags[p].Enabled = visible
                            local lbl = tags[p]:FindFirstChildOfClass("TextLabel")
                            if lbl then
                                lbl.Text = string.format("%s [%dm]", p.Name, math.floor((theirHRP.Position - hrp.Position).Magnitude))
                            end
                        end
                    end
                end
            end)
        else
            stopLoop("tags")
            for _, t in pairs(tags) do if t and t.Parent then t:Destroy() end end
            tags = {}
        end
    end
})

TabESP:CreateToggle({
    Name = "Tracers",
    CurrentValue = false,
    Flag = "Tracers",
    Callback = function(v)
        if v then
            if not Drawing then notify("Tracers", "Executor does not support Drawing.") return end
            startLoop("tracers", function()
                local cam = Workspace.CurrentCamera
                local hrp = getHRP()
                if not cam or not hrp then return end
                local camPos = cam.CFrame.Position
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP and p.Character then
                        local theirHRP = p.Character:FindFirstChild("HumanoidRootPart")
                        if theirHRP then
                            if not tracers[p] then
                                local line = Drawing.new("Line")
                                line.Thickness = 1.5
                                line.Color = Color3.fromRGB(255, 70, 70)
                                line.Transparency = 1
                                tracers[p] = line
                            end
                            local visible = not wallCheckEnabled or hasLineOfSight(camPos, theirHRP.Position, p.Character)
                            local sp, onScreen = cam:WorldToViewportPoint(theirHRP.Position)
                            local line = tracers[p]
                            if onScreen and visible then
                                line.From = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y)
                                line.To = Vector2.new(sp.X, sp.Y)
                                line.Visible = true
                            else
                                line.Visible = false
                            end
                        end
                    end
                end
            end)
        else
            stopLoop("tracers")
            for _, d in pairs(tracers) do pcall(function() d:Remove() end) end
            tracers = {}
        end
    end
})

TabESP:CreateToggle({
    Name = "Item ESP (Balloon)",
    CurrentValue = false,
    Flag = "ItemESP",
    Callback = function(v)
        if v then
            startLoop("itemesp", function()
                local cam = Workspace.CurrentCamera
                local camPos = cam and cam.CFrame.Position
                local b = Workspace:FindFirstChild("Balloon", true)
                if b and b:IsA("BasePart") then
                    local visible = not wallCheckEnabled or hasLineOfSight(camPos, b.Position, b)
                    if visible then
                        if not highlights[b] or not highlights[b].Parent then
                            local hl = Instance.new("Highlight")
                            hl.FillColor = Color3.fromRGB(70, 255, 130)
                            hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                            hl.Adornee = b
                            hl.Parent = b
                            highlights[b] = hl
                        end
                        highlights[b].Enabled = true
                    elseif highlights[b] then
                        highlights[b].Enabled = false
                    end
                end
            end)
        else
            stopLoop("itemesp")
            clearESP()
        end
    end
})

TabESP:CreateToggle({
    Name = "Safe Platform ESP",
    CurrentValue = false,
    Flag = "PadESP",
    Callback = function(v)
        if v then
            buildPad()
            startLoop("padesp", function()
                if safePad and not highlights[safePad] then
                    local hl = Instance.new("Highlight")
                    hl.FillColor = Color3.fromRGB(0, 200, 255)
                    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.Adornee = safePad
                    hl.Parent = safePad
                    highlights[safePad] = hl
                end
            end)
        else
            stopLoop("padesp")
            if highlights[safePad] then highlights[safePad]:Destroy() highlights[safePad] = nil end
        end
    end
})

TabESP:CreateSlider({
    Name = "ESP Transparency", Range = { 0, 0.9 }, Increment = 0.1,
    CurrentValue = 0.55, Flag = "ESPTransp",
    Callback = function(v)
        for _, h in pairs(highlights) do
            if h and h.Parent then h.FillTransparency = v end
        end
    end
})

TabFun:CreateSection("Players")

TabFun:CreateButton({
    Name = "Fling All",
    Callback = function()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                if hrp then
                    pcall(function()
                        hrp.AssemblyLinearVelocity = Vector3.new(
                            math.random(-900, 900), math.random(400, 900), math.random(-900, 900))
                    end)
                end
            end
        end
        notify("Fling", "Applied.")
    end
})

TabFun:CreateToggle({
    Name = "Freeze Other Players",
    CurrentValue = false,
    Flag = "Freeze",
    Callback = function(v)
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                if hrp then hrp.Anchored = v end
            end
        end
        if v then notify("Freeze", "Players frozen.") end
    end
})

TabFun:CreateSection("Camera & Character")

TabFun:CreateToggle({
    Name = "Orbit Camera",
    CurrentValue = false,
    Flag = "Orbit",
    Callback = function(v)
        if v then
            local t = 0
            startLoop("orbit", function(dt)
                t += dt
                local cam = Workspace.CurrentCamera
                local hrp = getHRP()
                if not hrp or not cam then return end
                cam.CameraType = Enum.CameraType.Scriptable
                cam.CFrame = CFrame.lookAt(hrp.Position + Vector3.new(math.cos(t) * 18, 8, math.sin(t) * 18), hrp.Position)
            end)
        else
            stopLoop("orbit")
            local cam = Workspace.CurrentCamera
            if cam then cam.CameraType = Enum.CameraType.Custom end
        end
    end
})

TabFun:CreateToggle({
    Name = "Spin Character",
    CurrentValue = false,
    Flag = "Spin",
    Callback = function(v)
        if v then
            startLoop("spin", function(dt)
                local hrp = getHRP()
                if hrp then hrp.CFrame = hrp.CFrame * CFrame.Angles(0, dt * 12, 0) end
            end)
        else
            stopLoop("spin")
        end
    end
})

TabFun:CreateButton({
    Name = "Ragdoll",
    Callback = function()
        local h = getHum()
        if h then
            h.PlatformStand = true
            task.delay(2.5, function()
                local hh = getHum()
                if hh then hh.PlatformStand = false end
            end)
        end
    end
})

TabFun:CreateSection("World")

TabFun:CreateButton({
    Name = "Client Lag (300 Parts)",
    Callback = function()
        for _ = 1, 300 do
            local p = Instance.new("Part")
            p.Name = "BrNLag"
            p.Size = Vector3.new(3, 3, 3)
            p.Anchored = false
            p.CanCollide = false
            p.Transparency = 0.6
            p.Position = Vector3.new(math.random(-60, 60), 400, math.random(-60, 60))
            p.Parent = Workspace
        end
        notify("Lag", "300 parts created.")
    end
})

TabFun:CreateButton({
    Name = "Clear Lag Parts",
    Callback = function()
        for _, obj in ipairs(Workspace:GetChildren()) do
            if obj.Name == "BrNLag" then obj:Destroy() end
        end
    end
})

TabFun:CreateButton({
    Name = "Remove Disaster (Client)",
    Callback = function()
        local removed = 0
        for _, kw in ipairs({ "Tornado", "Meteor", "Fire", "Volcan" }) do
            for _, obj in ipairs(Workspace:GetChildren()) do
                if string.find(string.lower(obj.Name), string.lower(kw), 1, true) then
                    obj:Destroy()
                    removed += 1
                end
            end
        end
        notify("Disaster", removed .. " object(s) removed.")
    end
})

TabSrv:CreateSection("Session")

TabSrv:CreateButton({
    Name = "Rejoin",
    Callback = function()
        pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
    end
})

TabSrv:CreateButton({
    Name = "Copy Job ID",
    Callback = function()
        pcall(function() setclipboard(game.JobId) end)
        notify("Server", "Job ID copied.")
    end
})

TabSrv:CreateButton({
    Name = "Copy Server Link",
    Callback = function()
        pcall(function()
            setclipboard("roblox://placeId=" .. game.PlaceId .. "&gameInstanceId=" .. game.JobId)
        end)
        notify("Server", "Server link copied.")
    end
})

local function fetchServers()
    local ok, res = pcall(function()
        return game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100")
    end)
    if not ok or not res then return {} end
    local ok2, data = pcall(function() return HttpService:JSONDecode(res) end)
    if not ok2 or type(data) ~= "table" or not data.data then return {} end
    return data.data
end

TabSrv:CreateSection("Server Hop")

TabSrv:CreateButton({
    Name = "Server Hop (Random)",
    Callback = function()
        local servers = fetchServers()
        local valid = {}
        for _, s in ipairs(servers) do
            if s.id and s.playing < s.maxPlayers then table.insert(valid, s) end
        end
        if #valid == 0 then notify("Hop", "No open servers found.") return end
        local pick = valid[math.random(1, #valid)]
        notify("Hop", "Joining server with " .. pick.playing .. " players.")
        pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pick.id, LP) end)
    end
})

TabSrv:CreateButton({
    Name = "Server Hop (Lowest Players)",
    Callback = function()
        local servers = fetchServers()
        local best, bestCount = nil, 999
        for _, s in ipairs(servers) do
            if s.playing and s.playing < bestCount then best, bestCount = s, s.playing end
        end
        if not best then notify("Hop", "No server found.") return end
        notify("Hop", "Joining server with " .. best.playing .. " players.")
        pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, best.id, LP) end)
    end
})

TabSrv:CreateButton({
    Name = "Count Servers",
    Callback = function()
        local servers = fetchServers()
        notify("Servers", #servers .. " server(s) found.")
    end
})

local statusPara = TabInfo:CreateParagraph({ Title = "Server Status", Content = "Reading..." })

local MAPS = { "Happy Home", "Fort Indestructible", "Trailer Park", "Raving Raceway", "Glass Office",
    "Lucky Mart", "Manor", "Arch Park", "Sky Tower", "Brick Battlefield", "Coastal Quickstop",
    "Furious Fortress", "Grassy Heights", "Launch Land", "Meteor Crater", "Modest Headquarters",
    "Party Palace", "Bungalow", "Deserted Island", "Elevator", "Island", "Fort" }

local DISASTERS = { "Tornado", "Meteor", "Flood", "Earthquake", "Tsunami", "Blizzard",
    "Sandstorm", "Thunder", "Lightning", "Fire", "Volcan", "Acid", "Hurricane", "Wind" }

local function detectMap()
    for _, obj in ipairs(Workspace:GetChildren()) do
        if obj:IsA("Model") and not Players:GetPlayerFromCharacter(obj) then
            for _, name in ipairs(MAPS) do
                if string.find(string.lower(obj.Name), string.lower(name), 1, true) then return obj.Name end
            end
        end
    end
    return "unknown"
end

local function detectDisaster()
    for _, obj in ipairs(Workspace:GetChildren()) do
        for _, kw in ipairs(DISASTERS) do
            if string.find(string.lower(obj.Name), string.lower(kw), 1, true) then return obj.Name end
        end
    end
    return "none"
end

task.spawn(function()
    while Window do
        local alive, wins = 0, "?"
        for _, p in ipairs(Players:GetPlayers()) do
            local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 then alive += 1 end
        end
        local ls = LP:FindFirstChild("leaderstats")
        if ls and ls:FindFirstChild("Wins") then wins = tostring(ls.Wins.Value) end
        local ping = "?"
        pcall(function() ping = tostring(math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())) end)
        pcall(function()
            statusPara:Set({
                Title = "Server Status",
                Content = string.format("Map: %s\nDisaster: %s\nAlive: %d\nWins: %s\nFPS: %d · Ping: %s ms",
                    detectMap(), detectDisaster(), alive, wins, math.floor(Workspace:GetRealPhysicsFPS()), ping)
            })
        end)
        task.wait(1.5)
    end
end)

TabInfo:CreateParagraph({
    Title = "Recommended Order",
    Content = "1. God Mode + Auto Survive + Anti Void.\n2. Anti Fall Damage & Anti Ragdoll.\n3. Round runs automatically.\n4. Use Auto Collect Balloon and ESP."
})

TabInfo:CreateParagraph({
    Title = "Notes",
    Content = "• Everything here is client-side.\n• Fly uses W/A/S/D + Space/Shift.\n• Server Hop requires HttpGet enabled."
})

TabCfg:CreateButton({
    Name = "Save Configuration",
    Callback = function()
        pcall(function() Rayfield:SaveConfiguration() end)
        notify("Config", "Saved.")
    end
})

TabCfg:CreateButton({
    Name = "Load Configuration",
    Callback = function()
        pcall(function() Rayfield:LoadConfiguration() end)
    end
})

local function unloadAll()
    for name in pairs(loops) do stopLoop(name) end
    for name in pairs(conns) do killConn(name) end
    clearESP()
    for _, p in ipairs(waterParts) do if p and p.Parent then p:Destroy() end end
    for _, obj in ipairs(Workspace:GetChildren()) do
        if obj.Name == "BrNLag" then obj:Destroy() end
    end
    if safePad and safePad.Parent then safePad:Destroy() end
    local h = getHum()
    if h then
        h.MaxHealth = 100
        h.WalkSpeed = 16
        h.UseJumpPower = true
        h.JumpPower = 50
        h.HipHeight = 2
        h.PlatformStand = false
    end
    local cam = Workspace.CurrentCamera
    if cam then cam.CameraType = Enum.CameraType.Custom cam.FieldOfView = 70 end
    Lighting.Brightness = originalLight.Brightness
    Lighting.ClockTime = originalLight.ClockTime
    Lighting.FogStart = originalLight.FogStart
    Lighting.FogEnd = originalLight.FogEnd
    Lighting.GlobalShadows = originalLight.GlobalShadows
    Lighting.Ambient = originalLight.Ambient
    Workspace.Gravity = originalGravity
    pcall(function() Window:Destroy() end)
end

TabCfg:CreateButton({
    Name = "Unload (Close All)",
    Callback = function() unloadAll() end
})

_G.BrNHub_Unload = unloadAll

pcall(function() Rayfield:LoadConfiguration() end)
notify("BrN Hub, By BreNo", "Loaded successfully.")
