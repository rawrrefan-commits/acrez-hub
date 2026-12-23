--[[
    AcrezEsp v3 | Mobile Optimized | Delta Executor Support
    Repo: rawrrefan-commits/acrez-hub
    File: AcrezEsp.lua
]]

-- Bersihkan instance lama jika script dijalankan ulang tanpa rejoin
if _G._AcrezEspCleanup then
    pcall(_G._AcrezEspCleanup)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== KONFIGURASI DEFAULT ====================
local Config = {
    HitboxEnabled = true,
    HitboxSize = 15,
    EspEnabled = true,
    ShowDistance = true,
    ShowName = true,
    ShowLeaderstats = true,
    EspColor = Color3.fromRGB(0, 255, 200),
}

-- ==================== ANTI-BAN DASAR ====================
pcall(function()
    local mt = getrawmetatable(game)
    local oldNamecall = mt.__namecall
    setreadonly(mt, false)
    mt.__namecall = newcclosure(function(self, ...)
        local method = getnamecallmethod()
        if method == "Kick" then return end
        return oldNamecall(self, ...)
    end)
    setreadonly(mt, true)
end)

-- ==================== DATA INTERNAL ====================
local EspObjects = {}
local StatCache = {}
local ActiveConnections = {}
local ScreenGui, FloatingIcon, SettingsPanel

local function track(conn)
    table.insert(ActiveConnections, conn)
    return conn
end

-- ==================== HITBOX SYSTEM (TANPA RUSAK HRP) ====================
local function applyHitbox(player)
    if not Config.HitboxEnabled then return end
    local char = player.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local size = Vector3.new(Config.HitboxSize, Config.HitboxSize, Config.HitboxSize)
    local box = char:FindFirstChild("AcrezHitbox")

    if not box then
        box = Instance.new("Part")
        box.Name = "AcrezHitbox"
        box.Size = size
        box.Transparency = 1
        box.CanCollide = false
        box.CanQuery = true
        box.CanTouch = true
        box.Massless = true
        box.Anchored = false
        box.Parent = char

        box.CFrame = hrp.CFrame

        local weld = Instance.new("WeldConstraint")
        weld.Part0 = hrp
        weld.Part1 = box
        weld.Parent = box
    else
        if box.Size ~= size then
            box.Size = size
        end
    end
end

local function removeHitbox(char)
    if not char then return end
    local box = char:FindFirstChild("AcrezHitbox")
    if box then
        box:Destroy()
    end
end

-- ==================== ESP SYSTEM ====================
local function safeRemove(obj)
    if obj then
        pcall(function() obj:Remove() end)
    end
end

local function destroyEsp(player)
    local esp = EspObjects[player]
    if esp then
        safeRemove(esp.Shadow)
        safeRemove(esp.Fill)
        safeRemove(esp.Box)
        safeRemove(esp.Name)
        safeRemove(esp.Distance)
        safeRemove(esp.Leaderstats)
        EspObjects[player] = nil
    end
end

