-- Fisch Auto-Fishing
-- BrN Hub (Rayfield UI)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local VIM = game:GetService("VirtualInputManager")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")
local isPhone = UIS.TouchEnabled and not UIS.KeyboardEnabled

local genv0 = getgenv()

genv0.__fischGen = (genv0.__fischGen or 0) + 1
local myGen = genv0.__fischGen

if genv0.__brnFischUI and type(genv0.__brnFischUI.Destroy) == "function" then
    pcall(function() genv0.__brnFischUI:Destroy() end)
end
if genv0.__fischUI and type(genv0.__fischUI.Destroy) == "function" then
    pcall(function() genv0.__fischUI:Destroy() end)
end

local RAYFIELD_URL = "https://sirius.menu/rayfield"
local Rayfield = loadstring(game:HttpGet(RAYFIELD_URL))()
genv0.__brnFischUI = Rayfield
genv0.__fischUI = Rayfield

local STATE = STATE or {}
local running = true
local uiUnloaded = false
if STATE.onCleanup then STATE.onCleanup(function() running = false end) end
if type(genv0.__iwClean) == "function" then
    pcall(genv0.__iwClean, function()
        running = false
        uiUnloaded = true
        genv0.__fischGen = (genv0.__fischGen or 0) + 1
    end)
end

local function alive()
    if genv0.__fischGen ~= myGen then return false end
    if not running then return false end
    if STATE.alive then return STATE.alive() end
    return true
end

-- ================================================================= config
local ROD_STATE = {
    Equipped = 3, Casting = 4, Searching = 5, Luring = 6,
    PreReel = 7, Reeling = 8, CatchFinished = 9,
}

local cfg = {
    autoCast = false,
    autoShake = true,
    autoReel = true,
    castPower = 100,
    perfectCast = true,
    castDelay = 1.0,
    reelBarSize = 2.0,
    shakeRate = 0.1,
    enableUiNav = true,
    antiAfk = true,
    noNotifications = false,
}

-- ================================================================ services
local Net = ReplicatedStorage:WaitForChild("packages"):WaitForChild("Net")
local CastRF = Net:FindFirstChild("RF/FishingRod/Cast")

local ReelController
do
    local ok, m = pcall(function()
        return require(ReplicatedStorage.client.legacyControllers:WaitForChild("ReelController"))
    end)
    if ok then ReelController = m end
end

-- ================================================================= helpers
local function copyToClipboard(text)
    local g = getgenv and getgenv() or {}
    for _, name in ipairs({ "writeclipboard", "clipboard", "setclipboard", "toclipboard" }) do
        local v = g[name]
        if v == nil then v = rawget(_G, name) end
        if typeof(v) == "function" then
            if pcall(v, text) then return true end
        end
    end
    return false
end

local function notify(title, content, duration)
    if cfg.noNotifications then return end
    pcall(function()
        Rayfield:Notify({
            Title = title,
            Content = content,
            Duration = duration or 3,
            Image = 0,
        })
    end)
end

local function enableUiNavigation()
    if not cfg.enableUiNav then return end
    pcall(function() GuiService.AutoSelectGuiEnabled = true end)
end

-- =============================================================== discovery
local function getRod()
    local pc = workspace:FindFirstChild(LP.Name)
    if not pc then return nil end
    for _, m in ipairs(pc:GetChildren()) do
        if m:FindFirstChild("rodClient") and m:FindFirstChild("values") then
            return m
        end
    end
    return nil
end

local function rodState(rod)
    rod = rod or getRod()
    local v = rod and rod:FindFirstChild("values")
    local s = v and v:FindFirstChild("state")
    if s then
        local ok, val = pcall(function() return s.Value end)
        if ok then return val end
    end
    return nil
end

local function ensureRod()
    local rod = getRod()
    if rod then return rod end
    local chr = LP.Character
    local hum = chr and chr:FindFirstChildOfClass("Humanoid")
    local bp = LP:FindFirstChild("Backpack")
    if hum and bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and (t:FindFirstChild("rodClient", true) or t:FindFirstChild("values", true)) then
                pcall(function() hum:EquipTool(t) end)
                break
            end
        end
    end
    local t0 = os.clock()
    while alive() and os.clock() - t0 < 3 do
        rod = getRod()
        if rod then return rod end
        task.wait(0.15)
    end
    return getRod()
end

local function findShakeUI()
    for _, d in ipairs(PG:GetDescendants()) do
        if d.Name == "shakeui" then return d end
    end
    return nil
