-- BrN Hub — Murder Mystery 2
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Murder Mystery 2",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_MM2",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local Players = get(game:GetService("Players"))
local RunService = get(game:GetService("RunService"))
local TextChatService = get(game:GetService("TextChatService"))
local TweenService = get(game:GetService("TweenService"))
local Workspace = get(game:GetService("Workspace"))
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Camera = Workspace.CurrentCamera

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3,
        Image = 0
    })
end

-- =====================================================================
-- STATE & CONNECTIONS
-- =====================================================================
local jobEspEnabled = false
local jobEspLoop = nil
local autoKillLoop = nil
local autoPickGunEnabled = false
local autoPickGunLoop = nil
local autoCollectGoldEnabled = false
local autoCollectGoldLoop = nil
local coinV2Enabled = false
local coinV2Loop = nil
local killAuraEnabled = false
local killAuraConn = nil
local rangeEnabled = false
local rangeBox = false
local rangeSize = 1
local gunESP = false
local trapESP = false
local ignoreKnife = false
local antifail = false
local trackLoop = nil
local currentFollowLoop = nil
local crosshairUI = nil

local trapHighlight = Instance.new("Highlight")
trapHighlight.Name = "BrN_TrapESP"
trapHighlight.FillColor = Color3.fromRGB(255, 112, 10)
trapHighlight.OutlineColor = Color3.fromRGB(255, 112, 10)
trapHighlight.FillTransparency = 0.5

local gunHighlight = Instance.new("Highlight")
gunHighlight.Name = "BrN_GunESP"
gunHighlight.FillColor = Color3.fromRGB(255, 255, 0)
gunHighlight.OutlineTransparency = 1
gunHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop

-- =====================================================================
-- ROLE & MAP HELPERS
-- =====================================================================
local function getJob(p)
    local hasKnife, hasGun = false, false
    local function scan(container)
        if not container then return end
        for _, it in ipairs(container:GetChildren()) do
            if it:IsA("Tool") then
                local n = it.Name:lower()
                if n:find("knife") then hasKnife = true end
                if n:find("gun") or n:find("revolver") or n:find("sheriff") then hasGun = true end
            end
        end
    end
    scan(p.Backpack)
    scan(p.Character)
    if hasKnife then return "Murderer" end
    if hasGun then return "Sheriff" end
    return "Innocent"
end

local function getWeapon(p, wtype)
    local targets = wtype == "knife" and {"knife"} or {"gun", "revolver", "sheriff"}
    local function check(container)
        if not container then return nil end
        for _, item in ipairs(container:GetChildren()) do
            if item:IsA("Tool") then
                local n = item.Name:lower()
                for _, kw in ipairs(targets) do
                    if n:find(kw) then return item end
                end
            end
        end
        return nil
    end
    return check(p.Character) or check(p.Backpack)
end

local function findMurderer()
    for _, p in ipairs(Players:GetPlayers()) do
        if getJob(p) == "Murderer" then return p end
    end
    return nil
end

local function findSheriff()
    for _, p in ipairs(Players:GetPlayers()) do
        if getJob(p) == "Sheriff" then return p end
    end
    return nil
end

local function findNearestPlayer()
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil end
    local nearest, minDist = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local otherRoot = p.Character:FindFirstChild("HumanoidRootPart")
            if otherRoot then
                local d = (myRoot.Position - otherRoot.Position).Magnitude
                if d < minDist then
                    minDist = d
                    nearest = p
                end
            end
        end
    end
    return nearest
end

local function getMap()
    for _, o in ipairs(Workspace:GetChildren()) do
        if o:FindFirstChild("CoinContainer") and o:FindFirstChild("Spawns") then
            return o
        end
    end
    return nil
end

-- =====================================================================
-- ESP & COINS & COMBAT ACTIONS
-- =====================================================================
local function clearHighlights()
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("Highlight") and v.Name == "BrN_JobHighlight" then
            v:Destroy()
        end
    end
end