local function createEsp(player)
    if player == LocalPlayer then return end
    if EspObjects[player] then return end

    local esp = {}
    local ok = pcall(function()
        -- Shadow hitam tebal di belakang garis
        esp.Shadow = Drawing.new("Square")
        esp.Shadow.Filled = false
        esp.Shadow.Thickness = 4
        esp.Shadow.Color = Color3.fromRGB(0, 0, 0)
        esp.Shadow.Transparency = 0.85
        esp.Shadow.Visible = false

        -- Fill tipis (di Delta: 0.25 = 25% kelihatan / 75% transparan)
        esp.Fill = Drawing.new("Square")
        esp.Fill.Filled = true
        esp.Fill.Color = Config.EspColor
        esp.Fill.Transparency = 0.25
        esp.Fill.Visible = false

        -- Garis box utama
        esp.Box = Drawing.new("Square")
        esp.Box.Filled = false
        esp.Box.Thickness = 2
        esp.Box.Color = Config.EspColor
        esp.Box.Transparency = 1
        esp.Box.Visible = false

        -- Nama
        esp.Name = Drawing.new("Text")
        esp.Name.Size = 14
        esp.Name.Center = true
        esp.Name.Outline = true
        esp.Name.OutlineColor = Color3.fromRGB(0, 0, 0)
        esp.Name.Color = Color3.fromRGB(255, 255, 255)
        esp.Name.Visible = false

        -- Jarak
        esp.Distance = Drawing.new("Text")
        esp.Distance.Size = 13
        esp.Distance.Center = true
        esp.Distance.Outline = true
        esp.Distance.OutlineColor = Color3.fromRGB(0, 0, 0)
        esp.Distance.Color = Color3.fromRGB(230, 230, 230)
        esp.Distance.Visible = false

        -- Leaderstats
        esp.Leaderstats = Drawing.new("Text")
        esp.Leaderstats.Size = 12
        esp.Leaderstats.Center = true
        esp.Leaderstats.Outline = true
        esp.Leaderstats.OutlineColor = Color3.fromRGB(0, 0, 0)
        esp.Leaderstats.Color = Color3.fromRGB(255, 220, 60)
        esp.Leaderstats.Visible = false
    end)

    if ok then EspObjects[player] = esp else destroyEsp(player) end
end

local function hideEspObjects(esp)
    if not esp then return end
    esp.Shadow.Visible = false
    esp.Fill.Visible = false
    esp.Box.Visible = false
    esp.Name.Visible = false
    esp.Distance.Visible = false
    esp.Leaderstats.Visible = false
end

local function getLeaderstatsText(player)
    local now = os.clock()
    local cache = StatCache[player]
    if cache and (now - cache.time) < 0.25 then return cache.text end

    local ls = player:FindFirstChild("leaderstats")
    local text = ""
    if ls then
        for _, stat in ipairs(ls:GetChildren()) do
            if stat:IsA("ValueBase") then
                text = text .. stat.Name .. ": " .. tostring(stat.Value) .. "  "
            end
        end
    end

    StatCache[player] = { text = text, time = now }
    return text
end

local function updateEsp()
    if not Config.EspEnabled then
        for _, esp in pairs(EspObjects) do hideEspObjects(esp) end
        return
    end

    local cam = Workspace.CurrentCamera
    if not cam then return end
    local viewport = cam.ViewportSize

    -- Ukuran kotak karakter normal (lebar, tinggi, tebal) dalam stud
    local halfW = 2.0
    local halfH = 2.75
    local halfD = 2.0

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            if not EspObjects[player] then createEsp(player) end
            local esp = EspObjects[player]
            if esp then
                local char = player.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")

                if hrp and hrp.Parent then
                    local cf = hrp.CFrame
                    local corners = {
                        cf * Vector3.new(-halfW, -halfH, -halfD),
                        cf * Vector3.new( halfW, -halfH, -halfD),
                        cf * Vector3.new(-halfW,  halfH, -halfD),
                        cf * Vector3.new( halfW,  halfH, -halfD),
                        cf * Vector3.new(-halfW, -halfH,  halfD),
                        cf * Vector3.new( halfW, -halfH,  halfD),
                        cf * Vector3.new(-halfW,  halfH,  halfD),
                        cf * Vector3.new( halfW,  halfH,  halfD),
                    }

                    local minX, minY = math.huge, math.huge
                    local maxX, maxY = -math.huge, -math.huge
                    local valid = true

                    for i = 1, 8 do
                        local vp, onScreen = cam:WorldToViewportPoint(corners[i])
                        if not onScreen and vp.Z <= 0 then
                            valid = false
                            break
                        end
                        if vp.X < minX then minX = vp.X end
                        if vp.X > maxX then maxX = vp.X end
                        if vp.Y < minY then minY = vp.Y end
                        if vp.Y > maxY then maxY = vp.Y end
                    end

                    if valid then
                        local boxW = math.max(maxX - minX, 4)
                        local boxH = math.max(maxY - minY, 8)
                        local centerX = (minX + maxX) * 0.5

                        -- Pastikan masih sekitar layar
                        if maxX >= -50 and minX <= viewport.X + 50 and maxY >= -50 and minY <= viewport.Y + 50 then
                            local pos = Vector2.new(minX, minY)
                            local sz = Vector2.new(boxW, boxH)

                            esp.Shadow.Visible = true
                            esp.Shadow.Position = pos
                            esp.Shadow.Size = sz

                            esp.Fill.Visible = true
                            esp.Fill.Position = pos
                            esp.Fill.Size = sz
                            esp.Fill.Color = Config.EspColor

                            esp.Box.Visible = true
                            esp.Box.Position = pos
                            esp.Box.Size = sz
                            esp.Box.Color = Config.EspColor

                            esp.Name.Visible = Config.ShowName
                            if Config.ShowName then
                                esp.Name.Text = player.DisplayName
                                esp.Name.Position = Vector2.new(centerX, minY - 18)
                            end

                            esp.Distance.Visible = Config.ShowDistance
                            if Config.ShowDistance then
                                local dist = (hrp.Position - cam.CFrame.Position).Magnitude
                                esp.Distance.Text = string.format("%.0f studs", dist)
                                esp.Distance.Position = Vector2.new(centerX, maxY + 2)
                            end

                            esp.Leaderstats.Visible = Config.ShowLeaderstats
                            if Config.ShowLeaderstats then
                                local statText = getLeaderstatsText(player)
                                if statText ~= "" then
                                    esp.Leaderstats.Text = statText
                                    esp.Leaderstats.Position = Vector2.new(centerX, maxY + 16)
                                else
                                    esp.Leaderstats.Visible = false
                                end
                            end
                        else
                            hideEspObjects(esp)
                        end
                    else
                        hideEspObjects(esp)
                    end
                else
                    hideEspObjects(esp)
                end
            end
        end
    end