end

-- ================================================================= engine
local stats = { casts = 0, shakes = 0, reels = 0 }

local function doCast()
    if not CastRF then return false end
    local rod = ensureRod()
    if not rod then return false end
    if rodState(rod) ~= ROD_STATE.Equipped then return false end
    local ok, res = pcall(function()
        return CastRF:InvokeServer(math.clamp(cfg.castPower, 0, 100), cfg.perfectCast)
    end)
    if ok and res == true then
        stats.casts = stats.casts + 1
        return true
    end
    return false
end

local function waitCycleEnd(rod, limit)
    local t0 = os.clock()
    while alive() and cfg.autoCast and os.clock() - t0 < 3 do
        local st = rodState(rod)
        if st and st ~= ROD_STATE.Equipped then break end
        task.wait(0.1)
    end
    t0 = os.clock()
    while alive() and cfg.autoCast and os.clock() - t0 < (limit or 90) do
        local st = rodState(rod)
        if not st or st == ROD_STATE.Equipped then return true end
        task.wait(0.2)
    end
    return false
end

task.spawn(function()
    while alive() do
        if cfg.autoCast then
            local rod = ensureRod()
            if rod and rodState(rod) == ROD_STATE.Equipped then
                if doCast() then
                    waitCycleEnd(rod)
                    task.wait(cfg.castDelay)
                else
                    task.wait(0.4)
                end
            else
                task.wait(0.4)
            end
        else
            task.wait(0.3)
        end
    end
end)

local shakeuiAlive = findShakeUI() ~= nil
local lastPress = 0
do
    local conns = {}
    conns[#conns + 1] = PG.DescendantAdded:Connect(function(d)
        if d.Name == "shakeui" then shakeuiAlive = true end
    end)
    conns[#conns + 1] = PG.DescendantRemoving:Connect(function(d)
        if d.Name == "shakeui" then shakeuiAlive = false end
    end)
    genv0.__fischShakeConns = conns
end

local function pressReturn()
    pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Return, false, game) end)
    pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Return, false, game) end)
end

local function applyReelHack()
    if not cfg.autoReel or not ReelController then return end
    local ar = ReelController.ActiveReel
    if not ar then return end
    local BIG = cfg.reelBarSize
    pcall(function()
        ar.barSize = BIG
        ar.minBarSize = BIG
    end)
    local pb = ar.reel_playerbar
    if pb then
        pcall(function()
            local y = pb.Size.Y
            pb.Size = UDim2.new(BIG, 0, y.Scale, y.Offset)
        end)
    end
    stats.reels = stats.reels + 1
end

-- ============================================================ cleanup hook
genv0.__fischCleanup = function()
    if genv0.__fischGen ~= myGen then return end
    running = false
    uiUnloaded = true
    genv0.__fischGen = genv0.__fischGen + 1
    local conns = genv0.__fischShakeConns
    if conns then
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    end
    if Rayfield and type(Rayfield.Destroy) == "function" then
        pcall(function() Rayfield:Destroy() end)
    end
end

-- ==================================================================== GUI
local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Fisch Auto-Fishing",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = false,
        FolderName = "BrNHub",
        FileName = "FischConfig",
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
    Main = Window:CreateTab("Controls", 0),
}

-- mobile floating toggle (always visible)
if isPhone then
    pcall(function() game:GetService("CoreGui").BrNFischToggle:Destroy() end)
    local sg = Instance.new("ScreenGui")
    sg.Name = "BrNFischToggle"
    sg.ResetOnSpawn = false
    pcall(function() sg.Parent = game:GetService("CoreGui") end)
    if sg.Parent == nil then sg.Parent = PG end
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(40, 40)
    b.Position = UDim2.new(0.5, -20, 0.5, -260)
    b.Text = "F"
    b.TextSize = 18
    b.BackgroundColor3 = Color3.fromRGB(30, 32, 40)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Parent = sg
    local cc = Instance.new("UICorner")
    cc.CornerRadius = UDim.new(0, 8)
    cc.Parent = b
    local glow = Instance.new("UIStroke")
    glow.Thickness = 2
    glow.Color = Color3.fromRGB(0, 200, 255)
    glow.Transparency = 0.2
    glow.Parent = b
    task.spawn(function()
        while b.Parent do
            pcall(function()
                TweenService:Create(glow, TweenInfo.new(0.8), { Transparency = 0.7 }):Play()
                task.wait(0.85)
                TweenService:Create(glow, TweenInfo.new(0.8), { Transparency = 0.2 }):Play()
                task.wait(0.85)
            end)
        end
    end)
    local drag, ds, sp, moved = false, nil, nil, 0
    b.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            drag, ds, sp, moved = true, i.Position, b.Position, 0
        end
    end)
    b.InputEnded:Connect(function() drag = false end)
    UIS.InputChanged:Connect(function(i)
        if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
            local d = i.Position - ds
            moved = d.Magnitude
            b.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end)
    b.Activated:Connect(function()
        if moved < 12 then
            pcall(function()
                VIM:SendKeyEvent(true, Enum.KeyCode.RightShift, false, game)
                task.delay(0.05, function()
                    pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.RightShift, false, game) end)
                end)
            end)
        end
    end)