local function updateHighlights()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LocalPlayer then continue end
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hum or hum.Health <= 0 then continue end

        local hl = char:FindFirstChild("BrN_JobHighlight")
        if not hl then
            hl = Instance.new("Highlight")
            hl.Name = "BrN_JobHighlight"
            hl.FillTransparency = 0.6
            hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = char
        end

        local job = getJob(plr)
        if job == "Murderer" then
            hl.FillColor = Color3.new(1, 0, 0)
            hl.OutlineColor = Color3.new(1, 0, 0)
        elseif job == "Sheriff" then
            hl.FillColor = Color3.new(0, 0.5, 1)
            hl.OutlineColor = Color3.new(0, 0.5, 1)
        else
            hl.FillColor = Color3.new(1, 1, 1)
            hl.OutlineColor = Color3.new(1, 1, 1)
        end
    end
end

local function enableJobESP()
    jobEspEnabled = true
    if jobEspLoop then task.cancel(jobEspLoop) end
    jobEspLoop = task.spawn(function()
        while jobEspEnabled do
            pcall(function()
                for _, plr in ipairs(Players:GetPlayers()) do
                    local head = plr.Character and plr.Character:FindFirstChild("Head")
                    if head then
                        local bill = head:FindFirstChild("BrN_JobLabel")
                        if not bill then
                            bill = Instance.new("BillboardGui")
                            bill.Name = "BrN_JobLabel"
                            bill.Size = UDim2.new(0, 100, 0, 30)
                            bill.StudsOffset = Vector3.new(0, 2.5, 0)
                            bill.AlwaysOnTop = true
                            bill.Parent = head

                            local txt = Instance.new("TextLabel")
                            txt.Name = "Label"
                            txt.BackgroundTransparency = 1
                            txt.Size = UDim2.new(1, 0, 1, 0)
                            txt.TextSize = 15
                            txt.Font = Enum.Font.ArialBold
                            txt.Parent = bill
                        end
                        local txt = bill:FindFirstChild("Label")
                        local job = getJob(plr)
                        if txt then
                            txt.Text = job
                            if job == "Murderer" then
                                txt.TextColor3 = Color3.new(1, 0, 0)
                            elseif job == "Sheriff" then
                                txt.TextColor3 = Color3.new(0, 0.5, 1)
                            else
                                txt.TextColor3 = Color3.new(1, 1, 1)
                            end
                        end
                    end
                end
                updateHighlights()
            end)
            task.wait(0.3)
        end
    end)
end

local function disableJobESP()
    jobEspEnabled = false
    if jobEspLoop then task.cancel(jobEspLoop); jobEspLoop = nil end
    for _, plr in ipairs(Players:GetPlayers()) do
        local head = plr.Character and plr.Character:FindFirstChild("Head")
        local label = head and head:FindFirstChild("BrN_JobLabel")
        if label then label:Destroy() end
    end
    clearHighlights()
end

local function getClosestModel(models)
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil end
    local closest, minDist = nil, math.huge
    for _, model in ipairs(models) do
        local pos = model:GetPivot().Position
        local dist = (myRoot.Position - pos).Magnitude
        if dist < minDist then
            minDist = dist
            closest = model
        end
    end
    return closest
end

local function enableCoinV2()
    coinV2Enabled = true
    if coinV2Loop then task.cancel(coinV2Loop) end
    coinV2Loop = task.spawn(function()
        while coinV2Enabled do
            task.wait(0.05)
            pcall(function()
                local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                local map = getMap()
                local container = map and map:FindFirstChild("CoinContainer")
                if myRoot and container then
                    local coins = container:GetChildren()
                    if #coins > 0 then
                        local closest = getClosestModel(coins)
                        if closest then
                            local dist = (myRoot.Position - closest:GetPivot().Position).Magnitude
                            local tw = TweenService:Create(myRoot, TweenInfo.new(math.clamp(dist * 0.05, 0.01, 2)), {CFrame = closest:GetPivot()})
                            tw:Play()
                            tw.Completed:Wait()
                            pcall(function() closest:Destroy() end)
                        end
                    end
                end
            end)
        end
    end)
end

local function disableCoinV2()
    coinV2Enabled = false
    if coinV2Loop then task.cancel(coinV2Loop); coinV2Loop = nil end
end

