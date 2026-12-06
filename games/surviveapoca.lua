-- BrN Hub — Survive in the Doomsday
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Survive The Apocalipse",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_DoomsdaySurvival",
        FileName = "Config"
    }
})

local get = cloneref or function(x)
    return x
end

local Players = get(game:GetService("Players"))
local RunService = get(game:GetService("RunService"))
local Workspace = get(game:GetService("Workspace"))
local ReplicatedStorage = get(game:GetService("ReplicatedStorage"))
local UserInputService = get(game:GetService("UserInputService"))
local player = Players.LocalPlayer

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3.5,
        Image = 0
    })
end

-- =====================================================================
-- 1. ESP MODULE (ENEMIES & DROPPED ITEMS)
-- =====================================================================
local function initESP()
    local st = {
        enemyOn = false,
        itemOn = false,
        hb = nil
    }

    local function getHRP()
        local c = player.Character
        if not c then
            return nil
        end
        return c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("Head")
    end

    local function addESP(model, name, isEnemy)
        if model:FindFirstChild("ESPHighlight") then
            return
        end

        local color = isEnemy and Color3.fromRGB(255, 0, 0) or Color3.fromRGB(0, 255, 0)

        local hl = Instance.new("Highlight")
        hl.Name = "ESPHighlight"
        hl.FillColor = color
        hl.OutlineColor = color
        hl.FillTransparency = 0.5
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Adornee = model
        hl.Parent = model

        local ad = model:FindFirstChild("Head")
            or model:FindFirstChild("HumanoidRootPart")
            or model:FindFirstChildWhichIsA("BasePart")

        local bg = Instance.new("BillboardGui")
        bg.Name = "ESPBillboard"
        bg.Size = UDim2.new(0, 200, 0, 50)
        bg.StudsOffset = Vector3.new(0, 3, 0)
        bg.AlwaysOnTop = true
        bg.MaxDistance = 1000
        bg.Adornee = ad or model
        bg.Parent = model

        local nl = Instance.new("TextLabel")
        nl.Name = "ESPName"
        nl.Size = UDim2.new(1, 0, 0.5, 0)
        nl.BackgroundTransparency = 1
        nl.TextColor3 = color
        nl.TextStrokeTransparency = 0.5
        nl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        nl.Font = Enum.Font.GothamBold
        nl.TextSize = 14
        nl.Text = name
        nl.Parent = bg

        local dl = Instance.new("TextLabel")
        dl.Name = "ESPDistance"
        dl.Size = UDim2.new(1, 0, 0.5, 0)
        dl.Position = UDim2.new(0, 0, 0.5, 0)
        dl.BackgroundTransparency = 1
        dl.TextColor3 = color
        dl.TextStrokeTransparency = 0.5
        dl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        dl.Font = Enum.Font.GothamBold
        dl.TextSize = 12
        dl.Text = "[0m]"
        dl.Parent = bg
    end

    local function removeESP(model)
        local h = model:FindFirstChild("ESPHighlight")
        if h then
            h:Destroy()
        end
        local b = model:FindFirstChild("ESPBillboard")
        if b then
            b:Destroy()
        end
    end

    local function isEnemy(model)
        if model == player.Character then
            return false
        end
        if model.Name == "Zombie" or model.Name == "Crawler" then
            return true
        end
        if model:FindFirstChild("MobAI") then
            return true
        end
        return false
    end

    local function update()
        local hrp = getHRP()
        if not hrp then
            return
        end
        local pos = hrp.Position

        if st.enemyOn then
            local chars = Workspace:FindFirstChild("Characters")
            if chars then
                for _, m in ipairs(chars:GetChildren()) do
                    if m:IsA("Model") and isEnemy(m) then
                        if not m:FindFirstChild("ESPHighlight") then
                            addESP(m, m.Name, true)
                        end
                        local bg = m:FindFirstChild("ESPBillboard")
                        if bg then
                            local part = m:FindFirstChild("Head")
                                or m:FindFirstChild("HumanoidRootPart")
                                or m:FindFirstChildWhichIsA("BasePart")
                            if part then
                                local d = (pos - part.Position).Magnitude
                                local dl = bg:FindFirstChild("ESPDistance")
                                if dl then
                                    dl.Text = "[" .. tostring(math.floor(d)) .. "m]"
                                end
                            end
                        end
                    end
                end
            end
        end

        if st.itemOn then
            local items = Workspace:FindFirstChild("DroppedItems")
            if items then
                for _, m in ipairs(items:GetChildren()) do
                    if m:IsA("Model") then
                        if not m:FindFirstChild("ESPHighlight") then
                            addESP(m, m.Name, false)
                        end
                        local bg = m:FindFirstChild("ESPBillboard")
                        if bg then
                            local part = m:FindFirstChildWhichIsA("BasePart")
                            if part then
                                local d = (pos - part.Position).Magnitude
                                local dl = bg:FindFirstChild("ESPDistance")
                                if dl then
                                    dl.Text = "[" .. tostring(math.floor(d)) .. "m]"
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local function cleanEnemy()
        local chars = Workspace:FindFirstChild("Characters")
        if not chars then
            return
        end
        for _, m in ipairs(chars:GetChildren()) do
            if m:IsA("Model") and m:FindFirstChild("ESPHighlight") then
                removeESP(m)
            end
        end
    end

    local function cleanItem()
        local items = Workspace:FindFirstChild("DroppedItems")
        if not items then
            return
        end
        for _, m in ipairs(items:GetChildren()) do
            if m:IsA("Model") and m:FindFirstChild("ESPHighlight") then
                removeESP(m)
            end
        end
    end

    local function start()
        if st.hb then
            return
        end
        st.hb = RunService.Heartbeat:Connect(function()
            if not st.enemyOn and not st.itemOn then
                return
            end
            update()
        end)
    end

    local function stop()
        if st.hb then
            st.hb:Disconnect()
            st.hb = nil
        end
        cleanEnemy()
        cleanItem()
    end

    return {
        setEnemy = function(v)
            st.enemyOn = v
            if v then
                start()
            else
                cleanEnemy()
            end
            if not v and not st.itemOn then
                stop()
            end
        end,
        setItem = function(v)
            st.itemOn = v
            if v then
                start()
            else
                cleanItem()
            end
            if not v and not st.enemyOn then
                stop()
            end
        end,
        stop = stop
    }