end

-- ---------------------------------------------------------------- Controls
Tabs.Main:CreateSection("Main Functions")

local Status = Tabs.Main:CreateParagraph({
    Title = "Status",
    Content = "Idle - equip a rod and turn on Auto-Cast...",
})
local Live = Tabs.Main:CreateParagraph({
    Title = "Live",
    Content = "state: - | rod: - | casts: 0 | shakes: 0 | reels: 0",
})

Tabs.Main:CreateToggle({
    Name = "Auto-Cast (AFK loop)",
    CurrentValue = false,
    Flag = "BrN_AutoCast",
    Callback = function(v)
        cfg.autoCast = v
        if v then enableUiNavigation() end
        notify("BrN Hub", v and "Auto-Cast enabled" or "Auto-Cast disabled", 2)
    end,
})

Tabs.Main:CreateToggle({
    Name = "Auto-Shake",
    CurrentValue = true,
    Flag = "BrN_AutoShake",
    Callback = function(v)
        cfg.autoShake = v
        if v then enableUiNavigation() end
        notify("BrN Hub", v and "Auto-Shake enabled" or "Auto-Shake disabled", 2)
    end,
})

Tabs.Main:CreateToggle({
    Name = "Auto-Reel (huge bar)",
    CurrentValue = true,
    Flag = "BrN_AutoReel",
    Callback = function(v)
        cfg.autoReel = v
        notify("BrN Hub", v and "Auto-Reel enabled" or "Auto-Reel disabled", 2)
    end,
})

Tabs.Main:CreateSection("Cast Settings")

Tabs.Main:CreateSlider({
    Name = "Cast power",
    Range = { 0, 100 },
    Increment = 1,
    Suffix = "%",
    CurrentValue = 100,
    Flag = "BrN_CastPower",
    Callback = function(v) cfg.castPower = v end,
})

Tabs.Main:CreateToggle({
    Name = "Perfect cast",
    CurrentValue = true,
    Flag = "BrN_PerfectCast",
    Callback = function(v) cfg.perfectCast = v end,
})

Tabs.Main:CreateSlider({
    Name = "Recast delay",
    Range = { 0, 5 },
    Increment = 0.1,
    Suffix = " s",
    CurrentValue = 1,
    Flag = "BrN_CastDelay",
    Callback = function(v) cfg.castDelay = v end,
})

Tabs.Main:CreateSection("Reel Settings")

Tabs.Main:CreateSlider({
    Name = "White bar size",
    Range = { 1, 4 },
    Increment = 0.1,
    Suffix = " x",
    CurrentValue = 2,
    Flag = "BrN_ReelBarSize",
    Callback = function(v) cfg.reelBarSize = v end,
})

Tabs.Main:CreateSection("Misc")

Tabs.Main:CreateToggle({
    Name = "Force UI Navigation",
    CurrentValue = true,
    Flag = "BrN_ForceUiNav",
    Callback = function(v)
        cfg.enableUiNav = v
        if v then enableUiNavigation() end
    end,
})

Tabs.Main:CreateToggle({
    Name = "Anti-AFK",
    CurrentValue = true,
    Flag = "BrN_AntiAfk",
    Callback = function(v) cfg.antiAfk = v end,
})

Tabs.Main:CreateToggle({
    Name = "Do not send notifications",
    CurrentValue = false,
    Flag = "BrN_NoNotifications",
    Callback = function(v) cfg.noNotifications = v end,
})

