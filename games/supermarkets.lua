-- BrN Hub — Survive a Week in a Supermarket
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Survive a Week in a Supermarket",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_SupermarketSurvival",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local RunService = get(game:GetService("RunService"))
local ReplicatedStorage = get(game:GetService("ReplicatedStorage"))
local Players = get(game:GetService("Players"))
local LocalPlayer = Players.LocalPlayer
local Workspace = get(game:GetService("Workspace"))
local UserInputService = get(game:GetService("UserInputService"))
local Lighting = get(game:GetService("Lighting"))

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3,
        Image = 0
    })
end

local State = {
    food = false,
    flashlight = false,
    melee = false,
    gun = false,
    health = false,
    reload = false,
    shoot = false,
    superGun = false,
    infiniteStats = false,
    nightHide = false,
    nightVision = false,
    infiniteJump = false,
    walkSpeedEnabled = false,
    walkSpeedValue = 16
}

local HubUnloaded = false
local originalBrightness = Lighting.Brightness

-- =====================================================================
-- 1. FLY GUI TOOL
-- =====================================================================
local function loadFlightScript()
    local ok, err = pcall(function()
        local pGui = LocalPlayer:WaitForChild("PlayerGui")
        local existing = pGui:FindFirstChild("BrN_FlyGui")
        if existing then existing:Destroy() end

        local main = Instance.new("ScreenGui")
        main.Name = "BrN_FlyGui"
        main.Parent = pGui
        main.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        main.ResetOnSpawn = false

        local Frame = Instance.new("Frame")
        Frame.Parent = main
        Frame.BackgroundColor3 = Color3.fromRGB(163, 255, 137)
        Frame.BorderColor3 = Color3.fromRGB(103, 221, 213)
        Frame.Position = UDim2.new(0.100320168, 0, 0.379746825, 0)
        Frame.Size = UDim2.new(0, 190, 0, 57)
        Frame.Active = true
        Frame.Draggable = true

        local up = Instance.new("TextButton")
        up.Name = "up"
        up.Parent = Frame
        up.BackgroundColor3 = Color3.fromRGB(79, 255, 152)
        up.Size = UDim2.new(0, 44, 0, 28)
        up.Font = Enum.Font.SourceSans
        up.Text = "Up"
        up.TextColor3 = Color3.fromRGB(0, 0, 0)
        up.TextSize = 14

        local down = Instance.new("TextButton")
        down.Name = "down"
        down.Parent = Frame
        down.BackgroundColor3 = Color3.fromRGB(215, 255, 121)
        down.Position = UDim2.new(0, 0, 0.491228074, 0)
        down.Size = UDim2.new(0, 44, 0, 28)
        down.Font = Enum.Font.SourceSans
        down.Text = "Down"
        down.TextColor3 = Color3.fromRGB(0, 0, 0)
        down.TextSize = 14

        local onof = Instance.new("TextButton")
        onof.Name = "onof"
        onof.Parent = Frame
        onof.BackgroundColor3 = Color3.fromRGB(255, 249, 74)
        onof.Position = UDim2.new(0.702823281, 0, 0.491228074, 0)
        onof.Size = UDim2.new(0, 56, 0, 28)
        onof.Font = Enum.Font.SourceSans
        onof.Text = "Fly"
        onof.TextColor3 = Color3.fromRGB(0, 0, 0)
        onof.TextSize = 14

        local TextLabel = Instance.new("TextLabel")
        TextLabel.Parent = Frame
        TextLabel.BackgroundColor3 = Color3.fromRGB(242, 60, 255)
        TextLabel.Position = UDim2.new(0.469327301, 0, 0, 0)
        TextLabel.Size = UDim2.new(0, 100, 0, 28)
        TextLabel.Font = Enum.Font.SourceSans
        TextLabel.Text = "BrN Hub"
        TextLabel.TextColor3 = Color3.fromRGB(0, 0, 0)
        TextLabel.TextScaled = true
        TextLabel.TextSize = 14
        TextLabel.TextWrapped = true

        local plus = Instance.new("TextButton")
        plus.Name = "plus"
        plus.Parent = Frame
        plus.BackgroundColor3 = Color3.fromRGB(133, 145, 255)
        plus.Position = UDim2.new(0.231578946, 0, 0, 0)
        plus.Size = UDim2.new(0, 45, 0, 28)
        plus.Font = Enum.Font.SourceSans
        plus.Text = "+"
        plus.TextColor3 = Color3.fromRGB(0, 0, 0)
        plus.TextScaled = true
        plus.TextSize = 14
        plus.TextWrapped = true

        local speed = Instance.new("TextLabel")
        speed.Name = "speed"
        speed.Parent = Frame
        speed.BackgroundColor3 = Color3.fromRGB(255, 85, 0)
        speed.Position = UDim2.new(0.468421042, 0, 0.491228074, 0)
        speed.Size = UDim2.new(0, 44, 0, 28)
        speed.Font = Enum.Font.SourceSans
        speed.Text = "1"
        speed.TextColor3 = Color3.fromRGB(0, 0, 0)
        speed.TextScaled = true
        speed.TextSize = 14
        speed.TextWrapped = true

        local mine = Instance.new("TextButton")
        mine.Name = "mine"
        mine.Parent = Frame
        mine.BackgroundColor3 = Color3.fromRGB(123, 255, 247)
        mine.Position = UDim2.new(0.231578946, 0, 0.491228074, 0)
        mine.Size = UDim2.new(0, 45, 0, 29)
        mine.Font = Enum.Font.SourceSans
        mine.Text = "-"
        mine.TextColor3 = Color3.fromRGB(0, 0, 0)
        mine.TextScaled = true
        mine.TextSize = 14
        mine.TextWrapped = true

        local closebutton = Instance.new("TextButton")
        closebutton.Name = "Close"
        closebutton.Parent = Frame
        closebutton.BackgroundColor3 = Color3.fromRGB(225, 25, 0)
        closebutton.Font = Enum.Font.SourceSans
        closebutton.Size = UDim2.new(0, 45, 0, 28)
        closebutton.Text = "X"
        closebutton.TextSize = 30
        closebutton.Position = UDim2.new(0, 0, -1, 27)

        local mini = Instance.new("TextButton")
        mini.Name = "minimize"
        mini.Parent = Frame
        mini.BackgroundColor3 = Color3.fromRGB(192, 150, 230)
        mini.Font = Enum.Font.SourceSans
        mini.Size = UDim2.new(0, 45, 0, 28)
        mini.Text = "-"
        mini.TextSize = 40
        mini.Position = UDim2.new(0, 44, -1, 27)

        local mini2 = Instance.new("TextButton")
        mini2.Name = "minimize2"
        mini2.Parent = Frame
        mini2.BackgroundColor3 = Color3.fromRGB(192, 150, 230)
        mini2.Font = Enum.Font.SourceSans
        mini2.Size = UDim2.new(0, 45, 0, 28)
        mini2.Text = "+"
        mini2.TextSize = 40
        mini2.Position = UDim2.new(0, 44, 0, 30)
        mini2.Visible = false

        local speeds = 1
        local chr = LocalPlayer.Character
        local hum = chr and chr:FindFirstChildWhichIsA("Humanoid")
        local nowe = false

        closebutton.MouseButton1Click:Connect(function()
            nowe = false
            main:Destroy()
        end)

        up.MouseButton1Click:Connect(function()
            local root = chr and chr:FindFirstChild("HumanoidRootPart")
            if root then root.CFrame += Vector3.new(0, 3, 0) end
        end)

        down.MouseButton1Click:Connect(function()
            local root = chr and chr:FindFirstChild("HumanoidRootPart")
            if root then root.CFrame += Vector3.new(0, -3, 0) end
        end)

        mini.MouseButton1Click:Connect(function()
            up.Visible = false
            down.Visible = false
            onof.Visible = false
            plus.Visible = false
            speed.Visible = false
            mine.Visible = false
            closebutton.Visible = false
            mini.Visible = false
            mini2.Visible = true
            Frame.Size = UDim2.new(0, 100, 0, 28)
            TextLabel.Position = UDim2.new(0, 0, 0, 0)
        end)

        mini2.MouseButton1Click:Connect(function()
            up.Visible = true
            down.Visible = true
            onof.Visible = true
            plus.Visible = true
            speed.Visible = true
            mine.Visible = true
            closebutton.Visible = true
            mini.Visible = true
            mini2.Visible = false
            Frame.Size = UDim2.new(0, 190, 0, 57)
            TextLabel.Position = UDim2.new(0.469327301, 0, 0, 0)
        end)

        plus.MouseButton1Click:Connect(function()
            speeds += 1
            speed.Text = tostring(speeds)
        end)

        mine.MouseButton1Click:Connect(function()
            if speeds > 1 then
                speeds -= 1
                speed.Text = tostring(speeds)
            else
                speed.Text = "Err"
                task.wait(0.2)
                speed.Text = "1"
            end
        end)

        LocalPlayer.CharacterAdded:Connect(function(newChar)
            chr = newChar
            hum = chr:FindFirstChildWhichIsA("Humanoid")
        end)

        onof.MouseButton1Click:Connect(function()
            nowe = not nowe
            onof.Text = nowe and "On" or "Fly"
            if nowe then
                if hum then
                    for _, state in ipairs(Enum.HumanoidStateType:GetEnumItems()) do
                        hum:SetStateEnabled(state, false)
                    end
                    hum:ChangeState(Enum.HumanoidStateType.Swimming)
                end
                if chr and chr:FindFirstChild("Animate") then
                    chr.Animate.Disabled = true
                end
                if hum then
                    for _, track in ipairs(hum:GetPlayingAnimationTracks()) do
                        track:AdjustSpeed(0)
                    end
                end
                task.spawn(function()
                    while nowe and chr and hum do
                        RunService.Heartbeat:Wait()
                        if hum.MoveDirection.Magnitude > 0 then
                            chr:TranslateBy(hum.MoveDirection * speeds)
                        end
                    end
                end)

                local bodyPart = chr and (chr:FindFirstChild("Torso") or chr:FindFirstChild("UpperTorso"))
                if bodyPart and hum then
                    local bg = Instance.new("BodyGyro")
                    bg.P = 9e4
                    bg.maxTorque = Vector3.new(9e9, 9e9, 9e9)
                    bg.CFrame = bodyPart.CFrame
                    bg.Parent = bodyPart

                    local bv = Instance.new("BodyVelocity")
                    bv.Velocity = Vector3.zero
                    bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
                    bv.Parent = bodyPart

                    hum.PlatformStand = true
                    while nowe and hum.Health > 0 do
                        RunService.RenderStepped:Wait()
                        bg.CFrame = Workspace.CurrentCamera.CoordinateFrame
                    end
                    bg:Destroy()
                    bv:Destroy()
                    hum.PlatformStand = false
                    if chr:FindFirstChild("Animate") then
                        chr.Animate.Disabled = false
                    end
                end
            else
                if hum then
                    for _, state in ipairs(Enum.HumanoidStateType:GetEnumItems()) do
                        hum:SetStateEnabled(state, true)
                    end
                    hum:ChangeState(Enum.HumanoidStateType.Running)
                end
                if chr and chr:FindFirstChild("Animate") then
                    chr.Animate.Disabled = false
                end
            end
        end)
    end)

    if ok then
        notify("Fly GUI", "Loaded Fly GUI!", 3)
    else
        notify("Fly GUI", "Failed to load Fly GUI: " .. tostring(err), 3.5)
    end