end

local esp = initESP()

-- =====================================================================
-- 2. KILL AURA MODULE
-- =====================================================================
local function initKillAura()
    local st = {
        enabled = false,
        range = 50,
        interval = 0.05,
        conn = nil,
        last = 0
    }

    local function getRem()
        local ch = player.Character
        if not ch then
            return nil, nil, nil
        end
        local hit, swing, auto = nil, nil, nil
        for _, c in ipairs(ch:GetChildren()) do
            if c:IsA("Tool") then
                if not hit then
                    local h = c:FindFirstChild("HitTargets")
                    if h and h:IsA("RemoteEvent") then
                        hit = h
                    end
                end
                if not swing then
                    local s = c:FindFirstChild("Swing")
                    if s and s:IsA("RemoteEvent") then
                        swing = s
                    end
                end
            end
        end
        local at = ch:FindFirstChild("AutoTargetClient")
        if at then
            auto = at:FindFirstChild("UpdateNearbyTargets")
        end
        return hit, swing, auto
    end

    local function upd()
        local ch = player.Character
        if not ch then
            return
        end
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        if not hrp then
            return
        end
        local pos = hrp.Position
        local chars = Workspace:FindFirstChild("Characters")
        if not chars then
            return
        end

        local targets = {}
        for _, m in ipairs(chars:GetChildren()) do
            if m:IsA("Model") and m ~= ch then
                local isE = (m.Name == "Zombie" or m.Name == "Crawler" or m:FindFirstChild("MobAI"))
                if isE then
                    local pt = m:FindFirstChild("Head")
                        or m:FindFirstChild("HumanoidRootPart")
                        or m:FindFirstChildWhichIsA("BasePart")
                    if pt and (pos - pt.Position).Magnitude <= st.range then
                        table.insert(targets, m)
                    end
                end
            end
        end

        if #targets == 0 then
            return
        end

        local hit, swing, auto = getRem()
        for _, e in ipairs(targets) do
            if hit then
                pcall(function()
                    hit:FireServer(e)
                end)
                pcall(function()
                    hit:FireServer({[1] = e})
                end)
            end
        end

        if auto then
            pcall(function()
                local a = {[1] = {}}
                for i, t in ipairs(targets) do
                    a[1][i] = t
                end
                auto:FireServer(a)
            end)
        end

        if swing then
            pcall(function()
                swing:FireServer()
            end)
        end

        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local misc = remotes and remotes:FindFirstChild("Misc")
        local fog = misc and misc:FindFirstChild("FogTouched")
        if fog then
            pcall(function()
                fog:FireServer(1, -2)
            end)
            pcall(function()
                fog:FireServer(1, -3)
            end)
        end

        for _, e in ipairs(targets) do
            local hum = e:FindFirstChildOfClass("Humanoid")
            if hum then
                pcall(function()
                    hum:TakeDamage(999)
                end)
                pcall(function()
                    hum.Health = 0
                end)
            end
        end
    end

    local function start()
        if st.conn then
            return
        end
        st.last = 0
        st.conn = RunService.Heartbeat:Connect(function()
            if not st.enabled then
                return
            end
            local n = tick()
            if n - st.last >= st.interval then
                st.last = n
                upd()
            end
        end)
    end

    local function stop()
        if st.conn then
            st.conn:Disconnect()
            st.conn = nil
        end
    end

    return {
        setEnabled = function(v)
            st.enabled = v
            if v then
                start()
            else
                stop()
            end
        end,
        setRange = function(v)
            st.range = v
        end,
        setInterval = function(v)
            st.interval = v
        end
    }
