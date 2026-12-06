-- RollBreaker v1.0
-- Roll for Cars exploit script
-- Load: loadstring(game:HttpGet("https://raw.githubusercontent.com/Vayrox/RollBreaker/main/RollBreaker.lua"))()

local Players        = game:GetService("Players")
local RunService     = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService   = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService    = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")

local lp   = Players.LocalPlayer
local char = lp.Character or lp.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart")
local hum  = char:WaitForChild("Humanoid")

-- HTTP normaliser
local httpRequest = (typeof(request)=="function" and request)
    or (typeof(http_request)=="function" and http_request)
    or (syn and syn.request)
    or nil

-- ═══════════════════════════════════════
--  Rayfield UI
-- ═══════════════════════════════════════
local ok, Rayfield = pcall(function()
    return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)
if not ok then
    warn("[RollBreaker] Rayfield failed to load:", Rayfield)
    return
end

local Window = Rayfield:CreateWindow({
    Name              = "RollBreaker",
    LoadingTitle      = "RollBreaker",
    LoadingSubtitle   = "Roll for Cars",
    ConfigurationSaving = { Enabled = false },
    Discord = { Enabled = false },
    KeySystem = false,
})

-- ═══════════════════════════════════════
--  Remote detection
-- ═══════════════════════════════════════
local Remotes = {}

local function scanRemotes()
    local function search(parent, depth)
        if depth > 6 then return end
        for _, v in ipairs(parent:GetChildren()) do
            if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
                local name = v.Name:lower()
                -- Roll / spin
                if name:find("roll") or name:find("spin") or name:find("gacha") or name:find("draw") then
                    Remotes.Roll = Remotes.Roll or v
                end
                -- Sell / delete car
                if name:find("sell") or name:find("delete") or name:find("remove") then
                    Remotes.Sell = Remotes.Sell or v
                end
                -- Collect / claim free roll
                if name:find("collect") or name:find("claim") or name:find("free") or name:find("daily") then
                    Remotes.Collect = Remotes.Collect or v
                end
                -- Buy / shop
                if name:find("buy") or name:find("purchase") or name:find("shop") then
                    Remotes.Buy = Remotes.Buy or v
                end
            end
            search(v, depth + 1)
        end
    end
    search(game, 0)
end

scanRemotes()

-- ═══════════════════════════════════════
--  Rarity helpers
-- ═══════════════════════════════════════
local RARITY_ORDER = {
    common   = 1,
    uncommon = 2,
    rare     = 3,
    epic     = 4,
    legendary= 5,
    mythic   = 6,
    divine   = 7,
    secret   = 8,
}

local function getRarityRank(str)
    if not str then return 0 end
    local s = str:lower()
    for name, rank in pairs(RARITY_ORDER) do
        if s:find(name) then return rank end
    end
    return 0
end

-- ═══════════════════════════════════════
--  Car / garage detection
-- ═══════════════════════════════════════
local function getOwnedCars()
    local cars = {}
    -- Try common locations for owned car data
    local folders = {
        lp:FindFirstChild("Cars"),
        lp:FindFirstChild("Garage"),
        lp:FindFirstChild("Inventory"),
        lp:FindFirstChild("PlayerData"),
    }
    for _, folder in ipairs(folders) do
        if folder then
            for _, item in ipairs(folder:GetDescendants()) do
                if item:IsA("StringValue") or item:IsA("NumberValue") or item:IsA("IntValue") then
                    table.insert(cars, {name = item.Name, value = item.Value, instance = item})
                end
            end
        end
    end
    return cars
end

-- ═══════════════════════════════════════
--  State
-- ═══════════════════════════════════════
local State = {
    autoRoll       = false,
    autoSellBelow  = 0,          -- sell cars below this rarity rank
    rollDelay      = 0.3,
    flying         = false,
    noclip         = false,
    infJump        = false,
    speedMult      = 1,
    jumpPower      = 50,
    rollCount      = 0,
    lastRemote     = "none",
}

