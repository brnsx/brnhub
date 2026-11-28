-- BABFT autofarm by BrN Hub (Rayfield UI)
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local isPhone = UIS.TouchEnabled and not UIS.KeyboardEnabled

local cfg = {
    farm = false, speed = 461, mode = "Old (fastest)", yOffset = -9.5,
    antiAfk = true,
    afkSpace = 600,
    idleReset = 5,
}

local function fastMode()
    return cfg.mode ~= "New"
end
local function isExperimental()
    return cfg.mode == "Experimental"
end

local function extractOption(v, fallback)
    if type(v) == "table" then
        return v[1] or fallback
    end
    return v or fallback
end

local RAYFIELD_URL = "https://sirius.menu/rayfield"

local genv0 = getgenv()
if genv0.__brnHubUI and type(genv0.__brnHubUI.Destroy) == "function" then
    pcall(function() genv0.__brnHubUI:Destroy() end)
end

local Rayfield = loadstring(game:HttpGet(RAYFIELD_URL))()
genv0.__brnHubUI = Rayfield

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "BABFT Autofarm",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = false,
        FolderName = "BrNHub",
        FileName = "BABFTConfig",
    },
    Discord = {
        Enabled = false,
        Invite = "GgshjzxxFS",
        RememberJoins = true,
    },
    KeySystem = false,
})

local Tabs = {
    Info = Window:CreateTab("Info", 0),
    Farm = Window:CreateTab("Farm", 0),
    Rates = Window:CreateTab("Rates", 0),
    Misc = Window:CreateTab("Misc", 0),
}

-- Info ------------------------------------------------------------------
Tabs.Info:CreateSection("About")
Tabs.Info:CreateParagraph({
    Title = "BrN Hub",
    Content = "Autofarm for Build A Boat For Treasure\nBrN Hub\n\nLaunch your boat, ride the stage line, open the golden chest, respawn.",
})
Tabs.Info:CreateButton({
    Name = "Our Discord Server",
    Callback = function()
        pcall(setclipboard, "https://discord.gg/GgshjzxxFS")
        Rayfield:Notify({
            Title = "BrN Hub",
            Content = "Discord link copied",
            Duration = 3,
            Image = 0,
        })
    end,
})

-- Farm ------------------------------------------------------------------
Tabs.Farm:CreateSection("Automation")
local farmTog = Tabs.Farm:CreateToggle({
    Name = "Farm",
    CurrentValue = false,
    Flag = "BrN_Farm",
    Callback = function(v)
        cfg.farm = v
    end,
})

Tabs.Farm:CreateSection("Settings")
local speedSld = Tabs.Farm:CreateSlider({
    Name = "Fly speed",
    Range = { 20, 461 },
    Increment = 1,
    Suffix = " studs/s",
    CurrentValue = 461,
    Flag = "BrN_FlySpeed",
    Callback = function(v)
        cfg.speed = v
    end,
})
local modeDrop = Tabs.Farm:CreateDropdown({
    Name = "Mode",
    Options = { "Old (fastest)", "Experimental", "New" },
    CurrentOption = { "Old (fastest)" },
    MultipleOptions = false,
    Flag = "BrN_Mode",
    Callback = function(v)
        local chosen = extractOption(v, "Old (fastest)")
        cfg.mode = chosen
        cfg.yOffset = (chosen == "New") and 0 or -9.5
    end,
})

-- Rates -----------------------------------------------------------------
Tabs.Rates:CreateSection("Gold")
local ratePara = Tabs.Rates:CreateParagraph({ Title = "Gold / 15 min", Content = "-" })
local ratePara75 = Tabs.Rates:CreateParagraph({ Title = "Gold / 75 s", Content = "-" })
local ratePara120 = Tabs.Rates:CreateParagraph({ Title = "Gold / 2 min", Content = "-" })