end

local killAura = initKillAura()

-- =====================================================================
-- 3. GOD MODE MODULE
-- =====================================================================
local function initGodMode()
    local st = {
        enabled = false,
        conns = {},
        oldTakeDamage = nil
    }

    local function blockRemote()
        local net = ReplicatedStorage:FindFirstChild("Util")
            and ReplicatedStorage.Util:FindFirstChild("Net")
        if not net then
            return
        end
        local ev = net:FindFirstChild("RE/PlayerDamaged")
            or net:FindFirstChild("RE/TakeDamage")
            or net:FindFirstChild("RE/Damage")
        if ev and ev:IsA("RemoteEvent") then
            local old = ev.FireServer
            ev.FireServer = function(self, ...)
                if st.enabled then
                    return
                end
                return old(self, ...)
            end
        end
    end

    local function protect()
        local ch = player.Character
        if not ch then
            return
        end
        local hum = ch:FindFirstChildOfClass("Humanoid")
        if not hum then
            return
        end

        if not st.oldTakeDamage then
            st.oldTakeDamage = hum.TakeDamage
        end
        hum.TakeDamage = function(self, amount)
            if st.enabled then
                return
            end
            return st.oldTakeDamage(self, amount)
        end

        local last = hum.Health
        local c1 = hum:GetPropertyChangedSignal("Health"):Connect(function()
            if not st.enabled then
                return
            end
            if hum.Health < last then
                hum.Health = last
            else
                last = hum.Health
            end
        end)
        table.insert(st.conns, c1)

        local c2 = hum.Died:Connect(function()
            if not st.enabled then
                return
            end
            task.wait(0.05)
            pcall(function()
                hum.Health = hum.MaxHealth
            end)
        end)
        table.insert(st.conns, c2)
    end

    local function start()
        blockRemote()
        protect()
        local c = player.CharacterAdded:Connect(function()
            if not st.enabled then
                return
            end
            task.wait(0.3)
            protect()
        end)
        table.insert(st.conns, c)
    end

    local function stop()
        for _, c in ipairs(st.conns) do
            pcall(function()
                c:Disconnect()
            end)
        end
        st.conns = {}
    end

    return {
        setE = function(v)
            st.enabled = v
            if v then
                start()
            else
                stop()
            end
        end
    }
end

local godMode = initGodMode()