end

-- =====================================================================
-- 2. ITEM PICKUP, WEAPONS, STATS & NIGHT HIDE
-- =====================================================================
local function autoPickup(itemType)
    local itemsFolder = Workspace:FindFirstChild("Map")
        and Workspace.Map:FindFirstChild("Util")
        and Workspace.Map.Util:FindFirstChild("Items")
    if not itemsFolder then return end

    for _, v in ipairs(itemsFolder:GetChildren()) do
        pcall(function()
            local stats = v:FindFirstChild("ToolStats")
            local iType = stats and stats:FindFirstChild("ItemType")
            if iType and iType.Value == itemType then
                local remote = ReplicatedStorage:FindFirstChild("Remotes")
                    and ReplicatedStorage.Remotes:FindFirstChild("RequestPickupItem")
                if remote then
                    remote:FireServer(v)
                end
                task.wait(0.1)
            end
        end)
    end
end

task.spawn(function()
    while true do
        if not HubUnloaded and (State.food or State.flashlight or State.melee or State.gun or State.health) then
            if State.food then autoPickup("Food") end
            if State.flashlight then autoPickup("Flashlight") end
            if State.melee then autoPickup("Melee") end
            if State.gun then autoPickup("Gun") end
            if State.health then autoPickup("Health") end
            task.wait(0.3)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if not HubUnloaded and State.reload then
            local weapon = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildWhichIsA("Tool")
            local stats = weapon and weapon:FindFirstChild("ToolStats")
            if stats and stats:FindFirstChild("Ammo") then
                local reloadRemote = ReplicatedStorage:FindFirstChild("Remotes")
                    and ReplicatedStorage.Remotes:FindFirstChild("Weapon")
                    and ReplicatedStorage.Remotes.Weapon:FindFirstChild("GunReloaded")
                if reloadRemote then
                    pcall(function() reloadRemote:FireServer(weapon, 1) end)
                end
            end
            task.wait(0.5)
        else
            task.wait(0.3)
        end
    end
end)

