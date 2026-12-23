--[[
    AcrezEsp v7 | Mobile Optimized | Delta Executor Support
    Repo: rawrrefan-commits/acrez-hub
    File: AcrezEsp.lua
]]

if _G._AcrezEspCleanup then pcall(_G._AcrezEspCleanup) end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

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
local EspData = {}
local StatCache = {}
local Connections = {}
local ScreenGui, FloatingIcon, SettingsPanel
local HitboxFolder

local function track(conn)
    table.insert(Connections, conn)
    return conn
end

-- Bersih-bersih sisa script lama
for _, p in ipairs(Players:GetPlayers()) do
    local char = p.Character
    if char then
        for _, name in ipairs({"AcrezEspInfo", "AcrezEspBox", "AcrezHitbox"}) do
            local inst = char:FindFirstChild(name, true)
            if inst then pcall(function() inst:Destroy() end) end
        end
    end
end
pcall(function()
    local oldGui = PlayerGui:FindFirstChild("AcrezEspUI")
    if oldGui then oldGui:Destroy() end
end)
pcall(function()
    local oldFolder = Workspace:FindFirstChild("AcrezHitboxes")
    if oldFolder then oldFolder:Destroy() end
end)

HitboxFolder = Instance.new("Folder")
HitboxFolder.Name = "AcrezHitboxes"
HitboxFolder.Parent = Workspace

-- ==================== ESP + HITBOX (SATU UNIT PER PLAYER) ====================
local function destroyEsp(player)
    local d = EspData[player]
    if d then
        if d.box then pcall(function() d.box:Destroy() end) end
        EspData[player] = nil
    end
end

local function ensureEsp(player)
    if player == LocalPlayer then return nil end

    if not HitboxFolder or not HitboxFolder.Parent then
        HitboxFolder = Instance.new("Folder")
        HitboxFolder.Name = "AcrezHitboxes"
        HitboxFolder.Parent = Workspace
    end

    local d = EspData[player]
    if d and d.box and d.box.Parent and d.box:FindFirstChild("Info") then
        return d
    end
    if d then destroyEsp(player) end

    local ok, err = pcall(function()
        local box = Instance.new("Part")
        box.Name = "AcrezHitbox_" .. player.Name
        box.Anchored = true
        box.CanCollide = false
        box.CanQuery = true
        box.CanTouch = true
        box.Massless = true
        box.CastShadow = false
        box.Material = Enum.Material.SmoothPlastic
        box.Color = Config.EspColor
        box.Transparency = 1
        box.Size = Vector3.new(Config.HitboxSize, Config.HitboxSize, Config.HitboxSize)
        box.Parent = HitboxFolder

        -- Highlight outline (dipcall biar aman kalau versi Roblox beda)
        pcall(function()
            local hl = Instance.new("Highlight")
            hl.Name = "AcrezHL"
            hl.Adornee = box
            hl.FillTransparency = 1
            hl.FillColor = Config.EspColor
            hl.OutlineColor = Config.EspColor
            hl.OutlineSize = 3
            pcall(function()
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            end)
            hl.Parent = box
        end)

        -- BillboardGui di-parent KE PART (bukan ScreenGui!) → pasti render & anti-culled
        local bg = Instance.new("BillboardGui")
        bg.Name = "Info"
        bg.Adornee = box
        bg.AlwaysOnTop = true
        bg.LightInfluence = 0
        bg.MaxDistance = 1e9
        bg.Size = UDim2.new(0, 300, 0, 60)
        bg.StudsOffsetWorldSpace = Vector3.new(0, Config.HitboxSize / 2 + 2, 0)
        bg.Parent = box

        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Size = UDim2.new(1, 0, 1, 0)
        label.Position = UDim2.new(0, 0, 0, 0)
        label.RichText = true
        label.Font = Enum.Font.GothamBold
        label.TextSize = 15
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextXAlignment = Enum.TextXAlignment.Center
        label.TextYAlignment = Enum.TextYAlignment.Center
        label.Text = ""
        label.TextStrokeTransparency = 0
        label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        label.Parent = bg

        pcall(function()
            local st = Instance.new("UIStroke")
            st.Color = Color3.fromRGB(0, 0, 0)
            st.Thickness = 2
            st.Parent = label
        end)

        EspData[player] = { box = box, bg = bg, label = label }
    end)

    if not ok then
        warn("[AcrezEsp] ensureEsp error: " .. tostring(err))
        return nil
    end
    return EspData[player]
end

local function getLeaderstatsText(player)
    local now = os.clock()
    local cache = StatCache[player]
    if cache and (now - cache.time) < 0.25 then return cache.text end

    local ls = player:FindFirstChild("leaderstats")
    local parts = {}
    if ls then
        for _, stat in ipairs(ls:GetChildren()) do
            if stat:IsA("ValueBase") then
                table.insert(parts, stat.Name .. ": " .. tostring(stat.Value))
            end
        end
    end
    local text = table.concat(parts, "  ")
    StatCache[player] = { text = text, time = now }
    return text