local function enableCoinV1()
    autoCollectGoldEnabled = true
    if autoCollectGoldLoop then task.cancel(autoCollectGoldLoop) end
    autoCollectGoldLoop = task.spawn(function()
        while autoCollectGoldEnabled do
            task.wait(0.3)
            pcall(function()
                local myChar = LocalPlayer.Character
                local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
                local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
                if not myChar or not myRoot or not myHum or myHum.Health <= 0 then return end

                for _, desc in ipairs(Workspace:GetDescendants()) do
                    if not autoCollectGoldEnabled then break end
                    local nl = desc.Name:lower()
                    if nl:find("coin") or nl:find("gold") or nl:find("money") or nl:find("cash") then
                        if desc:IsA("Tool") and desc.Parent ~= LocalPlayer.Backpack and desc.Parent ~= myChar then
                            pcall(function() desc.Parent = LocalPlayer.Backpack end)
                        elseif desc:IsA("BasePart") or desc:IsA("Model") then
                            local pos = desc:IsA("Model") and desc:GetPivot().Position or (desc:IsA("BasePart") and desc.Position or nil)
                            if pos then
                                local orig = myRoot.CFrame
                                myRoot.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
                                task.wait(0.05)
                                if myRoot and myRoot.Parent then myRoot.CFrame = orig end
                                task.wait(0.2)
                            end
                        end
                    end
                end
            end)
        end
    end)
end

local function disableCoinV1()
    autoCollectGoldEnabled = false
    if autoCollectGoldLoop then task.cancel(autoCollectGoldLoop); autoCollectGoldLoop = nil end
end

local function enableAutoPickGun()
    autoPickGunEnabled = true
    if autoPickGunLoop then task.cancel(autoPickGunLoop) end
    autoPickGunLoop = task.spawn(function()
        while autoPickGunEnabled do
            task.wait(0.3)
            pcall(function()
                local myChar = LocalPlayer.Character
                local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
                local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
                if not myChar or not myRoot or not myHum or myHum.Health <= 0 then return end
                if getWeapon(LocalPlayer, "gun") then return end

                local target
                for _, desc in ipairs(Workspace:GetDescendants()) do
                    if desc:IsA("Tool") and not desc:IsDescendantOf(LocalPlayer) then
                        local nl = desc.Name:lower()
                        if nl:find("gun") or nl:find("revolver") or nl:find("sheriff") then
                            target = desc
                            break
                        end
                    end
                end
                if target then
                    local orig = myRoot.CFrame
                    local pos = target:FindFirstChild("Handle") and target.Handle.Position or target:GetPivot().Position
                    myRoot.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
                    task.wait(0.25)
                    pcall(function() target.Parent = LocalPlayer.Backpack end)
                    if myRoot and myRoot.Parent then myRoot.CFrame = orig end
                    notify("Auto Gun", "Picked up a gun!", 2)
                end
            end)
        end
    end)
end

local function disableAutoPickGun()
    autoPickGunEnabled = false
    if autoPickGunLoop then task.cancel(autoPickGunLoop); autoPickGunLoop = nil end
end

local function powerfulFling(targetPlayer)
    if not targetPlayer or not targetPlayer.Character then
        notify("Fling", "Invalid target player", 3)
        return
    end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = hum and hum.RootPart
    local tChar = targetPlayer.Character
    local tHum = tChar:FindFirstChildOfClass("Humanoid")
    local tRoot = tHum and tHum.RootPart
    local tHead = tChar:FindFirstChild("Head")
    if not char or not hum or not root or not tRoot then return end

    local oldPos = root.CFrame
    local oldFPDH = Workspace.FallenPartsDestroyHeight
    Workspace.FallenPartsDestroyHeight = 0 / 0

    if tHead then Camera.CameraSubject = tHead elseif tHum then Camera.CameraSubject = tHum end

    local bv = Instance.new("BodyVelocity")
    bv.Name = "BrN_Vel"
    bv.Velocity = Vector3.new(9e8, 9e8, 9e8)
    bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bv.Parent = root

    hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
    local timeout = tick() + 2
    local angle = 0
    repeat
        angle += 100
        local part = tHead or tRoot
        root.CFrame = CFrame.new(part.Position) * CFrame.new(0, 1.5, 0) * CFrame.Angles(math.rad(angle), 0, 0)
        root.AssemblyLinearVelocity = Vector3.new(9e7, 9e7 * 10, 9e7)
        root.AssemblyAngularVelocity = Vector3.new(9e8, 9e8, 9e8)
        task.wait()
    until not tRoot.Parent or hum.Health <= 0 or tick() > timeout

    bv:Destroy()
    hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
    Camera.CameraSubject = hum
    root.CFrame = oldPos * CFrame.new(0, 0.5, 0)
    hum:ChangeState(Enum.HumanoidStateType.GettingUp)
    Workspace.FallenPartsDestroyHeight = oldFPDH
    notify("Fling", "Finished fling on " .. targetPlayer.Name, 2)