local lastShoot = 0
task.spawn(function()
    while true do
        if not HubUnloaded and State.shoot and (tick() - lastShoot > 0.1) then
            local char = LocalPlayer.Character
            if char then
                local weapon = char:FindFirstChildWhichIsA("Tool") or LocalPlayer.Backpack:FindFirstChildWhichIsA("Tool")
                local stats = weapon and weapon:FindFirstChild("ToolStats")
                local enemies = Workspace:FindFirstChild("Enemies")
                if stats and stats:FindFirstChild("Ammo") and enemies then
                    local origin = char:GetPivot().Position
                    local closest, minDist = nil, 100
                    for _, e in ipairs(enemies:GetChildren()) do
                        pcall(function()
                            local hum = e:FindFirstChild("Humanoid")
                            local head = e:FindFirstChild("Head")
                            if hum and hum.Health > 0 and head then
                                local dist = (head.Position - origin).Magnitude
                                if dist < minDist then
                                    minDist = dist
                                    closest = e
                                end
                            end
                        end)
                    end
                    if closest then
                        pcall(function()
                            local bulletsPerShot = stats:FindFirstChild("BulletsPerShot") and stats.BulletsPerShot.Value or 1
                            local direction = (closest.Head.Position - origin).Unit
                            local dirTbl = {}
                            for _ = 1, bulletsPerShot do
                                table.insert(dirTbl, direction)
                            end
                            local args = {
                                [1] = {
                                    FiringPlayer = LocalPlayer,
                                    FiredTime = os.time(),
                                    FiringPlayerUserId = LocalPlayer.UserId,
                                    Origin = origin,
                                    UID = LocalPlayer.UserId .. "_" .. tostring(tick()),
                                    WeaponInstance = weapon,
                                    ThisBulletProperties = {
                                        BulletSpread = stats:FindFirstChild("BulletSpread") and stats.BulletSpread.Value or 0,
                                        BulletsPerShot = bulletsPerShot,
                                        BulletPenetration = stats:FindFirstChild("BulletPenetration") and stats.BulletPenetration.Value or 1,
                                        BulletSpeed = stats:FindFirstChild("BulletSpeed") and stats.BulletSpeed.Value or 1000,
                                        FireSound = stats:FindFirstChild("FireSound") and stats.FireSound.Value or "",
                                        BulletSize = stats:FindFirstChild("BulletSize") and stats.BulletSize.Value or 1
                                    },
                                    DirectionTbl = dirTbl
                                }
                            }
                            local gunFiredRemote = ReplicatedStorage:FindFirstChild("Remotes")
                                and ReplicatedStorage.Remotes:FindFirstChild("Weapon")
                                and ReplicatedStorage.Remotes.Weapon:FindFirstChild("GunFired")
                            if gunFiredRemote then
                                gunFiredRemote:FireServer(unpack(args))
                                lastShoot = tick()
                            end
                        end)
                    end
                end
            end
            task.wait(0.05)
        else
            task.wait(0.1)
        end
    end
end)