Tabs.Main:CreateButton({
    Name = "Hide menu",
    Callback = function()
        pcall(function()
            VIM:SendKeyEvent(true, Enum.KeyCode.RightShift, false, game)
            task.delay(0.05, function()
                pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.RightShift, false, game) end)
            end)
        end)
    end,
})

-- ------------------------------------------------------------------- Info
Tabs.Info:CreateSection("About")
Tabs.Info:CreateParagraph({
    Title = "BrN Hub - Fisch Auto-Fishing",
    Content = "Auto-cast, auto-shake and auto-reel for Fisch\nBrN Hub\n\n"
        .. "- Auto-Cast: calls RF/FishingRod/Cast(100, true) - guaranteed perfect cast,\n"
        .. "  only while the rod is idle (RodState Equipped), recasts after every catch\n"
        .. "- Auto-Shake: drives the real Return key through the lure-shake minigame\n"
        .. "  (the game's own func_2), self-throttled to the legit ~4 shakes/s\n"
        .. "- Auto-Reel: stretches the white player bar over the whole track every\n"
        .. "  frame, so the catch minigame can never fail and self-completes\n"
        .. "- Force UI Navigation so the shake button is selectable on any account\n"
        .. "- Anti-AFK built in\n\n"
        .. "Equip a rod, then turn on Auto-Cast. Press RightShift to open / close.",
})

Tabs.Info:CreateButton({
    Name = "Our Discord Server",
    Callback = function()
        local copied = copyToClipboard("https://discord.gg/GgshjzxxFS")
        notify("BrN Hub", copied and "Discord link copied" or "No clipboard API on this executor", 2)
    end,
})

-- =========================================================== status thread
local STATE_NAMES = {
    [0] = "Destroyed", [1] = "Unequipped", [2] = "Equipping", [3] = "Equipped",
    [4] = "Casting", [5] = "Searching", [6] = "Luring", [7] = "PreReel",
    [8] = "Reeling", [9] = "CatchFinished",
}

task.spawn(function()
    while true do
        task.wait(0.5)
        if not alive() then break end
        if uiUnloaded then break end

        local rod = getRod()
        local st = rodState(rod)
        local stTxt = st and (STATE_NAMES[st] or tostring(st)) or "-"
        local reelActive = ReelController and ReelController.ActiveReel ~= nil

        local head
        if cfg.autoCast then
            head = reelActive and "REELING (auto)" or (stTxt .. (st == ROD_STATE.Equipped and " - casting..." or ""))
        else
            head = "Auto-Cast OFF"
        end

        pcall(function()
            Status:Set({
                Title = "Status",
                Content = string.format("%s  |  shake: %s  |  reel: %s  |  rod: %s",
                    head,
                    cfg.autoShake and (shakeuiAlive and "ACTIVE" or "ready") or "off",
                    cfg.autoReel and (reelActive and "ACTIVE" or "ready") or "off",
                    rod and rod.Name or "none"),
            })
        end)

        pcall(function()
            Live:Set({
                Title = "Live",
                Content = string.format(
                    "state: %s  |  casts: %d  |  shakes: %d  |  reel-frames: %d\nauto-cast: %s  |  power: %d  |  perfect: %s  |  bar: %.1fx",
                    stTxt, stats.casts, stats.shakes, stats.reels,
                    cfg.autoCast and "ON" or "OFF", cfg.castPower,
                    cfg.perfectCast and "yes" or "no", cfg.reelBarSize),
            })
        end)
    end
end)

-- =============================================================== main loop
local lastAfk = os.clock()

RunService.Heartbeat:Connect(function()
    if not alive() then return end

    if cfg.autoShake and shakeuiAlive then
        local now = os.clock()
        if now - lastPress >= cfg.shakeRate then
            lastPress = now
            enableUiNavigation()
            pressReturn()
            stats.shakes = stats.shakes + 1
        end
    end

    pcall(applyReelHack)

    if cfg.antiAfk and os.clock() - lastAfk >= 10 then
        lastAfk = os.clock()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end
end)

RunService.RenderStepped:Connect(function()
    if not alive() then return end
    pcall(applyReelHack)
end)

if LP.Idled then
    pcall(function()
        genv0.__fischIdled = LP.Idled:Connect(function()
            if not alive() or not cfg.antiAfk then return end
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
            end)
        end)
    end)
end

enableUiNavigation()
notify("BrN Hub", "Loaded. Equip a rod and turn on Auto-Cast. Toggle with RightShift.", 4)
print("[BrN Hub] loaded (Rayfield)")