-- =====================================================================
-- 4. MOVEMENT MODULES (SPEED, FLY, NOCLIP & INFINITE JUMP)
-- =====================================================================
local function initSpeed()
    local st = {
        enabled = false,
        value = 20,
        conn = nil,
        lastPos = nil,
        lastTime = nil,
        expectedPos = nil
    }

    local function start()
        if st.conn then
            return
        end
        st.lastPos = nil
        st.lastTime = nil
        st.expectedPos = nil
        st.conn = RunService.Heartbeat:Connect(function(dt)
            if not st.enabled then
                return
            end
            local ch = player.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            local root = ch and ch:FindFirstChild("HumanoidRootPart")
            if hum and root then
                pcall(function()
                    hum.WalkSpeed = 16
                end)
                if hum.MoveDirection.Magnitude > 0 then
                    root.CFrame = root.CFrame + hum.MoveDirection * st.value * dt
                    root.Velocity = Vector3.zero
                end
                if st.lastPos and st.lastTime and dt > 0 then
                    local moved = (root.Position - st.lastPos).Magnitude
                    local maxNormal = st.value * dt * 1.5
                    if moved > maxNormal then
                        root.CFrame = CFrame.new(st.expectedPos or st.lastPos) * root.CFrame.Rotation
                        root.Velocity = Vector3.zero
                        root.AssemblyLinearVelocity = Vector3.zero
                    end
                    if st.expectedPos and (root.Position - st.expectedPos).Magnitude > 5 then
                        root.CFrame = CFrame.new(st.expectedPos) * root.CFrame.Rotation
                        root.Velocity = Vector3.zero
                        root.AssemblyLinearVelocity = Vector3.zero
                    end
                end
                st.lastPos = root.Position
                st.lastTime = tick()
                st.expectedPos = root.Position + hum.MoveDirection * st.value * dt
            end
        end)
    end

    local function stop()
        if st.conn then
            st.conn:Disconnect()
            st.conn = nil
        end
    end

    return {
        setE = function(v)
            st.enabled = v
            if v then
                start()
            else
                stop()
            end
        end,
        setV = function(v)
            st.value = v
        end
    }
end

local speedMod = initSpeed()