end

local function killerAutoKillAll()
    if getJob(LocalPlayer) ~= "Murderer" then
        notify("Killer", "Only Murderer can use this!", 3)
        return
    end
    if autoKillLoop then
        task.cancel(autoKillLoop)
        autoKillLoop = nil
        notify("Auto Kill All", "Stopped!", 2)
        return
    end

    local targets = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local tHum = p.Character:FindFirstChildOfClass("Humanoid")
            if tHum and tHum.Health > 0 then
                if getJob(p) == "Sheriff" then
                    table.insert(targets, 1, p)
                else
                    table.insert(targets, p)
                end
            end
        end
    end

    if #targets == 0 then
        notify("Auto Kill All", "No alive targets found", 3)
        return
    end

    autoKillLoop = task.spawn(function()
        local kills = 0
        for _, target in ipairs(targets) do
            if not autoKillLoop then break end
            local myChar = LocalPlayer.Character
            local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
            local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
            local knife = getWeapon(LocalPlayer, "knife")
            if not myChar or not myRoot or not myHum or myHum.Health <= 0 or not knife then break end

            local start = os.clock()
            while os.clock() - start < 5 do
                if not autoKillLoop then break end
                local tHum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
                local tRoot = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
                if not tHum or tHum.Health <= 0 or not tRoot then
                    kills += 1
                    break
                end
                myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 2)
                if knife.Parent ~= myChar then
                    myHum:EquipTool(knife)
                end
                pcall(function() knife:Activate() end)
                task.wait(0.1)
            end
        end
        autoKillLoop = nil
        notify("Auto Kill All", "Done! Killed " .. tostring(kills) .. "/" .. tostring(#targets), 3)
    end)
end

local function killAllV2()
    if getJob(LocalPlayer) ~= "Murderer" then
        notify("Killer", "Only Murderer can use this!", 3)
        return
    end
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local knife = getWeapon(LocalPlayer, "knife")
    if not char or not root or not hum or not knife then
        notify("Killer", "Knife not found", 3)
        return
    end
    if knife.Parent ~= char then hum:EquipTool(knife) end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local tr = p.Character.HumanoidRootPart
            tr.Anchored = true
            tr.CFrame = root.CFrame + root.CFrame.LookVector * 1
        end
    end
    pcall(function()
        if knife:FindFirstChild("Stab") then
            knife.Stab:FireServer("Slash")
        else
            knife:Activate()
        end
    end)
    notify("Killer", "Attempted Kill All V2!", 2)
end

local function hostageAll()
    if getJob(LocalPlayer) ~= "Murderer" then
        notify("Killer", "Only Murderer can use this!", 3)
        return
    end
    local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local tr = p.Character.HumanoidRootPart
            tr.Anchored = true
            tr.CFrame = root.CFrame + root.CFrame.LookVector * 5
        end
    end
    notify("Killer", "Anchored everyone in front of you!", 2)
end

local function enableKillAura()
    killAuraEnabled = true
    if killAuraConn then killAuraConn:Disconnect() end
    killAuraConn = RunService.Heartbeat:Connect(function()
        if not killAuraEnabled or getJob(LocalPlayer) ~= "Murderer" then return end
        local char = LocalPlayer.Character
        local mr = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not mr or not hum then return end

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                local tr = p.Character.HumanoidRootPart
                if (tr.Position - mr.Position).Magnitude < 7 then
                    tr.Anchored = true
                    tr.CFrame = mr.CFrame + mr.CFrame.LookVector * 2
                    local knife = getWeapon(LocalPlayer, "knife")
                    if knife then
                        if knife.Parent ~= char then hum:EquipTool(knife) end
                        pcall(function()
                            if knife:FindFirstChild("Stab") then
                                knife.Stab:FireServer("Slash")
                            else
                                knife:Activate()
                            end
                        end)
                    end
                    break
                end
            end
        end
    end)
end

local function disableKillAura()
    killAuraEnabled = false
    if killAuraConn then killAuraConn:Disconnect(); killAuraConn = nil end
end

local function throwKillNearest()
    if getJob(LocalPlayer) ~= "Murderer" then
        notify("Killer", "Only Murderer can use this!", 3)
        return
    end
    local nearest = findNearestPlayer()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local knife = getWeapon(LocalPlayer, "knife")
    if not nearest or not nearest.Character or not nearest.Character:FindFirstChild("HumanoidRootPart") or not char or not hum or not knife then
        notify("Throw Knife", "Missing target or knife", 3)
        return
    end
    if knife.Parent ~= char then hum:EquipTool(knife); task.wait(0.1) end
    pcall(function()
        if knife:FindFirstChild("Throw") then
            knife.Throw:FireServer(knife:GetPivot(), nearest.Character.HumanoidRootPart.Position)
        end
    end)
    notify("Throw Knife", "Thrown at " .. nearest.Name, 2)
end

local function godMode()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not char or not hum then return end
    local nHum = hum:Clone()
    nHum.Parent = char
    LocalPlayer.Character = nil
    nHum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
    nHum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
    nHum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    nHum.BreakJointsOnDeath = false
    hum:Destroy()
    LocalPlayer.Character = char
    Camera.CameraSubject = nHum
    nHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    local anim = char:FindFirstChild("Animate")
    if anim then anim.Disabled = true; task.wait(0.1); anim.Disabled = false end
    nHum.Health = nHum.MaxHealth
    notify("God Mode", "Enabled!", 2)
end

local function enableRange()
    rangeEnabled = true
    task.spawn(function()
        while rangeEnabled do
            for _, v in ipairs(Players:GetPlayers()) do
                if v ~= LocalPlayer and v.Character and v.Character:FindFirstChild("HumanoidRootPart") then
                    local sz = Vector3.new(rangeSize, rangeSize, rangeSize)
                    if rangeBox then
                        for _, part in ipairs(v.Character:GetChildren()) do
                            if part:IsA("BasePart") then
                                part.Size = sz
                                part.Transparency = 0.2
                            end
                        end
                    else
                        local root = v.Character.HumanoidRootPart
                        root.Size = sz
                        root.Transparency = 0.2
                        root.CanCollide = false
                    end
                end
            end
            task.wait(0.2)
        end
    end)
end

local function disableRange()
    rangeEnabled = false
end

local function teleportToGunDrop()
    local map = getMap()
    local gun = map and map:FindFirstChild("GunDrop")
    local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not gun or not root then
        notify("Gun Drop", "No GunDrop found on map", 3)
        return
    end
    local prev = root.CFrame
    root.CFrame = gun:GetPivot()
    local conn
    conn = LocalPlayer.Backpack.ChildAdded:Connect(function(child)
        if child.Name == "Gun" then
            if conn then conn:Disconnect() end
            task.wait(0.5)
            if root and root.Parent then root.CFrame = prev end
        end
    end)
    task.delay(5, function()
        if conn then conn:Disconnect() end
        if root and root.Parent then root.CFrame = prev end
    end)
end

-- =====================================================================
-- TELEPORT, FOLLOW & CAMERA LOCK
-- =====================================================================
local function tpToPlayer(p)
    local r = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local tr = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if r and tr then
        r.CFrame = tr.CFrame * CFrame.new(0, 0, 2)
        notify("Teleport", "Teleported to " .. p.Name, 2)
    end
end

local function tpNearestInnocent()
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end
    local minDist, target = math.huge, nil
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and getJob(p) == "Innocent" and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local d = (p.Character.HumanoidRootPart.Position - myRoot.Position).Magnitude
            if d < minDist then
                minDist = d
                target = p
            end
        end
    end
    if target then tpToPlayer(target) else notify("Teleport", "No Innocent found", 2) end
end

local function tpSheriff()
    local s = findSheriff()
    if s then tpToPlayer(s) else notify("Teleport", "No Sheriff found", 2) end
end

local function tpMurderer()
    local m = findMurderer()
    if m then tpToPlayer(m) else notify("Teleport", "No Murderer found", 2) end
end

local function followTargetByJob(job)
    if currentFollowLoop then currentFollowLoop:Disconnect(); currentFollowLoop = nil end
    local target
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChildOfClass("Humanoid") and p.Character:FindFirstChildOfClass("Humanoid").Health > 0 then
            if getJob(p) == job then target = p; break end
        end
    end
    if not target then
        notify("Follow", "No alive " .. job .. " found", 2)
        return
    end
    notify("Follow", "Following " .. target.Name, 2)
    currentFollowLoop = RunService.Heartbeat:Connect(function()
        local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        local tRoot = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
        local tHum = target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
        if not myRoot or not tRoot or not tHum or tHum.Health <= 0 then
            if currentFollowLoop then currentFollowLoop:Disconnect(); currentFollowLoop = nil end
            notify("Follow", "Stopped following", 2)
            return
        end
        myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 2)
    end)