-- Misc -------------------------------------------------------------------
Tabs.Misc:CreateSection("Anti-AFK")
local antiTog = Tabs.Misc:CreateToggle({
    Name = "Anti-AFK",
    CurrentValue = true,
    Flag = "BrN_AntiAfk",
    Callback = function(v)
        cfg.antiAfk = v
    end,
})
local idleDrop = Tabs.Misc:CreateDropdown({
    Name = "Idle reset",
    Options = { "2 s", "5 s", "10 s", "30 s" },
    CurrentOption = { "5 s" },
    MultipleOptions = false,
    Flag = "BrN_IdleReset",
    Callback = function(v)
        local chosen = extractOption(v, "5 s")
        cfg.idleReset = tonumber(chosen:sub(1, -3)) or 5
    end,
})
local spaceDrop = Tabs.Misc:CreateDropdown({
    Name = "Space tap",
    Options = { "5 min", "10 min", "20 min", "30 min", "Off" },
    CurrentOption = { "10 min" },
    MultipleOptions = false,
    Flag = "BrN_SpaceTap",
    Callback = function(v)
        local chosen = extractOption(v, "10 min")
        if chosen == "Off" then
            cfg.afkSpace = 0
        else
            cfg.afkSpace = (tonumber(chosen:sub(1, -5)) or 10) * 60
        end
    end,
})
local afkPara = Tabs.Misc:CreateParagraph({
    Title = "Anti-AFK status",
    Content = "on | idle reset: 0 s | space taps: 0",
})

-- ===== core farm logic =====
local genv = getgenv()
genv.__babftGen = (genv.__babftGen or 0) + 1
local myGen = genv.__babftGen
local STATE = STATE or {}
local running = true
if STATE.onCleanup then STATE.onCleanup(function() running = false end) end
local function alive()
    if genv.__babftGen ~= myGen then return false end
    if not running then return false end
    if STATE.alive then return STATE.alive() end
    return true
end

local function waitRespawn(limit)
    limit = limit or 30
    local t0 = os.clock()
    local sawZero = false
    while alive() and cfg.farm and os.clock() - t0 < limit do
        local h = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if not h then
            sawZero = true
        elseif h.Health <= 0 then
            sawZero = true
        elseif h.Health >= 100 and (sawZero or os.clock() - t0 > 0.5) then
            return true
        end
        task.wait(0.05)
    end
    return false
end

local function liveHum()
    local c = LP.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    local r = c and c:FindFirstChild("HumanoidRootPart")
    if not (h and r) then return nil end
    if h.Health <= 0 then return nil end
    return h, r
end

local function waitAlive(limit)
    local t0 = os.clock()
    while alive() and cfg.farm and os.clock() - t0 < (limit or 10) do
        local h, r = liveHum()
        if h and r and h.Health >= 100 then return true end
        task.wait(0.05)
    end
    return false
end

-- ===== anti-afk =====
local VirtualUser = game:GetService("VirtualUser")
local VIM = game:GetService("VirtualInputManager")
local afk = { resets = 0, taps = 0, lastReset = os.clock(), lastTap = os.clock() }

local function resetIdle()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
    afk.resets = afk.resets + 1
    afk.lastReset = os.clock()
end

local function tapSpace()
    pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Space, false, game) end)
    task.delay(0.1, function()
        pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
    end)
    afk.taps = afk.taps + 1
    afk.lastTap = os.clock()
end

if genv0.__babftIdled then pcall(function() genv0.__babftIdled:Disconnect() end) end
genv0.__babftIdled = LP.Idled:Connect(function()
    if not cfg.antiAfk then return end
    if not alive() then return end
    resetIdle()
end)

