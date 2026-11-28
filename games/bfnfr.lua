-- BFNFR Auto-Play
-- BrN Hub (Rayfield UI)
-- Presses the REAL lane keys through VirtualInputManager
-- so the game's own KeyPress -> NoteInput runs: arrow/skin animation, character
-- animation, combo, sound and the remote, exactly like a human press.
-- Works with the player's own keybinds.
--
-- Timing model (read from the game's own songPlay/NoteInput):
--   the game judges INSTANTLY, client-side, off the note's current Y.Scale:
--   |off|<=16.5ms PERFECT, <=43.5 SICK, <=76.5 GOOD, <=106.5 OK, <=130.5 BAD,
--   where off = 2000*|Y.Scale|/(11*NoteSpeed) - exactly our curMs.
--   So we aim the keypress at curMs == target (4.5ms for Always Perfect) and
--   pick the frame whose offset lands closest to it. No adaptive "input lead":
--   the game judges off the exact note position we read, so any learned lead
--   only ever drifted and pushed Perfect notes into Sick.

local plr = game.Players.LocalPlayer
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local VIM = game:GetService("VirtualInputManager")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local mf = plr.PlayerGui:WaitForChild("Main"):WaitForChild("MatchFrame")
local DataF = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DataF")

local genv0 = getgenv()
if genv0.__brnBfnfrUI and type(genv0.__brnBfnfrUI.Destroy) == "function" then
    pcall(function() genv0.__brnBfnfrUI:Destroy() end)
end

local RAYFIELD_URL = "https://sirius.menu/rayfield"
local Rayfield = loadstring(game:HttpGet(RAYFIELD_URL))()
genv0.__brnBfnfrUI = Rayfield

local isPhone = UIS.TouchEnabled and not UIS.KeyboardEnabled
local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "BFNFR Auto-Play",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = false,
        FolderName = "BrNHub",
        FileName = "BFNFRConfig",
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

-- mobile floating toggle
if isPhone then
    pcall(function() game:GetService("CoreGui").BrNBFNFRtoggle:Destroy() end)
    local sg = Instance.new("ScreenGui")
    sg.Name = "BrNBFNFRtoggle"
    sg.ResetOnSpawn = false
    pcall(function() sg.Parent = game:GetService("CoreGui") end)
    if sg.Parent == nil then sg.Parent = plr.PlayerGui end
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(40, 40)
    b.Position = UDim2.new(0.5, -20, 0.5, -260)
    b.Text = "B"
    b.TextSize = 18
    b.BackgroundColor3 = Color3.fromRGB(30, 32, 40)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Parent = sg
    local cc = Instance.new("UICorner")
    cc.CornerRadius = UDim.new(0, 8)
    cc.Parent = b
    local glow = Instance.new("UIStroke")
    glow.Thickness = 2
    glow.Color = Color3.fromRGB(0, 220, 255)
    glow.Transparency = 0.2
    glow.Parent = b
    task.spawn(function()
        local ts = game:GetService("TweenService")
        while b.Parent do
            pcall(function()
                ts:Create(glow, TweenInfo.new(0.8), { Transparency = 0.7 }):Play()
                task.wait(0.85)
                ts:Create(glow, TweenInfo.new(0.8), { Transparency = 0.2 }):Play()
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

-- engine state
local enabled = false
local antiAfk = true
local mySide: number? = nil
-- 0 = auto (assigned by game), 1 = P1, 2 = P2 (manual override)
local selectedSide = 0
local speed = 1
local dir = -1
local laneKeys: { [number]: Enum.KeyCode } = {}
local speedLock = false
local tracked = setmetatable({}, { __mode = "k" })
local held = {}
local lastJump = 0
local hits = 0
local uiUnloaded = false

local noNotifications = false

local DEFAULT_KEYS = { "D", "F", "J", "K", "Left", "Down", "Up", "Right" }

local PERFECT_CENTER = 11
local SICK_CENTER = 31
-- Mix: random Perfect share in range 56-64% (rerolled every song)
local MIX_PERFECT_MIN = 56
local MIX_PERFECT_MAX = 64
local perfectMode = "mix"
local perfectChance = MIX_PERFECT_MIN + math.random() * (MIX_PERFECT_MAX - MIX_PERFECT_MIN)

local function rollMixChance()
    perfectChance = MIX_PERFECT_MIN + math.random() * (MIX_PERFECT_MAX - MIX_PERFECT_MIN)
end

-- === Humanizer / Accuracy ===
local HIT_WINDOW = 130.5
local ACC_ALWAYS = 99.88
local ACC_NEVER_MIN = 91.14
local ACC_NEVER_MAX = 96.32
local HUMAN_JITTER = 3.5
local accTarget: number? = nil
local aimTarget = PERFECT_CENTER
local accBaseAcc, accBaseW = nil, nil
local lastRunAcc: number? = nil
local msIndicOn = false

local function aimForAccuracy(pct: number): number
    local a = math.clamp(pct, 0, 100) / 100
    return HIT_WINDOW * math.sqrt(math.max(0, 1 - a))
end

local function extractOption(v, fallback)
    if type(v) == "table" then
        return v[1] or fallback
    end
    return v or fallback
end

pcall(function() delfile("iwakewar_bfnfr_inputlead.txt") end)
pcall(function() delfile("iwakewar_bfnfr_lead_v3.txt") end)

local function clampNum(v: number, a: number, b: number): number
    if v < a then return a elseif v > b then return b end
    return v
end

local function copyToClipboard(text: string): boolean
    local funcs = { setclipboard, toclipboard }
    local genv = getgenv and getgenv() or {}
    for _, name in ipairs({ "writeclipboard", "clipboard", "setclipboard", "toclipboard" }) do
        local v = genv[name]
        if v == nil then
            v = rawget(_G, name)
        end
        if typeof(v) == "function" then
            funcs[#funcs + 1] = v
        end
    end
    for _, fn in ipairs(funcs) do
        if typeof(fn) == "function" then
            local ok = pcall(fn, text)
            if ok then return true end
        end
    end
    return false
end

local function fetchSettings(): boolean
    local ok, res = pcall(function()
        return DataF:InvokeServer("Get")
    end)
    if not ok or not res or not res[1] then return false end
    local st = res[1]
    speed = clampNum(st.NoteSpeed or 1, 0.8, 5)
    dir = st.Direction or -1
    laneKeys = {}
    for i = 1, 4 do
        local name = st.Inputs and st.Inputs[i] or DEFAULT_KEYS[i]
        local kc = Enum.KeyCode[name]
        if kc then laneKeys[i] = kc end
    end
    return true
end

local function gameSide(): number?
    local file = plr:FindFirstChild("File")
    local cp = file and file:FindFirstChild("CurrentPlayer")
    local v = cp and cp.Value
    if v and v:IsA("ObjectValue") and v.Value == plr then
        if v.Name == "Player1" then return 1 end
        if v.Name == "Player2" then return 2 end
    end
    return nil
end

local function resolveSide(): number?
    if selectedSide == 1 or selectedSide == 2 then return selectedSide end
    return gameSide()
end

local function applyHumanizerMode()
    if perfectChance >= 100 then
        accTarget = ACC_ALWAYS
        aimTarget = aimForAccuracy(ACC_ALWAYS)
    elseif perfectChance <= 0 then
        if not accTarget or accTarget < ACC_NEVER_MIN or accTarget > ACC_NEVER_MAX then
            accTarget = ACC_NEVER_MIN + math.random() * (ACC_NEVER_MAX - ACC_NEVER_MIN)
        end
        aimTarget = math.max(aimForAccuracy(accTarget), 20)
    else
        accTarget = nil
        aimTarget = PERFECT_CENTER
    end
end

local function beginHumanizer()
    accBaseAcc = plr:GetAttribute("Acc")
    accBaseW = plr:GetAttribute("AccWeight")
    lastRunAcc = nil
    if perfectMode == "mix" then rollMixChance() end
    applyHumanizerMode()
end

local function enableMsIndic(): boolean
    if type(getsenv) ~= "function" then return false end
    local main = plr.PlayerGui:FindFirstChild("Main")
    local fnf = main and main:FindFirstChild("FNFMain")
    if not fnf then return false end
    local ok, env = pcall(getsenv, fnf)
    if not ok or type(env) ~= "table" then return false end
    local okG, g = pcall(function() return env._G end)
    if not okG or type(g) ~= "table" then return false end
    local settings = g.Settings
    if type(settings) ~= "table" then return false end
    local hl = settings.HitLate
    if type(hl) ~= "table" then return false end
    if hl.Value ~= true then hl.Value = true end
    msIndicOn = true
    pcall(function()
        local btn = main.MainFrame.Menu.Settings.ScrollGameplay.Gameplay.HitLate.Button
        if btn.Text ~= "On" then btn.Text = "On" end
    end)
    return true
end

local function pickTarget(): number
    if accTarget then
        local t = aimTarget + (math.random() * 2 - 1) * HUMAN_JITTER
        if perfectChance <= 0 then t = math.max(t, 19) end
        return clampNum(t, 0, 120)
    end
    if perfectChance <= 0 then
        return SICK_CENTER
    end
    if perfectChance >= 100 then
        return PERFECT_CENTER
    end
    if math.random() <= perfectChance / 100 then
        return PERFECT_CENTER
    end
    return SICK_CENTER
end

local function offsetMs(note: Instance): number
    return math.abs(note.Position.Y.Scale) / (11 * speed) * 2000
end

local TAP_HOLD_MIN = 0.0054
local TAP_HOLD_MAX = 0.0137

local function randomHoldDuration(): number
    return TAP_HOLD_MIN + math.random() * (TAP_HOLD_MAX - TAP_HOLD_MIN)
end

local function pressKey(lane: number)
    local kc = laneKeys[lane]
    if kc then
        VIM:SendKeyEvent(true, kc, false, game)
    end
end

local function releaseKey(lane: number)
    local kc = laneKeys[lane]
    if kc then
        VIM:SendKeyEvent(false, kc, false, game)
    end
end

local function releaseAll()
    for lane in pairs(held) do
        held[lane] = nil
        releaseKey(lane)
    end
end

local function findHoldInHitbox(ar: Instance, noteName: string): Instance?
    local Hold = ar:FindFirstChild("Hold")
    local hb = Hold and Hold:FindFirstChild("Hitbox")
    return hb and hb:FindFirstChild("Hold_" .. noteName) or nil
end

local function findHoldFrame(ar: Instance, noteName: string): Instance?
    local Notes = ar:FindFirstChild("Notes")
    if Notes then
        local f = Notes:FindFirstChild("Hold_" .. noteName)
        if f then return f end
    end
    local Hold = ar:FindFirstChild("Hold")
    local hb = Hold and Hold:FindFirstChild("Hitbox")
    if hb then
        local f = hb:FindFirstChild("Hold_" .. noteName)
        if f then return f end
    end
    return nil
end

local function startHold(lane: number, noteName: string, ks: Instance)
    if held[lane] then return end
    held[lane] = true
    task.spawn(function()
        local guard = os.clock() + 120
        while held[lane] do
            local ar = ks:FindFirstChild("Arrow" .. lane)
            local frame = ar and findHoldFrame(ar, noteName)
            if not frame or not frame.Parent then break end
            local v6 = math.abs(frame.Size.Y.Scale)
            local v7 = frame.Position.Y.Scale * dir
            if v6 + v7 <= 1.5 or os.clock() > guard then break end
            RunService.Heartbeat:Wait()
        end
        if held[lane] then
            held[lane] = nil
            releaseKey(lane)
        end
    end)
end

local function pressNote(lane: number, note: Instance, ar: Instance, ks: Instance, st: table)
    if st.fired then return end
    st.fired = true

    task.spawn(function()
        local sweetSpot = clampNum(st.target, 0, 150)
        local dt = 1 / 60
        local prev = nil
        while true do
            if not note.Parent then return end
            local cur = offsetMs(note)
            if cur > 400 then return end
            if cur <= sweetSpot or (cur - sweetSpot) <= 1000 * dt * 0.5 then break end
            if prev and cur > prev + 2 then
                if cur > 130.5 then return end
                break
            end
            prev = cur
            local ok, newDt = pcall(function() return RunService.Heartbeat:Wait() end)
            dt = (ok and tonumber(newDt)) or (1 / 60)
            if not dt or dt <= 0 or dt > 0.2 then dt = 1 / 60 end
        end

        local isHold = note:GetAttribute("HoldHead") == true
        local pressSeq = 0
        local function doPress()
            pressKey(lane)
            pressSeq = pressSeq + 1
            if not isHold then
                local seq = pressSeq
                task.delay(randomHoldDuration(), function()
                    if seq ~= pressSeq then return end
                    if held[lane] then return end
                    releaseKey(lane)
                end)
            end
        end

        local function verify(attempt: number)
            task.spawn(function()
                local confirmed = false
                for _ = 1, 4 do
                    RunService.Heartbeat:Wait()
                    if not note.Parent then
                        confirmed = true
                        break
                    end
                end

                if confirmed then
                    hits = hits + 1
                    if findHoldInHitbox(ar, note.Name) then
                        startHold(lane, note.Name, ks)
                    else
                        releaseKey(lane)
                    end
                    return
                end

                releaseKey(lane)
                local off = offsetMs(note)
                if attempt < 2 and off <= 110 then
                    local waitMore = math.clamp((off - st.target) / 1000, 0, 0.1)
                    if waitMore > 0 then task.wait(waitMore) end
                    RunService.Heartbeat:Wait()
                    if not note.Parent then return end
                    doPress()
                    verify(attempt + 1)
                    return
                end

                RunService.Heartbeat:Wait()
                if not held[lane] then releaseKey(lane) end
            end)
        end

        doPress()
        verify(0)
    end)
end

local function resetRun()
    releaseAll()
    mySide = nil
    speedLock = false
    tracked = setmetatable({}, { __mode = "k" })
    accTarget = nil
    accBaseAcc, accBaseW = nil, nil
    lastRunAcc = nil
end

local function rerollTargets()
    for note, st in pairs(tracked) do
        if not st.fired then
            st.target = pickTarget()
        end
    end
end

local function notify(title: string, content: string, duration: number)
    if noNotifications then return end
    Rayfield:Notify({
        Title = title,
        Content = content,
        Duration = duration,
        Image = 0,
    })
end

-- GUI elements
Tabs.Main:CreateSection("Main Functions")

local Status = Tabs.Main:CreateParagraph({
    Title = "Status",
    Content = "Idle - waiting for a track...",
})
local Live = Tabs.Main:CreateParagraph({
    Title = "Live",
    Content = "state: OFF | side: - | speed: - | hits: 0",
})

local sideDrop = Tabs.Main:CreateDropdown({
    Name = "My side",
    Options = { "Auto (game)", "Left (P1)", "Right (P2)" },
    CurrentOption = { "Auto (game)" },
    MultipleOptions = false,
    Flag = "BrN_MySide",
    Callback = function(value)
        local chosen = extractOption(value, "Auto (game)")
        if chosen == "Left (P1)" then
            selectedSide = 1
        elseif chosen == "Right (P2)" then
            selectedSide = 2
        else
            selectedSide = 0
        end
        if mySide then
            local target = resolveSide()
            if target and target ~= mySide then
                resetRun()
            end
        end
    end,
})

local enabledTog = Tabs.Main:CreateToggle({
    Name = "Auto-Play",
    CurrentValue = false,
    Flag = "BrN_AutoPlay",
    Callback = function(state)
        enabled = state
        if not enabled then
            resetRun()
        end
        notify("BrN Hub", enabled and "Auto-Play enabled" or "Auto-Play disabled", 2)
    end,
})

Tabs.Main:CreateSection("Humanizer")

local perfectDrop = Tabs.Main:CreateDropdown({
    Name = "Perfect mode",
    Options = {
        "Never Perfect",
        "Mix (56-64% Perfect)",
        "Always Perfect",
    },
    CurrentOption = { "Mix (56-64% Perfect)" },
    MultipleOptions = false,
    Flag = "BrN_PerfectMode",
    Callback = function(value)
        local chosen = extractOption(value, "Mix (56-64% Perfect)")
        if chosen == "Never Perfect" then
            perfectMode = "never"
            perfectChance = 0
        elseif chosen == "Always Perfect" then
            perfectMode = "always"
            perfectChance = 100
        else
            perfectMode = "mix"
            rollMixChance()
        end
        applyHumanizerMode()
        rerollTargets()
    end,
})

Tabs.Main:CreateSection("Misc")

local antiAfkTog = Tabs.Main:CreateToggle({
    Name = "Anti-AFK",
    CurrentValue = true,
    Flag = "BrN_AntiAfk",
    Callback = function(state)
        antiAfk = state
    end,
})

local noNotifTog2 = Tabs.Main:CreateToggle({
    Name = "Do not send notifications",
    CurrentValue = false,
    Flag = "BrN_NoNotif",
    Callback = function(state)
        noNotifications = state
    end,
})

local togKey2 = Tabs.Main:CreateKeybind({
    Name = "Toggle keybind",
    CurrentKeybind = "H",
    HoldToInteract = false,
    Flag = "BrN_ToggleKey",
    Callback = function()
        enabled = not enabled
        pcall(function() enabledTog:Set(enabled) end)
        if not enabled then
            resetRun()
        end
        notify("BrN Hub", enabled and "Auto-Play enabled" or "Auto-Play disabled", 2)
    end,
})

local bfnfrInfo = Tabs.Info:CreateParagraph({
    Title = "BrN Hub - BFNFR Auto-Play",
    Content = "Auto player for Basically FNF: Remix\nBrN Hub\n\n- Plays your lane with your own keybinds\n- Full Hit/Release animations (real key events)\n- Holds pressed and released correctly\n- Accuracy modes: Never ~91-96%, Mix 56-64%, Always ~99.88%\n- Side: auto from the game (File.CurrentPlayer) + manual override\n- msIndic auto-enabled, no timing drift\n- Anti-AFK built in\n\nPress RightShift to open / close the menu.",
})

local discordBtn = Tabs.Info:CreateButton({
    Name = "Our Discord Server",
    Callback = function()
        local copied = copyToClipboard("https://discord.gg/GgshjzxxFS")
        notify("BrN Hub", copied and "Discord link copied" or "No clipboard API on this executor", 2)
    end,
})

-- live status refresh
task.spawn(function()
    while true do
        task.wait(1)
        if uiUnloaded then break end
        local inTrack = mf.Visible
        local state = enabled and (inTrack and "IN TRACK" or "ON - waiting for a track...") or "OFF"
        pcall(function()
            Status:Set({
                Title = "Status",
                Content = state .. (inTrack and ("  |  side: P" .. (mySide or "-")) or ""),
            })
        end)
        local stxt = enabled and "ON" or "OFF"
        local side = mySide and tostring(mySide) or "-"
        local jf = mf:FindFirstChild("JudgmentsFrame")
        local counts = {}
        if jf then
            local function grab(name)
                local f = jf:FindFirstChild(name)
                if not f then return "0" end
                if f:IsA("TextLabel") then return f.Text end
                local lb = f:FindFirstChildOfClass("TextLabel")
                return lb and lb.Text or "0"
            end
            counts.Perfect = grab("Perfect")
            counts.Sick = grab("Sick")
            counts.Good = grab("Good")
            counts.Bad = grab("Bad")
        end

        if enabled and inTrack then
            enableMsIndic()
            local a = plr:GetAttribute("Acc")
            local w = plr:GetAttribute("AccWeight")
            if a and w and accBaseAcc and accBaseW then
                if w < accBaseW or a < accBaseAcc then
                    accBaseAcc, accBaseW = a, w
                    lastRunAcc = nil
                else
                    local dw = w - accBaseW
                    if dw >= 6 then
                        local runAcc = (a - accBaseAcc) / dw * 100
                        lastRunAcc = runAcc
                        if accTarget then
                            local err = runAcc - accTarget
                            local gain = (math.abs(err) > 1) and 1.5 or 0.4
                            local delta = clampNum(err * gain, -8, 8)
                            local oldAim = aimTarget
                            aimTarget = clampNum(aimTarget + delta, 0, 60)
                            if perfectChance <= 0 then aimTarget = math.max(aimTarget, 18) end
                            if math.abs(aimTarget - oldAim) >= 1 then rerollTargets() end
                        end
                    end
                end
            end
        end

        local accStr = "-"
        if lastRunAcc then
            accStr = string.format("%.2f%%", lastRunAcc)
            if accTarget then accStr = accStr .. string.format(" (target %.2f%%)", accTarget) end
        elseif accTarget then
            accStr = string.format("target %.2f%%", accTarget)
        end

        pcall(function()
            Live:Set({
                Title = "Live",
                Content = string.format(
                    "state: %s  |  side: P%s  |  speed: %.2f"
                        .. "  |  acc: %s  |  P %s / S %s / G %s / B %s  |  hits: %d",
                    stxt, side, speed, accStr,
                    counts.Perfect or "-", counts.Sick or "-", counts.Good or "-", counts.Bad or "-", hits
                ),
            })
        end)
        if enabled and inTrack and tick() % 2 < 1 then
            print(string.format(
                "BFNFR-counts | Perfect=%s Sick=%s Good=%s Bad=%s hits=%d acc=%s aim=%.1fms speed=%.2f",
                counts.Perfect, counts.Sick, counts.Good, counts.Bad, hits, accStr, aimTarget, speed
            ))
        end
    end
end)

-- core loop
RunService.Heartbeat:Connect(function()
    if not enabled then
        if mySide ~= nil then resetRun() end
        return
    end
    if not mf.Visible then
        if mySide ~= nil then resetRun() end
        return
    end
    if not speedLock then
        if fetchSettings() then
            speedLock = true
        end
    end
    if not mySide then
        local resolved = resolveSide()
        if not resolved then return end
        mySide = resolved
        enableMsIndic()
        beginHumanizer()
        notify("BrN Hub", "Side: P" .. resolved
            .. (selectedSide == 0 and " (auto: File.CurrentPlayer)" or " (manual)")
            .. " / speed " .. speed, 3)
    elseif selectedSide == 0 then
        local assigned = gameSide()
        if assigned and assigned ~= mySide then
            resetRun()
            return
        end
    end
    if antiAfk then
        local now = os.clock()
        if now - lastJump >= 10 then
            lastJump = now
            local ch = plr.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                hum.Jump = true
            end
        end
    end
    local sideNum = mySide :: number
    local ks = mf:FindFirstChild("KeySync" .. sideNum)
    if not ks then return end
    for lane = 1, 4 do
        if not laneKeys[lane] then continue end
        if held[lane] then continue end
        local ar = ks:FindFirstChild("Arrow" .. lane)
        if not ar then continue end
        local Notes = ar:FindFirstChild("Notes")
        if not Notes then continue end
        for _, note in ipairs(Notes:GetChildren()) do
            if note:IsA("ImageLabel") and note:GetAttribute("HoldHead") == true then
                local t = note:GetAttribute("T")
                if t == nil then continue end
                local st = tracked[note]
                if not st then
                    st = { target = pickTarget(), lastSign = nil, fired = false }
                    tracked[note] = st
                end
                local scale = note.Position.Y.Scale
                if math.abs(scale) > 11 * speed + 1 then
                    st.lastSign = nil
                end
                local s = scale
                local crossing = false
                if st.lastSign then
                    if s < 0 and st.lastSign >= 0 then crossing = true end
                    if s > 0 and st.lastSign <= 0 then crossing = true end
                end
                st.lastSign = s
                if not st.fired then
                    local curMs = offsetMs(note)
                    if curMs <= st.target + 30 or crossing then
                        pressNote(lane, note, ar, ks, st)
                    end
                end
            end
        end
    end
end)

notify("BrN Hub", "Loaded. Toggle with RightShift.", 4)

-- live note scroll-rate measurement: derive the game's real NoteSpeed
local speedMeas = nil
RunService.Heartbeat:Connect(function()
    if not enabled or not mf.Visible or not mySide then
        speedMeas = nil
        return
    end
    local ks = mf:FindFirstChild("KeySync" .. mySide)
    if not ks then speedMeas = nil return end
    local best = nil
    for lane = 1, 4 do
        local ar = ks:FindFirstChild("Arrow" .. lane)
        local Notes = ar and ar:FindFirstChild("Notes")
        if Notes then
            for _, n in ipairs(Notes:GetChildren()) do
                if n:IsA("ImageLabel") and n:GetAttribute("HoldHead") == true then
                    local y = math.abs(n.Position.Y.Scale)
                    if y >= 3 and y <= 60 then
                        if not best or y < best.y then
                            best = { n = n, y = y }
                        end
                    end
                end
            end
        end
    end
    if not best then speedMeas = nil return end
    local now = os.clock()
    if speedMeas and speedMeas.n == best.n then
        local dt = now - speedMeas.t
        if dt >= 0.008 then
            local rate = (speedMeas.y - best.y) / dt
            if rate > 0.3 and rate < 40 then
                local s = math.clamp(2 * rate / 11, 0.8, 5)
                speed = speed + (s - speed) * 0.3
            end
        end
    end
    speedMeas = { n = best.n, t = now, y = best.y }
end)