end

local function forceStopFollow()
    if currentFollowLoop then
        currentFollowLoop:Disconnect()
        currentFollowLoop = nil
        notify("Follow", "Stopped following", 2)
    else
        notify("Follow", "Not currently following anyone", 2)
    end
end

local function createCrosshair()
    if crosshairUI then return end
    crosshairUI = Instance.new("ScreenGui")
    crosshairUI.Name = "BrN_Crosshair"
    crosshairUI.IgnoreGuiInset = true
    crosshairUI.Parent = PlayerGui

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 4, 0, 4)
    dot.Position = UDim2.new(0.5, -2, 0.5, -2)
    dot.BackgroundColor3 = Color3.new(1, 1, 1)
    dot.BorderSizePixel = 0
    dot.Parent = crosshairUI
    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
end

local function removeCrosshair()
    if crosshairUI then
        crosshairUI:Destroy()
        crosshairUI = nil
    end
end

local function stopTracking()
    if trackLoop then trackLoop:Disconnect(); trackLoop = nil end
    removeCrosshair()
    if LocalPlayer.Character then
        Camera.CameraSubject = LocalPlayer.Character:FindFirstChildOfClass("Humanoid") or LocalPlayer.Character
    end
    Camera.CameraType = Enum.CameraType.Custom
    notify("Cam Lock", "Stopped camera lock", 2)