-- ═══════════════════════════════════════
--  ROLL FUNCTION
-- ═══════════════════════════════════════
local function doRoll()
    if Remotes.Roll then
        local ok2, err = pcall(function()
            if Remotes.Roll:IsA("RemoteEvent") then
                Remotes.Roll:FireServer()
            else
                Remotes.Roll:InvokeServer()
            end
        end)
        if ok2 then
            State.rollCount = State.rollCount + 1
            State.lastRemote = Remotes.Roll.Name
            return true
        else
            -- Try click-detector method as fallback
            local function tryClick(parent, depth)
                if depth > 5 then return false end
                for _, v in ipairs(parent:GetChildren()) do
                    if v:IsA("ClickDetector") then
                        pcall(fireclickdetector, v)
                        return true
                    end
                    if v:IsA("ProximityPrompt") and
                       (v.ActionText:lower():find("roll") or v.ObjectText:lower():find("roll")
                        or v.ActionText:lower():find("spin") or v.ObjectText:lower():find("spin")) then
                        pcall(fireproximityprompt, v)
                        return true
                    end
                    if tryClick(v, depth + 1) then return true end
                end
                return false
            end
            return tryClick(workspace, 0)
        end
    else
        -- Fallback: scan workspace for roll buttons / proximity prompts
        local function findRollPrompt(parent, depth)
            if depth > 5 then return false end
            for _, v in ipairs(parent:GetChildren()) do
                if v:IsA("ProximityPrompt") then
                    local t = (v.ActionText .. v.ObjectText):lower()
                    if t:find("roll") or t:find("spin") or t:find("gacha") then
                        pcall(fireproximityprompt, v)
                        State.rollCount = State.rollCount + 1
                        return true
                    end
                end
                if v:IsA("ClickDetector") then
                    local name = v.Parent and v.Parent.Name:lower() or ""
                    if name:find("roll") or name:find("spin") or name:find("button") then
                        pcall(fireclickdetector, v)
                        State.rollCount = State.rollCount + 1
                        return true
                    end
                end
                if findRollPrompt(v, depth + 1) then return true end
            end
            return false
        end
        return findRollPrompt(workspace, 0)
    end
end

-- ═══════════════════════════════════════
--  AUTO ROLL LOOP
-- ═══════════════════════════════════════
local autoRollConn
local function startAutoRoll()
    if autoRollConn then autoRollConn:Disconnect() end
    local t = 0
    autoRollConn = RunService.Heartbeat:Connect(function(dt)
        if not State.autoRoll then return end
        t = t + dt
        if t >= State.rollDelay then
            t = 0
            doRoll()
        end
    end)
end
startAutoRoll()

-- ═══════════════════════════════════════
--  AUTO SELL
-- ═══════════════════════════════════════
local function autoSellLoop()
    if not State.autoSellBelow or State.autoSellBelow == 0 then return end
    if not Remotes.Sell then return end
    local cars = getOwnedCars()
    for _, car in ipairs(cars) do
        local rank = getRarityRank(tostring(car.name))
        if rank > 0 and rank < State.autoSellBelow then
            pcall(function()
                if Remotes.Sell:IsA("RemoteEvent") then
                    Remotes.Sell:FireServer(car.name)
                else
                    Remotes.Sell:InvokeServer(car.name)
                end
            end)
            task.wait(0.1)
        end
    end
end

-- ═══════════════════════════════════════
--  MOVEMENT HACKS
-- ═══════════════════════════════════════
local function applySpeed()
    if char and hum then
        hum.WalkSpeed = 16 * State.speedMult
    end
end

local function applyJump()
    if char and hum then
        hum.JumpPower = State.jumpPower
    end
end

-- Infinite Jump
local infJumpConn
UserInputService.JumpRequest:Connect(function()
    if State.infJump and char and hum then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)

-- ═══════════════════════════════════════
--  FLY
-- ═══════════════════════════════════════
local flyBody, flyConn
local FLY_SPEED = 60

local function startFly()
    if not char or not root then return end
    flyBody = Instance.new("BodyVelocity")
    flyBody.Velocity = Vector3.zero
    flyBody.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    flyBody.Parent = root

    local bg = Instance.new("BodyGyro")
    bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    bg.P = 1e4
    bg.Parent = root

    flyConn = RunService.RenderStepped:Connect(function()
        if not State.flying then return end
        local cam = workspace.CurrentCamera
        local dir = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space)   then dir = dir + Vector3.yAxis end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.yAxis end
        if dir.Magnitude > 0 then dir = dir.Unit end
        flyBody.Velocity = dir * FLY_SPEED
        bg.CFrame = cam.CFrame
    end)
end

local function stopFly()
    if flyConn then flyConn:Disconnect() flyConn = nil end
    if flyBody then
        flyBody.Parent.BodyGyro:Destroy()
        flyBody:Destroy()
        flyBody = nil
    end
    if char and hum then hum.PlatformStand = false end
end

-- ═══════════════════════════════════════
--  NOCLIP
-- ═══════════════════════════════════════
local noclipConn
local function startNoclip()
    noclipConn = RunService.Stepped:Connect(function()
        if not State.noclip then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then
                part.CanCollide = false
            end
        end
    end)