local function boostWeaponStats(tool)
    pcall(function()
        local stats = tool and tool:FindFirstChild("ToolStats")
        if stats and stats:FindFirstChild("Ammo") then
            if stats:FindFirstChild("ReloadTime") then stats.ReloadTime.Value = 0 end
            if stats:FindFirstChild("FireDelay") then stats.FireDelay.Value = 0 end
            stats.Ammo.Value = 999999
            if stats:FindFirstChild("Damage") then stats.Damage.Value = 999999 end
        end
    end)
end

task.spawn(function()
    while true do
        if not HubUnloaded and State.superGun then
            for _, v in ipairs(LocalPlayer.Backpack:GetChildren()) do
                boostWeaponStats(v)
            end
            local equipped = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildWhichIsA("Tool")
            if equipped then boostWeaponStats(equipped) end
            task.wait(0.5)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if not HubUnloaded and State.infiniteStats then
            local data = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("CharacterData")
            if data then
                pcall(function()
                    if data:FindFirstChild("MaxStamina") then data.MaxStamina.Value = math.huge end
                    if data:FindFirstChild("MaxEnergy") then data.MaxEnergy.Value = math.huge end
                    if data:FindFirstChild("Energy") and data:FindFirstChild("MaxEnergy") then
                        data.Energy.Value = data.MaxEnergy.Value
                    end
                    if data:FindFirstChild("Stamina") and data:FindFirstChild("MaxStamina") then
                        data.Stamina.Value = data.MaxStamina.Value
                    end
                end)
            end
            task.wait(0.5)
        else
            task.wait(0.3)
        end
    end
end)