end

local function startTracking(job)
    if trackLoop then trackLoop:Disconnect(); trackLoop = nil end
    removeCrosshair()
    local target
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChildOfClass("Humanoid") and p.Character:FindFirstChildOfClass("Humanoid").Health > 0 then
            if getJob(p) == job then target = p; break end
        end
    end
    if not target then
        notify("Cam Lock", "No alive " .. job .. " found", 2)
        return
    end
    notify("Cam Lock", "Locked onto " .. target.Name, 2)
    createCrosshair()
    trackLoop = RunService.RenderStepped:Connect(function()
        local tRoot = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
        if not tRoot then
            stopTracking()
            return
        end
        Camera.CameraSubject = tRoot
        Camera.CameraType = Enum.CameraType.Scriptable
        Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, tRoot.Position)
    end)
end

-- =====================================================================
-- WORLD & METATABLE HOOKS
-- =====================================================================
Workspace.DescendantAdded:Connect(function(ch)
    if gunESP and ch.Name == "GunDrop" then
        if not Workspace:FindFirstChild("BrN_GunESP") then
            local hl = gunHighlight:Clone()
            hl.Parent = Workspace
            hl.Adornee = ch
            hl.Enabled = true
        else
            Workspace.BrN_GunESP.Adornee = ch
        end
    end
    if trapESP and ch.Name == "Trap" then
        pcall(function() ch.Transparency = 0 end)
        local hl = trapHighlight:Clone()
        hl.Parent = Workspace
        hl.Adornee = ch
    end
end)

Workspace.DescendantRemoving:Connect(function(ch)
    if gunESP and ch.Name == "GunDrop" and Workspace:FindFirstChild("BrN_GunESP") then
        Workspace.BrN_GunESP:Destroy()
    end
end)

Workspace.ChildAdded:Connect(function(chi)
    if chi.Name == "ThrowingKnife" and ignoreKnife then
        pcall(function() chi:Destroy() end)
    end
end)

pcall(function()
    if not hookmetamethod or not getnamecallmethod then return end
    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
        local args = {...}
        if antifail and not checkcaller() and getnamecallmethod() == "FireServer" and args[1] == "SetPlayerMinigameResult" then
            args[2] = true
            return oldNamecall(self, unpack(args))
        end
        return oldNamecall(self, ...)
    end)