end

-- ==================== FLOATING UI ====================
local function makeToggle(parent, labelText, defaultState, callback, yPos)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -20, 0, 34)
    row.Position = UDim2.new(0, 10, 0, yPos)
    row.BackgroundTransparency = 1
    row.Parent = parent

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0.65, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = labelText
    label.TextColor3 = Color3.fromRGB(240, 240, 240)
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = row

    local state = defaultState
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 54, 0, 24)
    btn.Position = UDim2.new(1, -54, 0, 5)
    btn.BackgroundColor3 = state and Color3.fromRGB(0, 200, 100) or Color3.fromRGB(80, 80, 80)
    btn.Text = state and "ON" or "OFF"
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 12
    btn.Parent = row

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn

    btn.MouseButton1Click:Connect(function()
        state = not state
        btn.BackgroundColor3 = state and Color3.fromRGB(0, 200, 100) or Color3.fromRGB(80, 80, 80)
        btn.Text = state and "ON" or "OFF"
        callback(state)
    end)
end

local function createUI()
    if ScreenGui then return end

    ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "AcrezEspUI"
    ScreenGui.ResetOnSpawn = false
    ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

    -- Floating Icon (default tengah agak atas, bisa digeser)
    FloatingIcon = Instance.new("TextButton")
    FloatingIcon.Size = UDim2.new(0, 52, 0, 52)
    FloatingIcon.Position = UDim2.new(0.5, -26, 0.12, 0)
    FloatingIcon.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
    FloatingIcon.Text = "AE"
    FloatingIcon.TextColor3 = Color3.fromRGB(0, 255, 200)
    FloatingIcon.Font = Enum.Font.GothamBold
    FloatingIcon.TextSize = 18
    FloatingIcon.AutoButtonColor = false
    FloatingIcon.Active = true
    FloatingIcon.Parent = ScreenGui

    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(1, 0)
    iconCorner.Parent = FloatingIcon

    local iconStroke = Instance.new("UIStroke")
    iconStroke.Color = Color3.fromRGB(0, 255, 200)
    iconStroke.Thickness = 2
    iconStroke.Parent = FloatingIcon

    -- Settings Panel
    SettingsPanel = Instance.new("Frame")
    SettingsPanel.Size = UDim2.new(0, 230, 0, 285)
    SettingsPanel.Position = UDim2.new(0.5, -115, 0.20, 0)
    SettingsPanel.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
    SettingsPanel.BackgroundTransparency = 0.05
    SettingsPanel.BorderSizePixel = 0
    SettingsPanel.Visible = false
    SettingsPanel.Active = true
    SettingsPanel.Parent = ScreenGui

    local panelCorner = Instance.new("UICorner")
    panelCorner.CornerRadius = UDim.new(0, 10)
    panelCorner.Parent = SettingsPanel

    local panelStroke = Instance.new("UIStroke")
    panelStroke.Color = Color3.fromRGB(0, 255, 200)
    panelStroke.Thickness = 1.5
    panelStroke.Parent = SettingsPanel

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 34)
    header.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
    header.BorderSizePixel = 0
    header.Parent = SettingsPanel

    local headerCorner = Instance.new("UICorner")
    headerCorner.CornerRadius = UDim.new(0, 10)
    headerCorner.Parent = header

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -40, 1, 0)
    title.Position = UDim2.new(0, 12, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "AcrezEsp Settings"
    title.TextColor3 = Color3.fromRGB(0, 255, 200)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 28, 0, 28)
    closeBtn.Position = UDim2.new(1, -32, 0, 3)
    closeBtn.BackgroundTransparency = 1
    closeBtn.Text = "X"
    closeBtn.TextColor3 = Color3.fromRGB(255, 90, 90)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 16
    closeBtn.Parent = header
    closeBtn.MouseButton1Click:Connect(function()
        SettingsPanel.Visible = false
    end)

    makeToggle(SettingsPanel, "Hitbox (15 stud)", Config.HitboxEnabled, function(v)
        Config.HitboxEnabled = v
        if not v then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer then removeHitbox(p.Character) end
            end
        end
    end, 42)

    local sizeRow = Instance.new("Frame")
    sizeRow.Size = UDim2.new(1, -20, 0, 34)
    sizeRow.Position = UDim2.new(0, 10, 0, 76)
    sizeRow.BackgroundTransparency = 1
    sizeRow.Parent = SettingsPanel

    local sizeLabel = Instance.new("TextLabel")
    sizeLabel.Size = UDim2.new(0.55, 0, 1, 0)
    sizeLabel.BackgroundTransparency = 1
    sizeLabel.Text = "Hitbox: " .. tostring(Config.HitboxSize)
    sizeLabel.TextColor3 = Color3.fromRGB(240, 240, 240)
    sizeLabel.Font = Enum.Font.GothamMedium
    sizeLabel.TextSize = 13
    sizeLabel.TextXAlignment = Enum.TextXAlignment.Left
    sizeLabel.Parent = sizeRow

    local minusBtn = Instance.new("TextButton")
    minusBtn.Size = UDim2.new(0, 24, 0, 24)
    minusBtn.Position = UDim2.new(1, -54, 0, 5)
    minusBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 68)
    minusBtn.Text = "-"
    minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    minusBtn.Font = Enum.Font.GothamBold
    minusBtn.TextSize = 14
    minusBtn.Parent = sizeRow

    local plusBtn = Instance.new("TextButton")
    plusBtn.Size = UDim2.new(0, 24, 0, 24)
    plusBtn.Position = UDim2.new(1, -26, 0, 5)
    plusBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 68)
    plusBtn.Text = "+"
    plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    plusBtn.Font = Enum.Font.GothamBold
    plusBtn.TextSize = 14
    plusBtn.Parent = sizeRow

    minusBtn.MouseButton1Click:Connect(function()
        Config.HitboxSize = math.max(1, Config.HitboxSize - 1)
        sizeLabel.Text = "Hitbox: " .. tostring(Config.HitboxSize)
    end)
    plusBtn.MouseButton1Click:Connect(function()
        Config.HitboxSize = math.min(40, Config.HitboxSize + 1)
        sizeLabel.Text = "Hitbox: " .. tostring(Config.HitboxSize)
    end)

    makeToggle(SettingsPanel, "ESP Box", Config.EspEnabled, function(v) Config.EspEnabled = v end, 110)
    makeToggle(SettingsPanel, "Distance", Config.ShowDistance, function(v) Config.ShowDistance = v end, 144)
    makeToggle(SettingsPanel, "Nama Pemain", Config.ShowName, function(v) Config.ShowName = v end, 178)
    makeToggle(SettingsPanel, "Leaderstats", Config.ShowLeaderstats, function(v) Config.ShowLeaderstats = v end, 212)

    -- Drag Floating Icon
    local activeIconInput, iconStartPos, iconStartInputPos, iconDragging
    FloatingIcon.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            activeIconInput = input
            iconStartPos = FloatingIcon.Position
            iconStartInputPos = input.Position
            iconDragging = false
        end
    end)

    track(UserInputService.InputChanged:Connect(function(input)
        if activeIconInput and input == activeIconInput then
            local delta = input.Position - iconStartInputPos
            if delta.Magnitude > 8 then iconDragging = true end
            if iconDragging then
                FloatingIcon.Position = UDim2.new(
                    iconStartPos.X.Scale, iconStartPos.X.Offset + delta.X,
                    iconStartPos.Y.Scale, iconStartPos.Y.Offset + delta.Y
                )
            end
        end
    end))

    track(UserInputService.InputEnded:Connect(function(input)
        if activeIconInput and input == activeIconInput then
            if not iconDragging then
                SettingsPanel.Visible = not SettingsPanel.Visible
            end
            activeIconInput = nil
            iconDragging = false
        end
    end))

    -- Drag Panel via Header
    local activePanelInput, panelStartPos, panelStartInputPos
    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            activePanelInput = input
            panelStartPos = SettingsPanel.Position
            panelStartInputPos = input.Position
        end
    end)

    track(UserInputService.InputChanged:Connect(function(input)
        if activePanelInput and input == activePanelInput then
            local delta = input.Position - panelStartInputPos
            SettingsPanel.Position = UDim2.new(
                panelStartPos.X.Scale, panelStartPos.X.Offset + delta.X,
                panelStartPos.Y.Scale, panelStartPos.Y.Offset + delta.Y
            )
        end
    end))

    track(UserInputService.InputEnded:Connect(function(input)
        if activePanelInput and input == activePanelInput then activePanelInput = nil end
    end))