end
startNoclip()

-- ═══════════════════════════════════════
--  CHARACTER REFRESH
-- ═══════════════════════════════════════
lp.CharacterAdded:Connect(function(newChar)
    char = newChar
    root = newChar:WaitForChild("HumanoidRootPart")
    hum  = newChar:WaitForChild("Humanoid")
    task.wait(0.5)
    applySpeed()
    applyJump()
    if State.flying then
        task.wait(0.2)
        startFly()
    end
end)

-- ═══════════════════════════════════════
--  TABS
-- ═══════════════════════════════════════

-- ─── AUTO ROLL ────────────────────────
local TabRoll = Window:CreateTab("Auto Roll", "circle-dollar-sign")

TabRoll:CreateSection("Roll Automation")

TabRoll:CreateToggle({
    Name  = "Auto Roll",
    CurrentValue = false,
    Flag  = "AutoRoll",
    Callback = function(v)
        State.autoRoll = v
        if v then
            Rayfield:Notify({ Title="Auto Roll", Content="Rolling started ("..tostring(State.rollDelay).."s delay)", Duration=3 })
        end
    end,
})

TabRoll:CreateSlider({
    Name = "Roll Delay (seconds)",
    Range = {0.1, 3},
    Increment = 0.05,
    CurrentValue = 0.3,
    Flag = "RollDelay",
    Callback = function(v)
        State.rollDelay = v
    end,
})

TabRoll:CreateButton({
    Name = "Roll Once",
    Callback = function()
        local ok2 = doRoll()
        Rayfield:Notify({
            Title = "Roll Once",
            Content = ok2 and "Rolled! Total: "..State.rollCount or "No roll remote found — check Admin > Remotes",
            Duration = 3,
        })
    end,
})

TabRoll:CreateSection("Stats")

TabRoll:CreateButton({
    Name = "Show Roll Count",
    Callback = function()
        Rayfield:Notify({
            Title = "Roll Count",
            Content = "Rolls this session: "..State.rollCount.." | Last remote: "..State.lastRemote,
            Duration = 5,
        })
    end,
})

TabRoll:CreateButton({
    Name = "Re-scan Remotes",
    Callback = function()
        Remotes = {}
        scanRemotes()
        local found = {}
        for k,_ in pairs(Remotes) do table.insert(found, k) end
        Rayfield:Notify({
            Title = "Remotes",
            Content = #found > 0 and ("Found: "..table.concat(found,", ")) or "No remotes found",
            Duration = 5,
        })
    end,
})

-- ─── AUTO SELL ────────────────────────
local TabSell = Window:CreateTab("Auto Sell", "trash-2")

TabSell:CreateSection("Sell Settings")

local rarityLabels = {"OFF", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine"}

TabSell:CreateDropdown({
    Name = "Sell cars BELOW rarity",
    Options = rarityLabels,
    CurrentOption = {"OFF"},
    Flag = "SellBelow",
    Callback = function(v)
        local sel = v[1] or "OFF"
        if sel == "OFF" then
            State.autoSellBelow = 0
        else
            for i, label in ipairs(rarityLabels) do
                if label == sel then
                    State.autoSellBelow = i - 1
                    break
                end
            end
        end
    end,
})

TabSell:CreateButton({
    Name = "Sell Now",
    Callback = function()
        if State.autoSellBelow == 0 then
            Rayfield:Notify({Title="Auto Sell", Content="Set a sell threshold first", Duration=3})
            return
        end
        autoSellLoop()
        Rayfield:Notify({Title="Auto Sell", Content="Sell cycle done", Duration=3})
    end,
})

TabSell:CreateToggle({
    Name  = "Auto Sell on Timer (every 10s)",
    CurrentValue = false,
    Flag  = "AutoSellTimer",
    Callback = function(v)
        if v then
            task.spawn(function()
                while _G.AutoSellTimer do
                    autoSellLoop()
                    task.wait(10)
                end
            end)
            _G.AutoSellTimer = true
        else
            _G.AutoSellTimer = false
        end
    end,
})

-- ─── MOVEMENT ─────────────────────────
local TabMove = Window:CreateTab("Movement", "zap")

TabMove:CreateSection("Speed & Jump")

TabMove:CreateSlider({
    Name = "Speed Multiplier",
    Range = {1, 10},
    Increment = 0.5,
    CurrentValue = 1,
    Flag = "SpeedMult",
    Callback = function(v)
        State.speedMult = v
        applySpeed()
    end,
})

TabMove:CreateSlider({
    Name = "Jump Power",
    Range = {50, 300},
    Increment = 10,
    CurrentValue = 50,
    Flag = "JumpPower",
    Callback = function(v)
        State.jumpPower = v
        applyJump()
    end,
})

TabMove:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfJump",
    Callback = function(v)
        State.infJump = v
    end,
})