end)

-- =====================================================================
-- RAYFIELD TABS & ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local MainTab = Window:CreateTab("Main", "zap")
local TeleportTab = Window:CreateTab("Teleport & Follow", "map")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Murder Mystery 2")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        disableJobESP()
        disableCoinV1()
        disableCoinV2()
        disableAutoPickGun()
        disableKillAura()
        disableRange()
        stopTracking()
        forceStopFollow()
        if Workspace:FindFirstChild("BrN_GunESP") then Workspace.BrN_GunESP:Destroy() end
        for _, c in ipairs(Workspace:GetChildren()) do
            if c.Name == "BrN_TrapESP" then c:Destroy() end
        end
        Rayfield:Destroy()
    end
})

-- MAIN TAB: TOGGLES
MainTab:CreateSection("Toggles & ESP")
MainTab:CreateToggle({
    Name = "Role ESP (Murderer / Sheriff / Innocent)",
    CurrentValue = false,
    Flag = "RoleESPToggle",
    Callback = function(v)
        if v then enableJobESP() else disableJobESP() end
    end
})

MainTab:CreateToggle({
    Name = "Auto Collect Coins V1",
    CurrentValue = false,
    Flag = "CoinV1Toggle",
    Callback = function(v)
        if v then enableCoinV1() else disableCoinV1() end
    end
})

MainTab:CreateToggle({
    Name = "Auto Collect Coins V2 (Tween)",
    CurrentValue = false,
    Flag = "CoinV2Toggle",
    Callback = function(v)
        if v then enableCoinV2() else disableCoinV2() end
    end
})

MainTab:CreateToggle({
    Name = "Auto Pick Up Gun",
    CurrentValue = false,
    Flag = "AutoPickGunToggle",
    Callback = function(v)
        if v then enableAutoPickGun() else disableAutoPickGun() end
    end
})

MainTab:CreateToggle({
    Name = "Ignore Throwing Knives",
    CurrentValue = false,
    Flag = "IgnoreKnifeToggle",
    Callback = function(v)
        ignoreKnife = v
    end
})

MainTab:CreateToggle({
    Name = "Gun Drop ESP",
    CurrentValue = false,
    Flag = "GunESPToggle",
    Callback = function(v)
        gunESP = v
        if not v and Workspace:FindFirstChild("BrN_GunESP") then
            Workspace.BrN_GunESP:Destroy()
        elseif v then
            local map = getMap()
            local gun = map and map:FindFirstChild("GunDrop")
            if gun then
                local hl = gunHighlight:Clone()
                hl.Parent = Workspace
                hl.Adornee = gun
            end
        end
    end
})

MainTab:CreateToggle({
    Name = "Trap ESP",
    CurrentValue = false,
    Flag = "TrapESPToggle",
    Callback = function(v)
        trapESP = v
        if v then
            for _, d in ipairs(Workspace:GetDescendants()) do
                if d.Name == "Trap" then
                    pcall(function() d.Transparency = 0 end)
                    local hl = trapHighlight:Clone()
                    hl.Parent = Workspace
                    hl.Adornee = d
                end
            end
        else
            for _, c in ipairs(Workspace:GetChildren()) do
                if c.Name == "BrN_TrapESP" then c:Destroy() end
            end
        end
    end
})

MainTab:CreateToggle({
    Name = "Anti-Fail Minigames",
    CurrentValue = false,
    Flag = "AntiFailToggle",
    Callback = function(v)
        antifail = v
    end
})

MainTab:CreateToggle({
    Name = "Hitbox / Reach Modifier",
    CurrentValue = false,
    Flag = "RangeToggle",
    Callback = function(v)
        if v then enableRange() else disableRange() end
    end
})

MainTab:CreateToggle({
    Name = "Expand All Character Parts",
    CurrentValue = false,
    Flag = "RangeAllPartsToggle",
    Callback = function(v)
        rangeBox = v
    end
})

MainTab:CreateSlider({
    Name = "Hitbox Size",
    Range = {1, 10},
    Increment = 1,
    Suffix = "x",
    CurrentValue = 1,
    Flag = "RangeSizeSlider",
    Callback = function(v)
        rangeSize = v
    end
})