local safePos = CFrame.new(306.18927001953125, 36.67450714111328, -519.2435913085938)
local isHiding = false

task.spawn(function()
    while true do
        if not HubUnloaded and State.nightHide and not isHiding then
            local timeRemote = ReplicatedStorage:FindFirstChild("GameInfo")
                and ReplicatedStorage.GameInfo:FindFirstChild("TimeOfDay")
            if timeRemote and timeRemote.Value == "Night" then
                isHiding = true
                local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local originalPos = hrp.CFrame
                    pcall(function()
                        hrp.CFrame = safePos
                        hrp.Anchored = true
                    end)
                    repeat
                        task.wait(0.5)
                    until HubUnloaded or not State.nightHide or not timeRemote or timeRemote.Value ~= "Night"
                    pcall(function()
                        hrp.Anchored = false
                        hrp.CFrame = originalPos
                    end)
                end
                isHiding = false
            end
            task.wait(1)
        else
            task.wait(0.5)
        end
    end
end)

task.spawn(function()
    while true do
        if not HubUnloaded and State.nightVision then
            pcall(function() Lighting.Brightness = 2 end)
            task.wait(0.1)
        else
            task.wait(0.3)
        end
    end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if HubUnloaded or gameProcessed or not State.infiniteJump then return end
    if input.KeyCode ~= Enum.KeyCode.Space then return end
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum and hum:GetState() ~= Enum.HumanoidStateType.Dead then
        pcall(function()
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
            hum.Jump = true
        end)
    end
end)

RunService.Heartbeat:Connect(function()
    if HubUnloaded then return end
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum and State.walkSpeedEnabled and hum.WalkSpeed ~= State.walkSpeedValue then
        pcall(function() hum.WalkSpeed = State.walkSpeedValue end)
    end
end)