task.spawn(function()
    local lastUi = 0
    while alive() do
        if cfg.antiAfk then
            local gap = cfg.idleReset or 5
            if os.clock() - afk.lastReset >= gap then resetIdle() end
            if (cfg.afkSpace or 0) > 0 and os.clock() - afk.lastTap >= cfg.afkSpace then
                if not cfg.farm then tapSpace() else afk.lastTap = os.clock() end
            end
        else
            afk.lastTap = os.clock()
        end
        if os.clock() - lastUi >= 5 then
            lastUi = os.clock()
            local line
            if cfg.antiAfk then
                line = string.format("on | idle reset: %ds ago (x%d) | space taps: %d",
                    math.floor(os.clock() - afk.lastReset), afk.resets, afk.taps)
            else
                line = string.format("off | idle reset paused (x%d) | space taps: %d", afk.resets, afk.taps)
            end
            pcall(function() afkPara:Set({ Title = "Anti-AFK status", Content = line }) end)
        end
        task.wait(0.5)
    end
end)

local WAYPOINTS = {
    Vector3.new(-54, 27, 1108), Vector3.new(-54, 27, 1368), Vector3.new(-54, 27, 2138), Vector3.new(-54, 27, 2908), Vector3.new(-54, 27, 3678), Vector3.new(-54, 27, 4448),
    Vector3.new(-54, 27, 5218), Vector3.new(-54, 27, 5988), Vector3.new(-54, 27, 6758),
    Vector3.new(-54, 27, 7528), Vector3.new(-54, 27, 8298), Vector3.new(-54, 9, 8447),
}
local CHEST = Vector3.new(-55.7, -356, 9492)

local function hrp() local c = LP.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function noclipOn()
    local c = LP.Character
    if c then for _, v in ipairs(c:GetDescendants()) do if v:IsA("BasePart") then v.CanCollide = false end end end
end
local function flyTo(target, speed)
    target = target + Vector3.new(0, cfg.yOffset or 0, 0)
    local h = hrp()
    if not h then return false end
    local t0 = os.clock()
    local conn
    local done = false
    conn = game:GetService("RunService").Heartbeat:Connect(function(dt)
        if not alive() or not cfg.farm then done = true return end
        local hum, hh = liveHum()
        if not hh then hh = hrp() end
        if not hh or (hum and hum.Health <= 0) then done = true return end
        noclipOn()
        local d = target - hh.Position
        if d.Magnitude < 8 then done = true return end
        hh.AssemblyLinearVelocity = Vector3.zero
        hh.AssemblyAngularVelocity = Vector3.zero
        local maxStep = speed * math.min(dt, 0.05)
        local flat = Vector3.new(d.X, 0, d.Z)
        local horiz = flat.Magnitude > 1e-3 and flat.Unit or Vector3.zero
        local yStep = math.clamp(d.Y, -maxStep, maxStep)
        local step = horiz * math.min(maxStep, flat.Magnitude) + Vector3.new(0, yStep, 0)
        local look = horiz.Magnitude > 0 and horiz or Vector3.new(0, 0, 1)
        local torso = hh.Position + step
        local up = math.abs(look.Y) > 0.99 and Vector3.new(1, 0, 0) or Vector3.new(0, 1, 0)
        hh.CFrame = CFrame.lookAt(torso, torso + look, up)
        if os.clock() - t0 > (fastMode() and 60 or 180) then done = true end
    end)
    local waitStep = fastMode() and 0.03 or 0.1
    while not done and alive() and cfg.farm do task.wait(waitStep) end
    pcall(function() conn:Disconnect() end)
    return done
end
local function doLaunch()
    local btn = LP.PlayerGui:FindFirstChild("LaunchBoatGui")
    btn = btn and btn:FindFirstChild("PromptLaunch")
    btn = btn and btn:FindFirstChild("Yes")
    if not btn then return false end
    local ok = false
    for _, c in ipairs(getconnections(btn.MouseButton1Click)) do
        local s = pcall(function() c.Function() end)
        if s then ok = true end
    end
    return ok
end
local function gold()
    local g = LP.PlayerGui:FindFirstChild("GoldGui")
    g = g and g:FindFirstChild("Frame")
    g = g and g:FindFirstChild("Amount")
    return tonumber(g and g.Text) or nil