-- MAIN TAB: ACTIONS
MainTab:CreateSection("Killer & Combat Actions")
MainTab:CreateButton({
    Name = "God Mode",
    Callback = godMode
})

MainTab:CreateButton({
    Name = "Fling Murderer",
    Callback = function()
        local m = findMurderer()
        if not m then notify("Fling", "No Murderer found", 2)
        elseif m == LocalPlayer then notify("Fling", "Cannot fling yourself", 2)
        else powerfulFling(m) end
    end
})

MainTab:CreateButton({
    Name = "Fling Sheriff",
    Callback = function()
        local s = findSheriff()
        if not s then notify("Fling", "No Sheriff found", 2)
        elseif s == LocalPlayer then notify("Fling", "Cannot fling yourself", 2)
        else powerfulFling(s) end
    end
})

MainTab:CreateButton({
    Name = "Toggle Kill Aura (Murderer)",
    Callback = function()
        if killAuraEnabled then
            disableKillAura()
            notify("Kill Aura", "Disabled", 2)
        else
            enableKillAura()
            notify("Kill Aura", "Enabled", 2)
        end
    end
})

MainTab:CreateButton({
    Name = "Kill All V2 (Murderer)",
    Callback = killAllV2
})

MainTab:CreateButton({
    Name = "Hostage / Bring All (Murderer)",
    Callback = hostageAll
})

MainTab:CreateButton({
    Name = "Throw Knife at Nearest Player",
    Callback = throwKillNearest
})

MainTab:CreateButton({
    Name = "Auto Kill All V1 (Murderer)",
    Callback = killerAutoKillAll
})

MainTab:CreateButton({
    Name = "Send Roles to Chat",
    Callback = function()
        local murd = findMurderer()
        local sher = findSheriff()
        local msg = "Sheriff: " .. (sher and sher.Name or "None") .. " | Murderer: " .. (murd and murd.Name or "None")
        pcall(function()
            local channels = TextChatService:FindFirstChild("TextChannels")
            if channels then
                for _, ch in ipairs(channels:GetChildren()) do
                    if ch.Name ~= "RBXSystem" and ch.SendAsync then
                        ch:SendAsync(msg)
                    end
                end
            end
        end)
        notify("Chat", "Roles sent!", 2)
    end
})

MainTab:CreateButton({
    Name = "Teleport to Gun Drop",
    Callback = teleportToGunDrop
})

-- TELEPORT & FOLLOW TAB
TeleportTab:CreateSection("Instant Teleports")
TeleportTab:CreateButton({
    Name = "Teleport to Nearest Innocent",
    Callback = tpNearestInnocent
})

TeleportTab:CreateButton({
    Name = "Teleport to Sheriff",
    Callback = tpSheriff
})

TeleportTab:CreateButton({
    Name = "Teleport to Murderer",
    Callback = tpMurderer
})

TeleportTab:CreateSection("Follow & Camera Lock")
TeleportTab:CreateButton({
    Name = "Follow Innocent",
    Callback = function() followTargetByJob("Innocent") end
})

TeleportTab:CreateButton({
    Name = "Follow Sheriff",
    Callback = function() followTargetByJob("Sheriff") end
})

TeleportTab:CreateButton({
    Name = "Follow Murderer",
    Callback = function() followTargetByJob("Murderer") end
})

TeleportTab:CreateButton({
    Name = "Camera Lock: Murderer",
    Callback = function()
        if trackLoop then stopTracking() else startTracking("Murderer") end
    end
})

TeleportTab:CreateButton({
    Name = "Camera Lock: Sheriff",
    Callback = function()
        if trackLoop then stopTracking() else startTracking("Sheriff") end
    end
})

TeleportTab:CreateButton({
    Name = "Stop Following",
    Callback = forceStopFollow
})

TeleportTab:CreateButton({
    Name = "Teleport Murderer to Spawn",
    Callback = function()
        local m = findMurderer()
        local root = m and m.Character and m.Character:FindFirstChild("HumanoidRootPart")
        if root then
            root.CFrame = CFrame.new(352.42, 522.05, -8.30)
            notify("Teleport", "Teleported " .. m.Name .. " to spawn!", 2)
        else
            notify("Teleport", "No alive Murderer found", 2)
        end
    end
})

notify("BrN Hub", "Loaded successfully!", 4)