-- =====================================================================
-- RAYFIELD TABS & UI ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local MainTab = Window:CreateTab("Main", "swords")
local PlayerTab = Window:CreateTab("Player", "user")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Survive a Week in a Supermarket")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        HubUnloaded = true
        for k in pairs(State) do
            if type(State[k]) == "boolean" then State[k] = false end
        end
        pcall(function() Lighting.Brightness = originalBrightness end)
        local flyGui = LocalPlayer:FindFirstChild("PlayerGui") and LocalPlayer.PlayerGui:FindFirstChild("BrN_FlyGui")
        if flyGui then flyGui:Destroy() end
        Rayfield:Destroy()
    end
})

-- MAIN TAB: LOOT, COMBAT & SURVIVAL
MainTab:CreateSection("Auto Pickup")
MainTab:CreateToggle({ Name = "Auto Collect Food", CurrentValue = false, Flag = "AutoFood", Callback = function(v) State.food = v end })
MainTab:CreateToggle({ Name = "Auto Collect Flashlight", CurrentValue = false, Flag = "AutoFlashlight", Callback = function(v) State.flashlight = v end })
MainTab:CreateToggle({ Name = "Auto Collect Melee", CurrentValue = false, Flag = "AutoMelee", Callback = function(v) State.melee = v end })
MainTab:CreateToggle({ Name = "Auto Collect Gun", CurrentValue = false, Flag = "AutoGun", Callback = function(v) State.gun = v end })
MainTab:CreateToggle({ Name = "Auto Collect Health", CurrentValue = false, Flag = "AutoHealth", Callback = function(v) State.health = v end })

MainTab:CreateSection("Combat & Survival")
MainTab:CreateToggle({ Name = "Auto Reload", CurrentValue = false, Flag = "AutoReload", Callback = function(v) State.reload = v end })
MainTab:CreateToggle({ Name = "Auto Shoot Nearest Enemy", CurrentValue = false, Flag = "AutoShoot", Callback = function(v) State.shoot = v end })
MainTab:CreateToggle({ Name = "Super Gun (Ammo / Damage / Delay)", CurrentValue = false, Flag = "SuperGun", Callback = function(v) State.superGun = v end })
MainTab:CreateToggle({ Name = "Infinite Stamina & Energy", CurrentValue = false, Flag = "InfiniteStats", Callback = function(v) State.infiniteStats = v end })
MainTab:CreateToggle({ Name = "Auto Hide At Night", CurrentValue = false, Flag = "NightHide", Callback = function(v) State.nightHide = v end })

-- PLAYER TAB
PlayerTab:CreateSection("Character & Visuals")
PlayerTab:CreateToggle({
    Name = "Night Vision",
    CurrentValue = false,
    Flag = "NightVision",
    Callback = function(v)
        State.nightVision = v
        if not v then
            pcall(function() Lighting.Brightness = originalBrightness end)
        end
    end
})

PlayerTab:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfiniteJump",
    Callback = function(v) State.infiniteJump = v end
})

PlayerTab:CreateToggle({
    Name = "Custom WalkSpeed",
    CurrentValue = false,
    Flag = "WalkSpeedEnabled",
    Callback = function(v)
        State.walkSpeedEnabled = v
        if not v then
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then pcall(function() hum.WalkSpeed = 16 end) end
        end
    end
})

PlayerTab:CreateSlider({
    Name = "WalkSpeed Value",
    Range = {16, 200},
    Increment = 1,
    CurrentValue = 16,
    Flag = "WalkSpeedValue",
    Callback = function(v)
        State.walkSpeedValue = v
        if State.walkSpeedEnabled then
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then pcall(function() hum.WalkSpeed = v end) end
        end
    end
})

PlayerTab:CreateButton({
    Name = "Load Fly GUI",
    Callback = function() loadFlightScript() end
})

notify("BrN Hub", "Loaded successfully!", 4)