local function initFly()
    local st = {
        on = false,
        spd = 100,
        hrp = nil,
        hum = nil,
        mt = nil,
        ht = nil,
        dc = nil,
        tp = nil,
        lt = 0,
        an = false,
        hd = nil,
        rl = 3.5,
        rc = 12,
        vl = 3,
        lastPos = nil,
        lastTime = nil,
        expectedPos = nil
    }

    local ctrl = nil
    task.spawn(function()
        pcall(function()
            local pm = player.PlayerScripts:FindFirstChild("PlayerModule")
            if pm then
                ctrl = require(pm):GetControls()
            end
        end)
    end)

    local function refresh()
        local ch = player.Character
        if not ch then
            st.hrp = nil
            st.hum = nil
            st.hd = nil
            return
        end
        st.hrp = ch:FindFirstChild("HumanoidRootPart")
        st.hum = ch:FindFirstChildOfClass("Humanoid")
        st.hd = ch:FindFirstChild("Head")
    end

    local function wall()
        if not st.hrp then
            return false
        end
        local pos = st.hrp.Position
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Blacklist
        rp.FilterDescendantsInstances = {player.Character}
        for i = 1, st.rc do
            local a = (i / st.rc) * 2 * math.pi
            local dx = math.cos(a)
            local dz = math.sin(a)
            for j = -(st.vl - 1) // 2, (st.vl - 1) // 2 do
                local dir = Vector3.new(dx, j * 0.5, dz).Unit
                local r = Workspace:Raycast(pos, dir * st.rl, rp)
                if r and r.Instance and r.Instance.CanCollide and r.Instance.Transparency < 0.9 then
                    return true
                end
            end
        end
        return false
    end

    local function enterA()
        if st.an then
            return
        end
        if not st.hd or not st.hrp or not st.hum then
            return
        end
        st.hd.Anchored = true
        st.hum.PlatformStand = true
        st.an = true
    end

    local function exitA()
        if not st.an then
            return
        end
        if st.hd and st.hum then
            st.hd.Anchored = false
            st.hum.PlatformStand = false
        end
        st.an = false
    end

    local function microLoop()
        st.tp = st.hrp.Position
        st.lt = tick()
        while st.on do
            local now = tick()
            local dt = now - st.lt
            st.lt = now
            if not st.hrp or not st.hrp.Parent then
                break
            end

            local inW = wall()
            if inW and not st.an then
                enterA()
            elseif not inW and st.an then
                exitA()
            end

            local mv
            if ctrl then
                local v = ctrl:GetMoveVector()
                local cf = Workspace.CurrentCamera.CFrame
                mv = (cf.LookVector * -v.Z) + (cf.RightVector * v.X)
            else
                mv = (st.hum and st.hum.MoveDirection) or Vector3.zero
            end

            local vy = 0
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                vy = 1
            elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                vy = -1
            end

            local d = (mv + Vector3.new(0, vy, 0)) * st.spd * dt
            st.tp = st.tp + d
            local cp = st.hrp.Position
            local rem = st.tp - cp
            local dist = rem.Magnitude

            if dist > 0 then
                local steps = math.ceil(dist / 10)
                local sv = rem / steps
                for _ = 1, steps do
                    if not st.on then
                        break
                    end
                    cp = cp + sv
                    st.hrp.CFrame = CFrame.new(cp) * st.hrp.CFrame.Rotation
                    st.hrp.Velocity = Vector3.zero
                end
            else
                st.hrp.CFrame = CFrame.new(st.tp) * st.hrp.CFrame.Rotation
                st.hrp.Velocity = Vector3.zero
            end

            if st.lastPos and st.lastTime and dt > 0 then
                local moved = (st.hrp.Position - st.lastPos).Magnitude
                local maxNormal = st.spd * dt * 1.5
                if moved > maxNormal then
                    st.hrp.CFrame = CFrame.new(st.expectedPos or st.lastPos) * st.hrp.CFrame.Rotation
                    st.hrp.Velocity = Vector3.zero
                    st.hrp.AssemblyLinearVelocity = Vector3.zero
                end
                if st.expectedPos and (st.hrp.Position - st.expectedPos).Magnitude > 5 then
                    st.hrp.CFrame = CFrame.new(st.expectedPos) * st.hrp.CFrame.Rotation
                    st.hrp.Velocity = Vector3.zero
                    st.hrp.AssemblyLinearVelocity = Vector3.zero
                end
            end

            st.lastPos = st.hrp.Position
            st.lastTime = tick()
            st.expectedPos = st.hrp.Position + (mv + Vector3.new(0, vy, 0)) * st.spd * dt

            if st.hum then
                st.hum:ChangeState(Enum.HumanoidStateType.Climbing)
            end
            task.wait(0.001)
        end
    end

    local function healthLoop()
        while st.on do
            if st.hum and st.hum.Health <= 0 then
                st.hum.Health = st.hum.MaxHealth
            end
            task.wait(0.1)
        end
    end

    local function start()
        if st.on then
            return
        end
        refresh()
        if not st.hrp or not st.hum then
            return
        end
        st.on = true
        st.hum:ChangeState(Enum.HumanoidStateType.Climbing)
        st.mt = task.spawn(microLoop)
        st.ht = task.spawn(healthLoop)
        st.dc = st.hum.Died:Connect(function()
            if st.hum and st.on then
                st.hum.Health = st.hum.MaxHealth
                st.hum:ChangeState(Enum.HumanoidStateType.Running)
            end
        end)
    end

    local function stop()
        if not st.on then
            return
        end
        st.on = false
        exitA()
        if st.mt then
            task.cancel(st.mt)
            st.mt = nil
        end
        if st.ht then
            task.cancel(st.ht)
            st.ht = nil
        end
        if st.dc then
            st.dc:Disconnect()
            st.dc = nil
        end
        if st.hum then
            st.hum:ChangeState(Enum.HumanoidStateType.Running)
        end
        refresh()
        if st.hrp then
            local land = st.hrp.Position
            for _ = 1, 20 do
                if not st.hrp then
                    break
                end
                st.hrp.CFrame = CFrame.new(land) * st.hrp.CFrame.Rotation
                st.hrp.Velocity = Vector3.zero
                st.hrp.AssemblyLinearVelocity = Vector3.zero
                task.wait(0.01)
            end
        end
    end

    player.CharacterAdded:Connect(function()
        if st.on then
            stop()
            task.wait(0.2)
            start()
        end
    end)

    return {
        setE = function(v)
            if v then
                start()
            else
                stop()
            end
        end,
        setS = function(v)
            st.spd = v
        end
    }
end

local flyMod = initFly()