end

local function escapeRich(s)
    return (tostring(s):gsub("[<>]", ""))
end

-- ==================== MAIN UPDATE ====================
local function updateAll()
    local cam = Workspace.CurrentCamera
    local localHrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local size = Config.HitboxSize
    local sizeVec = Vector3.new(size, size, size)
    local color = Config.EspColor

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            pcall(function()
                local d = ensureEsp(player)
                if not d then return end

                local char = player.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")

                if hrp then
                    d.box.CFrame = hrp.CFrame
                    if d.box.Size ~= sizeVec then d.box.Size = sizeVec end
                    d.box.Color = color

                    local hl = d.box:FindFirstChild("AcrezHL")
                    if hl then
                        hl.FillColor = color
                        hl.OutlineColor = color
                    end

                    if Config.HitboxEnabled then
                        d.box.Transparency = 0.55
                        d.box.CanQuery = true
                        d.box.CanTouch = true
                    else
                        d.box.Transparency = 1
                        d.box.CanQuery = false
                        d.box.CanTouch = false
                    end
                    d.box.CanCollide = false

                    d.bg.Enabled = Config.EspEnabled
                    d.bg.StudsOffsetWorldSpace = Vector3.new(
                        0,
                        (Config.HitboxEnabled and (size / 2) or 3) + 2,
                        0
                    )

                    if Config.EspEnabled then
                        local lines = {}

                        if Config.ShowLeaderstats then
                            local lsText = getLeaderstatsText(player)
                            if lsText ~= "" then
                                table.insert(lines, string.format(
                                    '<font color="#FFD700">%s</font>',
                                    escapeRich(lsText)
                                ))
                            end
                        end

                        if Config.ShowDistance then
                            local dist = 0
                            if localHrp then
                                dist = (hrp.Position - localHrp.Position).Magnitude
                            elseif cam then
                                dist = (hrp.Position - cam.CFrame.Position).Magnitude
                            end
                            table.insert(lines, string.format(
                                '<font color="#FFFFFF">%d studs</font>',
                                math.floor(dist + 0.5)
                            ))
                        end

                        if Config.ShowName then
                            table.insert(lines, string.format(
                                '<font color="#00FFC8">%s</font>',
                                escapeRich(player.DisplayName)
                            ))
                        end

                        d.label.Text = table.concat(lines, "\n")
                    end
                else
                    d.box.Transparency = 1
                    d.box.CanQuery = false
                    d.box.CanTouch = false
                    d.bg.Enabled = false
                end
            end)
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
    ScreenGui.Parent = PlayerGui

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

    SettingsPanel = Instance.new("Frame")
    SettingsPanel.Size = UDim2.new(0, 230, 0, 250)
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

    makeToggle(SettingsPanel, "Hitbox (visible)", Config.HitboxEnabled, function(v)
        Config.HitboxEnabled = v
    end, 42)

    local sizeRow = Instance.new("Frame")
    sizeRow.Size = UDim2.new(1, -20, 0, 34)
    sizeRow.Position = UDim2.new(0, 10, 0, 76)
    sizeRow.BackgroundTransparency = 1
    sizeRow.Parent = SettingsPanel

    local sizeLabel = Instance.new("TextLabel")
    sizeLabel.Size = UDim2.new(0.55, 0, 1, 0)
    sizeLabel.BackgroundTransparency = 1
    sizeLabel.Text = "Ukuran: " .. tostring(Config.HitboxSize)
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
        sizeLabel.Text = "Ukuran: " .. tostring(Config.HitboxSize)
    end)
    plusBtn.MouseButton1Click:Connect(function()
        Config.HitboxSize = math.min(40, Config.HitboxSize + 1)
        sizeLabel.Text = "Ukuran: " .. tostring(Config.HitboxSize)
    end)

    makeToggle(SettingsPanel, "ESP Info", Config.EspEnabled, function(v) Config.EspEnabled = v end, 110)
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

-- ==================== EVENT ====================
track(Players.PlayerRemoving:Connect(function(player)
    destroyEsp(player)
    StatCache[player] = nil
end))

-- ==================== MAIN LOOP ====================
createUI()

track(RunService.RenderStepped:Connect(function()
    updateAll()
end))

_G._AcrezEspCleanup = function()
    for _, conn in ipairs(Connections) do
        pcall(function() conn:Disconnect() end)
    end
    Connections = {}
    for player in pairs(EspData) do
        destroyEsp(player)
    end
    if HitboxFolder then pcall(function() HitboxFolder:Destroy() end) end
    if ScreenGui then pcall(function() ScreenGui:Destroy() end) end
    ScreenGui = nil
    FloatingIcon = nil
    SettingsPanel = nil
    HitboxFolder = nil
end