end

-- ==================== EVENT PEMAIN ====================
local function onCharacterAdded(player)
    if player == LocalPlayer then return end
    task.spawn(function()
        local char = player.Character or player.CharacterAdded:Wait()
        char:WaitForChild("HumanoidRootPart", 5)
        if Config.HitboxEnabled then
            applyHitbox(player)
        end
    end)
end

for _, player in ipairs(Players:GetPlayers()) do
    if player ~= LocalPlayer then
        track(player.CharacterAdded:Connect(function() onCharacterAdded(player) end))
        if player.Character then onCharacterAdded(player) end
    end
end

track(Players.PlayerAdded:Connect(function(player)
    if player ~= LocalPlayer then
        track(player.CharacterAdded:Connect(function() onCharacterAdded(player) end))
    end
end))

track(Players.PlayerRemoving:Connect(function(player)
    destroyEsp(player)
    StatCache[player] = nil
end))

-- ==================== MAIN LOOP ====================
createUI()

track(RunService.RenderStepped:Connect(function()
    updateEsp()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            if Config.HitboxEnabled then
                applyHitbox(player)
            else
                removeHitbox(player.Character)
            end
        end
    end
end))

-- Cleanup jika loadstring dijalankan ulang
_G._AcrezEspCleanup = function()
    for _, conn in ipairs(ActiveConnections) do
        pcall(function() conn:Disconnect() end)
    end
    for _, esp in pairs(EspObjects) do
        safeRemove(esp.Shadow)
        safeRemove(esp.Fill)
        safeRemove(esp.Box)
        safeRemove(esp.Name)
        safeRemove(esp.Distance)
        safeRemove(esp.Leaderstats)
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then removeHitbox(player.Character) end
    end
    if ScreenGui then pcall(function() ScreenGui:Destroy() end) end
end