local function initNoclip()
    local st = {
        enabled = false,
        conn = nil,
        antiPull = nil,
        lastPos = nil,
        lastTime = nil,
        expectedPos = nil
    }

    local function setNoClip(ch, v)
        if not ch then
            return
        end
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then
                p.CanCollide = not v
            end
        end
    end

    local function blockPullRemote()
        local names = {
            "RE/PlayerPosition",
            "RE/Position",
            "RE/SetPosition",
            "RE/PullBack",
            "RE/AntiCheat",
            "RE/CheckPosition",
            "RE/SyncPosition"
        }
        for _, n in ipairs(names) do
            local ev = ReplicatedStorage:FindFirstChild(n, true)
            if ev and ev:IsA("RemoteEvent") then
                local old = ev.FireServer
                ev.FireServer = function(self, ...)
                    if st.enabled then
                        return
                    end
                    return old(self, ...)
                end
            end
        end
    end

    local function start()
        if st.conn then
            return
        end
        blockPullRemote()
        local ch = player.Character
        if ch then
            setNoClip(ch, true)
        end
        st.lastPos = nil
        st.lastTime = nil
        st.expectedPos = nil

        st.conn = RunService.Heartbeat:Connect(function(dt)
            if not st.enabled then
                return
            end
            local c = player.Character
            if not c then
                return
            end
            setNoClip(c, true)
            local hrp = c:FindFirstChild("HumanoidRootPart")
            if not hrp then
                return
            end
            local pos = hrp.Position
            local hum = c:FindFirstChildOfClass("Humanoid")

            if st.lastPos and st.lastTime and dt > 0 then
                local moved = (pos - st.lastPos).Magnitude
                local maxNormal = 30 * dt
                if moved > maxNormal then
                    hrp.CFrame = CFrame.new(st.expectedPos or st.lastPos) * hrp.CFrame.Rotation
                    hrp.Velocity = Vector3.zero
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    pos = hrp.Position
                end
                if st.expectedPos and (pos - st.expectedPos).Magnitude > 5 then
                    hrp.CFrame = CFrame.new(st.expectedPos) * hrp.CFrame.Rotation
                    hrp.Velocity = Vector3.zero
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    pos = hrp.Position
                end
            end

            st.lastPos = pos
            st.lastTime = tick()
            if hum then
                st.expectedPos = pos + hum.MoveDirection * 30 * dt
            else
                st.expectedPos = pos
            end
        end)

        st.antiPull = RunService.Stepped:Connect(function()
            if not st.enabled then
                return
            end
            local c = player.Character
            if c then
                setNoClip(c, true)
            end
        end)
    end

    local function stop()
        if st.conn then
            st.conn:Disconnect()
            st.conn = nil
        end
        if st.antiPull then
            st.antiPull:Disconnect()
            st.antiPull = nil
        end
        local ch = player.Character
        if ch then
            setNoClip(ch, false)
        end
    end

    player.CharacterAdded:Connect(function(ch)
        if st.enabled then
            task.wait(0.2)
            setNoClip(ch, true)
        end
    end)

    return {
        setE = function(v)
            st.enabled = v
            if v then
                start()
            else
                stop()
            end
        end
    }
end

local noclipMod = initNoclip()

local function initInfJump()
    local st = {
        enabled = false,
        conn = nil
    }

    local function start()
        if st.conn then
            return
        end
        st.conn = UserInputService.JumpRequest:Connect(function()
            if not st.enabled then
                return
            end
            local ch = player.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            if hum then
                pcall(function()
                    hum:ChangeState(Enum.HumanoidStateType.Jumping)
                end)
            end
        end)
    end

    local function stop()
        if st.conn then
            st.conn:Disconnect()
            st.conn = nil
        end
    end

    return {
        setE = function(v)
            st.enabled = v
            if v then
                start()
            else
                stop()
            end
        end
    }
end

local infJump = initInfJump()

-- =====================================================================
-- 5. ITEM PULL & CATEGORIES
-- =====================================================================
local function getMP(m)
    local p = m:FindFirstChildWhichIsA("BasePart")
    if p then
        return p
    end
    local names = {
        "MainPart", "Part", "Union1", "Mesh", "FakeHandle", "Handle",
        "Can", "Chips", "Beans", "Box", "Lid", "Blade", "Screws", "Bloxiade", "Tray"
    }
    for _, v in ipairs(names) do
        local c = m:FindFirstChild(v)
        if c and c:IsA("BasePart") then
            return c
        end
    end
    return nil
end

local function getAD()
    local rm = ReplicatedStorage:FindFirstChild("Remotes")
    local tl = rm and rm:FindFirstChild("Tools")
    return tl and tl:FindFirstChild("AdjustBackpack")
end

local function reqOwn(m)
    local pt = getMP(m)
    if not pt then
        return
    end
    local rq = m:FindFirstChild("RequestNetworkOwnership", true)
    if not rq then
        local id = m:FindFirstChild("ItemDrag", true)
        if id then
            rq = id:FindFirstChild("RequestNetworkOwnership")
        end
    end
    if rq and rq:IsA("RemoteEvent") then
        pcall(function()
            rq:FireServer(pt)
        end)
    end
