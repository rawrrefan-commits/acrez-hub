--[[
    AcrezEsp v4 | Mobile Optimized | Delta Executor Support
    Repo: rawrrefan-commits/acrez-hub
    File: AcrezEsp.lua
]]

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
local EspData = {}
local StatCache = {}
local Connections = {}
local ScreenGui, FloatingIcon, SettingsPanel

local function track(conn)
    table.insert(Connections, conn)
    return conn
end

-- ==================== HITBOX (PART TERPISAH, HRP ASLI AMAN) ====================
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
        box.CastShadow = false
        box.Parent = char

        box.CFrame = hrp.CFrame

        local weld = Instance.new("WeldConstraint")
        weld.Part0 = hrp
        weld.Part1 = box
        weld.Parent = box
    elseif box.Size ~= size then
        box.Size = size
    end
end

local function removeHitbox(char)
    if not char then return end
    local box = char:FindFirstChild("AcrezHitbox")
    if box then box:Destroy() end
end

-- ==================== ESP (BILLBOARD GUI — PASTI NEMPEL PLAYER) ====================
local function destroyEsp(player)
    local d = EspData[player]
    if d then
        if d.boxGui then d.boxGui:Destroy() end
        if d.infoGui then d.infoGui:Destroy() end
        EspData[player] = nil
    end
end

local function buildEsp(player)
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local head = char and char:FindFirstChild("Head")
    if not (hrp and head) then return end

    local d = EspData[player]
    if d and d.char == char then return end
    if d then destroyEsp(player) end

    local data = { char = char, lastSize = Config.HitboxSize }

    -- BOX: billboard di HRP, ukuran = ukuran hitbox (stud), selalu di tengah player
    local boxGui = Instance.new("BillboardGui")
    boxGui.Name = "AcrezEspBox"
    boxGui.Adornee = hrp
    boxGui.AlwaysOnTop = true
    boxGui.LightInfluence = 0
    boxGui.MaxDistance = 100000
    boxGui.Size = UDim2.fromScale(Config.HitboxSize, Config.HitboxSize)
    boxGui.Parent = hrp

    local shadowFrame = Instance.new("Frame")
    shadowFrame.Size = UDim2.new(1, 4, 1, 4)
    shadowFrame.Position = UDim2.new(0, -2, 0, -2)
    shadowFrame.BackgroundTransparency = 1
    shadowFrame.Parent = boxGui

    local shadowStroke = Instance.new("UIStroke")
    shadowStroke.Color = Color3.fromRGB(0, 0, 0)
    shadowStroke.Thickness = 3
    shadowStroke.Parent = shadowFrame

    local mainFrame = Instance.new("Frame")
    mainFrame.Size = UDim2.fromScale(1, 1)
    mainFrame.BackgroundTransparency = 1
    mainFrame.Parent = boxGui

    local mainStroke = Instance.new("UIStroke")
    mainStroke.Color = Config.EspColor
    mainStroke.Thickness = 2
    mainStroke.Parent = mainFrame

    -- INFO: billboard di atas kepala (nama, jarak, leaderstats)
    local infoGui = Instance.new("BillboardGui")
    infoGui.Name = "AcrezEspInfo"
    infoGui.Adornee = head
    infoGui.AlwaysOnTop = true
    infoGui.LightInfluence = 0
    infoGui.MaxDistance = 100000
    infoGui.Size = UDim2.new(0, 240, 0, 1) -- ukuran piksel tetap, tidak mengecil saat jauh
    infoGui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
    infoGui.Parent = head

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.AnchorPoint = Vector2.new(0.5, 1)
    label.Position = UDim2.new(0.5, 0, 0.5, 0)
    label.Size = UDim2.new(0, 0, 0, 0)
    label.AutomaticSize = Enum.AutomaticSize.XY
    label.RichText = true
    label.Font = Enum.Font.GothamBold
    label.TextSize = 15
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.Text = ""
    label.TextXAlignment = Enum.TextXAlignment.Center
    label.Parent = infoGui

    local textStroke = Instance.new("UIStroke")
    textStroke.Color = Color3.fromRGB(0, 0, 0)
    textStroke.Thickness = 2
    textStroke.Parent = label

    data.boxGui = boxGui
    data.mainStroke = mainStroke
    data.infoGui = infoGui
    data.infoLabel = label

    EspData[player] = data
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

local function updateEsp()
    local cam = Workspace.CurrentCamera
    local localHrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            buildEsp(player)
            local d = EspData[player]
            if d then
                if d.boxGui then
                    d.boxGui.Enabled = Config.EspEnabled
                    if d.lastSize ~= Config.HitboxSize then
                        d.lastSize = Config.HitboxSize
                        d.boxGui.Size = UDim2.fromScale(Config.HitboxSize, Config.HitboxSize)
                    end
                    d.mainStroke.Color = Config.EspColor
                end

                if d.infoGui then
                    d.infoGui.Enabled = Config.EspEnabled
                end

                if Config.EspEnabled and d.infoLabel then
                    local char = player.Character
                    local hrp = char and char:FindFirstChild("HumanoidRootPart")
                    if hrp then
                        local lines = {}

                        if Config.ShowLeaderstats then
                            local lsText = getLeaderstatsText(player)
                            if lsText ~= "" then
                                table.insert(lines, string.format('<font color="#FFD700">%s</font>', lsText))
                            end
                        end

                        if Config.ShowDistance then
                            local dist = 0
                            if localHrp then
                                dist = (hrp.Position - localHrp.Position).Magnitude
                            elseif cam then
                                dist = (hrp.Position - cam.CFrame.Position).Magnitude
                            end
                            table.insert(lines, string.format('<font color="#DDDDDD">%d studs</font>', math.floor(dist + 0.5)))
                        end

                        if Config.ShowName then
                            table.insert(lines, string.format('<font color="#FFFFFF">%s</font>', player.DisplayName))
                        end

                        d.infoLabel.Text = table.concat(lines, "\n")
                    end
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

    -- Floating Icon (tengah agak atas, bisa digeser)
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
    for _, conn in ipairs(Connections) do
        pcall(function() conn:Disconnect() end)
    end
    Connections = {}
    for player in pairs(EspData) do
        destroyEsp(player)
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then removeHitbox(player.Character) end
    end
    if ScreenGui then pcall(function() ScreenGui:Destroy() end) end
    ScreenGui = nil
    FloatingIcon = nil
    SettingsPanel = nil
end