TabMove:CreateSection("Fly & Clip")

TabMove:CreateToggle({
    Name = "Fly  (WASD + Space/Ctrl)",
    CurrentValue = false,
    Flag = "Fly",
    Callback = function(v)
        State.flying = v
        if v then
            if hum then hum.PlatformStand = true end
            startFly()
            Rayfield:Notify({Title="Fly", Content="WASD to move, Space=up, Ctrl=down", Duration=4})
        else
            if hum then hum.PlatformStand = false end
            stopFly()
        end
    end,
})

TabMove:CreateSlider({
    Name = "Fly Speed",
    Range = {20, 300},
    Increment = 10,
    CurrentValue = 60,
    Flag = "FlySpeed",
    Callback = function(v) FLY_SPEED = v end,
})

TabMove:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "Noclip",
    Callback = function(v)
        State.noclip = v
        if not v then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = true end
            end
        end
    end,
})

-- ─── TELEPORT ─────────────────────────
local TabTp = Window:CreateTab("Teleport", "map-pin")

TabTp:CreateSection("Players")

TabTp:CreateDropdown({
    Name = "Teleport to Player",
    Options = (function()
        local names = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp then table.insert(names, p.Name) end
        end
        return names
    end)(),
    CurrentOption = {},
    Flag = "TpPlayer",
    Callback = function(v)
        local name = v[1]
        local target = Players:FindFirstChild(name)
        if target and target.Character then
            local tp = target.Character:FindFirstChild("HumanoidRootPart")
            if tp and root then
                root.CFrame = tp.CFrame + Vector3.new(2,0,0)
                Rayfield:Notify({Title="Teleport", Content="Teleported to "..name, Duration=3})
            end
        end
    end,
})

TabTp:CreateButton({
    Name = "Refresh Player List",
    Callback = function()
        Rayfield:Notify({Title="Teleport", Content="Re-open the dropdown to see updated list", Duration=3})
    end,
})

TabTp:CreateSection("Coordinates")

local tpX, tpY, tpZ = 0, 5, 0

TabTp:CreateInput({
    Name = "X",
    PlaceholderText = "0",
    RemoveTextAfterFocusLost = false,
    Flag = "TpX",
    Callback = function(v) tpX = tonumber(v) or 0 end,
})

TabTp:CreateInput({
    Name = "Y",
    PlaceholderText = "5",
    RemoveTextAfterFocusLost = false,
    Flag = "TpY",
    Callback = function(v) tpY = tonumber(v) or 5 end,
})

TabTp:CreateInput({
    Name = "Z",
    PlaceholderText = "0",
    RemoveTextAfterFocusLost = false,
    Flag = "TpZ",
    Callback = function(v) tpZ = tonumber(v) or 0 end,
})

TabTp:CreateButton({
    Name = "Teleport to Coords",
    Callback = function()
        if root then
            root.CFrame = CFrame.new(tpX, tpY, tpZ)
            Rayfield:Notify({Title="Teleport", Content=string.format("%.1f, %.1f, %.1f", tpX, tpY, tpZ), Duration=3})
        end
    end,
})

-- ─── MISC ─────────────────────────────
local TabMisc = Window:CreateTab("Misc", "settings")

TabMisc:CreateSection("Anti-Kick")

TabMisc:CreateToggle({
    Name = "Anti-Kick",
    CurrentValue = false,
    Flag = "AntiKick",
    Callback = function(v)
        if v then
            local mt = getrawmetatable(game)
            local old = mt.__namecall
            setreadonly(mt, false)
            mt.__namecall = newcclosure(function(self, ...)
                local method = getnamecallmethod()
                if method == "Kick" and self == lp then return end
                return old(self, ...)
            end)
            setreadonly(mt, true)
            Rayfield:Notify({Title="Anti-Kick", Content="Enabled", Duration=3})
        end
    end,
})

TabMisc:CreateSection("View")

TabMisc:CreateToggle({
    Name = "Full Bright",
    CurrentValue = false,
    Flag = "FullBright",
    Callback = function(v)
        if v then
            local lighting = game:GetService("Lighting")
            lighting.Brightness = 2
            lighting.ClockTime  = 14
            lighting.FogEnd     = 1e9
            lighting.GlobalShadows = false
            lighting.Ambient     = Color3.fromRGB(255,255,255)
            lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
        end
    end,
})