end

task.spawn(function()
    local lastG = gold()
    local lastP = nil
    local hist = {}
    while alive() do
        task.wait(2)
        local now = os.clock()
        local g = gold()
        if g ~= nil and lastG ~= nil and g ~= lastG then print("[BrN Hub] GOLD " .. lastG .. " -> " .. g) end
        if g ~= nil then
            if lastG ~= nil and g > lastG then table.insert(hist, { t = now, v = g - lastG }) end
            lastG = g
            local cut = now - 900
            local sum15 = 0
            local sum75 = 0
            local sum120 = 0
            local fresh = {}
            for _, e in ipairs(hist) do
                if e.t >= cut then
                    sum15 = sum15 + e.v
                    if e.t >= now - 75 then sum75 = sum75 + e.v end
                    if e.t >= now - 120 then sum120 = sum120 + e.v end
                    table.insert(fresh, e)
                end
            end
            hist = fresh
            pcall(function() ratePara:Set({ Title = "Gold / 15 min", Content = tostring(sum15) .. " gold (now: " .. g .. ")" }) end)
            pcall(function() ratePara75:Set({ Title = "Gold / 75 s", Content = tostring(sum75) .. " gold (now: " .. g .. ")" }) end)
            pcall(function() ratePara120:Set({ Title = "Gold / 2 min", Content = tostring(sum120) .. " gold (now: " .. g .. ")" }) end)
        end
        local h = hrp()
        local p = h and h.Position or nil
        if p and lastP and (p - lastP).Magnitude > 500 then print("[BrN Hub] TELEPORT") end
        if p then lastP = p end
    end
end)

game:GetService("RunService").Heartbeat:Connect(function()
    if genv.__babftGen ~= myGen then return end
    if cfg.farm then
        local h = hrp()
        if h then
            h.AssemblyLinearVelocity = Vector3.zero
            h.AssemblyAngularVelocity = Vector3.zero
            local c = LP.Character
            if c then for _, v in ipairs(c:GetDescendants()) do if v:IsA("BasePart") then v.CanCollide = false end end end
        end
        pcall(function()
            for _, d in ipairs(LP.PlayerGui:GetDescendants()) do
                if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible then
                    local hit = d.Name:lower():find("claim") ~= nil
                    if not hit then
                        for _, ch in ipairs(d:GetDescendants()) do
                            if (ch:IsA("TextLabel") or ch:IsA("TextButton")) and tostring(ch.Text or ""):lower():find("claim") then hit = true break end
                        end
                    end
                    if hit then
                        for _, cn in ipairs(getconnections(d.MouseButton1Click)) do pcall(function() cn.Function() end) end
                        for _, cn in ipairs(getconnections(d.Activated)) do pcall(function() cn.Function() end) end
                    end
                end
            end
        end)
    end
end)