end

local function instantPull(filterFunc)
    local ad = getAD()
    if not ad then
        return
    end
    local ch = player.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return
    end
    local pos = hrp.Position
    local it = Workspace:FindFirstChild("DroppedItems")
    if not it then
        return
    end

    for _, m in ipairs(it:GetChildren()) do
        if m:IsA("Model") and filterFunc(m.Name) then
            local pt = getMP(m)
            if pt then
                reqOwn(m)
                pcall(function()
                    pt.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
                end)
                pcall(function()
                    ad:FireServer(m)
                end)
                pcall(function()
                    ad:FireServer(nil, CFrame.new(pos + Vector3.new(0, 5, 0)))
                end)
            end
        end
    end
end

local itemCategories = {
    { Name = "Fuel", Items = {"Fuel"} },
    { Name = "Medical", Items = {"Bandage"} },
    { Name = "Throwables", Items = {"Molotov", "Tear Gas", "Grenade"} },
    { Name = "Ammo", Items = {"Pistol Ammo", "Long Ammo", "Shells", "Medium Ammo"} },
    { Name = "Food & Drinks", Items = {"Chips", "Beans", "Bloxiade", "Bloxy Cola"} },
    { Name = "Materials", Items = {"Battery", "Screws", "Scrap"} },
    { Name = "Tools & Melee", Items = {"Spatula", "Knife", "Crowbar", "Barbed Wire", "Tray"} }
}

local autoPull = {
    on = false,
    interval = 2,
    conn = nil,
    last = 0,
    sel = {},
    idx = 1
}

local function autoFilter()
    if not autoPull.sel or next(autoPull.sel) == nil then
        return function()
            return true
        end
    end
    return function(name)
        return autoPull.sel[name] == true
    end
end

local function getAutoItems()
    local f = autoFilter()
    local it = Workspace:FindFirstChild("DroppedItems")
    if not it then
        return {}
    end
    local list = {}
    for _, m in ipairs(it:GetChildren()) do
        if m:IsA("Model") and f(m.Name) then
            table.insert(list, m)
        end
    end
    return list
end

local function autoLoop()
    if not autoPull.on then
        return
    end
    local items = getAutoItems()
    if #items == 0 then
        return
    end
    local idx = autoPull.idx
    if idx > #items then
        idx = 1
    end
    autoPull.idx = idx + 1

    local m = items[idx]
    local pt = getMP(m)
    if not pt then
        return
    end
    local ad = getAD()
    if not ad then
        return
    end
    local ch = player.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return
    end

    local pos = hrp.Position
    reqOwn(m)
    pcall(function()
        pt.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
    end)
    pcall(function()
        ad:FireServer(m)
    end)
    pcall(function()
        ad:FireServer(nil, CFrame.new(pos + Vector3.new(0, 5, 0)))
    end)
end

local function startAuto()
    if autoPull.conn then
        return
    end
    autoPull.last = 0
    autoPull.idx = 1
    autoPull.conn = RunService.Heartbeat:Connect(function()
        if not autoPull.on then
            return
        end
        local n = tick()
        if n - autoPull.last >= autoPull.interval then
            autoPull.last = n
            autoLoop()
        end
    end)
end

local function stopAuto()
    if autoPull.conn then
        autoPull.conn:Disconnect()
        autoPull.conn = nil
    end
    autoPull.on = false
end

-- =====================================================================
-- RAYFIELD TABS & UI ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local CombatTab = Window:CreateTab("Combat & ESP", "swords")
local MovementTab = Window:CreateTab("Movement", "zap")
local ItemsTab = Window:CreateTab("Items", "package")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Survive in the Doomsday")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        esp.stop()
        killAura.setEnabled(false)
        godMode.setE(false)
        speedMod.setE(false)
        flyMod.setE(false)
        noclipMod.setE(false)
        infJump.setE(false)
        stopAuto()
        Rayfield:Destroy()
    end
})

-- COMBAT & ESP TAB
CombatTab:CreateSection("ESP Visuals")
CombatTab:CreateToggle({
    Name = "Enemy ESP",
    CurrentValue = false,
    Flag = "EnemyESP",
    Callback = function(v)
        esp.setEnemy(v)
    end
})