TabMisc:CreateSection("Server Hop")

TabMisc:CreateButton({
    Name = "Server Hop",
    Callback = function()
        if not httpRequest then
            Rayfield:Notify({Title="Server Hop", Content="HTTP not supported by your executor", Duration=4})
            return
        end
        local ok2, res = pcall(function()
            return httpRequest({
                Url    = string.format(
                    "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100",
                    game.PlaceId
                ),
                Method = "GET",
            })
        end)
        if ok2 and res and res.Body then
            local ok3, data = pcall(function() return HttpService:JSONDecode(res.Body) end)
            if ok3 and data and data.data then
                for _, srv in ipairs(data.data) do
                    if srv.id ~= game.JobId and srv.playing < srv.maxPlayers then
                        TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, lp)
                        return
                    end
                end
            end
        end
        -- fallback
        TeleportService:Teleport(game.PlaceId, lp)
    end,
})

-- ─── ADMIN TOOLS ──────────────────────
local TabAdmin = Window:CreateTab("Admin Tools", "terminal")

TabAdmin:CreateSection("Remote Scanner")

TabAdmin:CreateButton({
    Name = "Print All Remotes (F9 console)",
    Callback = function()
        local list = {}
        local function scan(parent, path, depth)
            if depth > 7 then return end
            for _, v in ipairs(parent:GetChildren()) do
                local p = path.."/"..v.Name
                if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
                    table.insert(list, v.ClassName.." | "..p)
                end
                scan(v, p, depth + 1)
            end
        end
        scan(game, "game", 0)
        print("\n=== ROLLBREAKER: ALL REMOTES ===")
        for _, line in ipairs(list) do print(line) end
        print("=== TOTAL: "..#list.." ===\n")
        Rayfield:Notify({Title="Admin", Content=#list.." remotes printed to F9 console", Duration=5})
    end,
})

TabAdmin:CreateButton({
    Name = "Print Player DataStore Keys",
    Callback = function()
        print("\n=== PLAYER DATA ===")
        local function printData(inst, indent)
            for _, v in ipairs(inst:GetChildren()) do
                print(string.rep("  ", indent)..v.ClassName.." "..v.Name.." = "..tostring(v.Value or ""))
                printData(v, indent+1)
            end
        end
        printData(lp, 0)
        print("=== END ===\n")
        Rayfield:Notify({Title="Admin", Content="Player data printed to F9 console", Duration=4})
    end,
})

TabAdmin:CreateButton({
    Name = "Print ProximityPrompts",
    Callback = function()
        local list = {}
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("ProximityPrompt") then
                table.insert(list, v.ActionText.." | "..v.ObjectText.." @ "..v:GetFullName())
            end
        end
        print("\n=== PROMPTS ===")
        for _, l in ipairs(list) do print(l) end
        print("=== TOTAL: "..#list.." ===\n")
        Rayfield:Notify({Title="Admin", Content=#list.." prompts listed in F9", Duration=4})
    end,
})

TabAdmin:CreateButton({
    Name = "Fire Roll Remote Manually",
    Callback = function()
        if Remotes.Roll then
            pcall(function() Remotes.Roll:FireServer() end)
            Rayfield:Notify({Title="Manual Fire", Content="Fired: "..Remotes.Roll.Name, Duration=3})
        else
            Rayfield:Notify({Title="Manual Fire", Content="No Roll remote detected — scan first", Duration=4})
        end
    end,
})

TabAdmin:CreateSection("Detected Remotes")

TabAdmin:CreateButton({
    Name = "Show Detected Remotes",
    Callback = function()
        local msg = ""
        for k, v in pairs(Remotes) do
            msg = msg..k..": "..v:GetFullName().."\n"
        end
        if msg == "" then msg = "None detected. Use Re-scan or Print All." end
        print("[RollBreaker] Detected remotes:\n"..msg)
        Rayfield:Notify({Title="Detected", Content=msg, Duration=8})
    end,
})

-- ═══════════════════════════════════════
--  INIT NOTIFICATION
-- ═══════════════════════════════════════
Rayfield:Notify({
    Title   = "RollBreaker loaded",
    Content = string.format("PlaceID: %d | Remotes found: %d", game.PlaceId, (function()
        local n = 0
        for _ in pairs(Remotes) do n=n+1 end
        return n
    end)()),
    Duration = 6,
})

print("[RollBreaker] Loaded. PlaceID:", game.PlaceId)
print("[RollBreaker] Remotes detected:")
for k, v in pairs(Remotes) do
    print("  "..k.." -> "..v:GetFullName())
end