task.spawn(function()
    print("[BrN Hub] ready (Rayfield)")
    while alive() do
        if cfg.farm then
            local wt0 = os.clock()
            local waitStep = fastMode() and 0.1 or 0.5
            local waitMax = fastMode() and 3 or 15
            while alive() and cfg.farm and hrp() == nil and os.clock() - wt0 < waitMax do task.wait(waitStep) end
            if os.clock() - wt0 >= waitMax then waitAlive(2) end
            if liveHum() then
                local z = nil
                pcall(function()
                    for _, zz in ipairs(workspace:GetChildren()) do
                        if zz.Name:find("Zone") then
                            local tc = zz:FindFirstChild("TeamColor")
                            if tc and LP.Team and tostring(tc.Value) == tostring(LP.Team.TeamColor) then z = zz break end
                        end
                    end
                end)
                for _ = 1, 3 do
                    if not alive() or not cfg.farm then break end
                    if z and z.Launched.Value then break end
                    doLaunch()
                    if not fastMode() then task.wait(0.2) end
                end
                if not fastMode() then flyTo(Vector3.new(-54, 27, 300), cfg.speed) end
                local stageT0 = nil
                local stopAt = isExperimental() and #WAYPOINTS or (#WAYPOINTS - 1)
                for i, wp in ipairs(WAYPOINTS) do
                    if not alive() or not cfg.farm then break end
                    if fastMode() and i >= stopAt then break end
                    local sp = cfg.speed
                    if fastMode() then
                        if i >= #WAYPOINTS - 2 then
                            sp = 555
                        elseif i <= 2 then
                            sp = 1400
                        else
                            if stageT0 == nil then stageT0 = os.clock() end
                            if os.clock() - stageT0 < 2 then sp = cfg.speed * 0.9 end
                        end
                    end
                    sp = sp * (1.0144 ^ i)
                    flyTo(wp, sp)
                    if i <= 3 then task.wait(0.06)
                    elseif i < 5 then task.wait(0.17)
                    elseif i >= #WAYPOINTS - 1 then task.wait(0.17 * (0.603 ^ (#WAYPOINTS - i)))
                    else task.wait(0.17 * (0.914 ^ (i - 4))) end
                end
                if fastMode() and alive() and cfg.farm then
                    local h2 = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
                    if h2 then
                        local okL = pcall(function() LP:LoadCharacter() end)
                        if not okL then pcall(function() h2.Health = 0 end) end
                    end
                    if isExperimental() then
                        waitRespawn()
                    else
                        task.wait(2)
                        waitAlive(6)
                    end
                end
                if alive() and cfg.farm and not fastMode() then
                    flyTo(Vector3.new(-55.7, 9, 9492), cfg.speed)
                    flyTo(CHEST, cfg.speed * 1.5)
                    local g0 = gold()
                    local t1 = os.clock()
                    while alive() and cfg.farm and os.clock() - t1 < (fastMode() and 0.1 or 8) do
                        local hh = hrp()
                        if hh then hh.CFrame = CFrame.new(CHEST + Vector3.new(0, math.sin(os.clock() * 6) * 2, 0)) end
                        local g1 = gold()
                        if g0 ~= nil and g1 ~= nil and g1 > g0 then break end
                        task.wait(0.1)
                    end
                    local hend = hrp()
                    local chestPos = Vector3.new(-55.7, -358.7, 9492)
                    local cdist = hend and (hend.Position - chestPos).Magnitude or -1
                    if hend and cdist < 40 then
                        local h2 = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
                        if h2 then
                            local okL = pcall(function() LP:LoadCharacter() end)
                            if not okL then pcall(function() h2.Health = 0 end) end
                        end
                        local wt = os.clock()
                        while alive() and cfg.farm and hrp() ~= nil and os.clock() - wt < 3 do task.wait(0.2) end
                        wt = os.clock()
                        while alive() and cfg.farm and hrp() == nil and os.clock() - wt < 15 do task.wait(0.5) end
                        if fastMode() then task.wait(0) else task.wait(1.7) end
                        local hn = hrp()
                        local spawn = Vector3.new(470, -10, -25)
                        pcall(function()
                            local tm = LP.Team and game.Workspace.Teams:FindFirstChild(LP.Team.Name .. "Team")
                            local sp = tm and tm:FindFirstChild("Spawns", true)
                            sp = sp and (sp:FindFirstChildOfClass("SpawnLocation") or sp:FindFirstChildWhichIsA("BasePart", true))
                            if sp then spawn = sp.Position + Vector3.new(0, 3, 0) end
                        end)
                        hn = hrp()
                        if hn and (hn.Position - spawn).Magnitude > 200 then
                            hn.CFrame = CFrame.new(spawn)
                            if fastMode() then task.wait(0.2) else task.wait(1) end
                        end
                    end
                end
            end
        else
            task.wait(0.5)
        end
    end
end)

print("[BrN Hub] loaded (Rayfield)")