CombatTab:CreateToggle({
    Name = "Dropped Item ESP",
    CurrentValue = false,
    Flag = "ItemESP",
    Callback = function(v)
        esp.setItem(v)
    end
})

CombatTab:CreateSection("Kill Aura & Survival")
CombatTab:CreateToggle({
    Name = "Kill Aura",
    CurrentValue = false,
    Flag = "KillAura",
    Callback = function(v)
        killAura.setEnabled(v)
    end
})

CombatTab:CreateSlider({
    Name = "Attack Range",
    Range = {0, 1000},
    Increment = 1,
    CurrentValue = 50,
    Flag = "KillRange",
    Callback = function(v)
        killAura.setRange(v)
    end
})

CombatTab:CreateSlider({
    Name = "Attack Interval",
    Range = {0.01, 1},
    Increment = 0.01,
    CurrentValue = 0.05,
    Flag = "KillInterval",
    Callback = function(v)
        killAura.setInterval(v)
    end
})

CombatTab:CreateToggle({
    Name = "God Mode",
    CurrentValue = false,
    Flag = "GodMode",
    Callback = function(v)
        godMode.setE(v)
    end
})

-- MOVEMENT TAB
MovementTab:CreateSection("Speed & Flight")
MovementTab:CreateToggle({
    Name = "Speed Bypass",
    CurrentValue = false,
    Flag = "SpeedBypass",
    Callback = function(v)
        speedMod.setE(v)
    end
})

MovementTab:CreateSlider({
    Name = "Speed Value",
    Range = {0, 200},
    Increment = 1,
    CurrentValue = 20,
    Flag = "SpeedValue",
    Callback = function(v)
        speedMod.setV(v)
    end
})

MovementTab:CreateToggle({
    Name = "Fly Bypass",
    CurrentValue = false,
    Flag = "FlyBypass",
    Callback = function(v)
        flyMod.setE(v)
    end
})

MovementTab:CreateSlider({
    Name = "Fly Speed",
    Range = {0, 500},
    Increment = 1,
    CurrentValue = 100,
    Flag = "FlySpeed",
    Callback = function(v)
        flyMod.setS(v)
    end
})

MovementTab:CreateSection("Character")
MovementTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "NoClip",
    Callback = function(v)
        noclipMod.setE(v)
    end
})

MovementTab:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfJump",
    Callback = function(v)
        infJump.setE(v)
    end
})

-- ITEMS TAB
ItemsTab:CreateSection("Global Auto Pull")
ItemsTab:CreateToggle({
    Name = "Auto Pull Selected Items",
    CurrentValue = false,
    Flag = "AutoPull",
    Callback = function(v)
        autoPull.on = v
        if v then
            startAuto()
        else
            stopAuto()
        end
    end
})

ItemsTab:CreateSlider({
    Name = "Pull Interval (Seconds)",
    Range = {0.5, 5},
    Increment = 0.1,
    CurrentValue = 2,
    Flag = "AutoInterval",
    Callback = function(v)
        autoPull.interval = v
    end
})

ItemsTab:CreateButton({
    Name = "Instant Pull & Store All Items",
    Callback = function()
        instantPull(function()
            return true
        end)
    end
})

for _, cat in ipairs(itemCategories) do
    local catName = cat.Name
    local items = cat.Items
    local selected = {}

    ItemsTab:CreateSection(catName)
    ItemsTab:CreateDropdown({
        Name = "Select " .. catName,
        Options = items,
        CurrentOption = {},
        MultipleOptions = true,
        Flag = catName .. "_Dropdown",
        Callback = function(values)
            selected = {}
            for _, itemName in ipairs(values) do
                selected[itemName] = true
                autoPull.sel[itemName] = true
            end
            for _, itemName in ipairs(items) do
                if not selected[itemName] then
                    autoPull.sel[itemName] = nil
                end
            end
        end
    })

    ItemsTab:CreateButton({
        Name = "Instant Pull Selected (" .. catName .. ")",
        Callback = function()
            instantPull(function(name)
                return selected[name] == true
            end)
        end
    })

    ItemsTab:CreateButton({
        Name = "Instant Pull All (" .. catName .. ")",
        Callback = function()
            local set = {}
            for _, n in ipairs(items) do
                set[n] = true
            end
            instantPull(function(name)
                return set[name] == true
            end)
        end
    })
end

notify("BrN Hub", "Loaded successfully!", 4)
