-- AcrezEsp | Support Delta Executor | Mobile Optimized
-- GitHub: rawwrefan-commits/AcrezEsp

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

-- Konfigurasi Default
local Config = {
    HitboxEnabled = true,
    HitboxSize = 15,
    EspEnabled = true,
    ShowDistance = true,
    ShowName = true,
    ShowLeaderstats = true,
    EspColor = Color3.fromRGB(0, 255, 100),
}

-- Variabel Internal
local EspObjects = {}
local HitboxOriginalSizes = {}
local ScreenGui = nil
local MainFrame = nil

-- [1] ANTI-BAN SEDERHANA
local function applyAntiBan()
    local success, err = pcall(function()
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
    if not success then
        warn("[AcrezEsp] Anti-Ban gagal diterapkan: " .. tostring(err))
    end
end
applyAntiBan()

-- [2] FUNGSI HITBOX
local function applyHitbox(player)
    if not Config.HitboxEnabled then return end
    local char = player.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    if not HitboxOriginalSizes[player] then
        HitboxOriginalSizes[player] = hrp.Size
    end
    hrp.Size = Vector3.new(Config.HitboxSize, Config.HitboxSize, Config.HitboxSize)
    hrp.Transparency = 0.5
    hrp.CanCollide = false
end

local function resetHitbox(player)
    local char = player.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hrp and HitboxOriginalSizes[player] then
        hrp.Size = HitboxOriginalSizes[player]
        hrp.Transparency = 0
    end
end

-- [3] FUNGSI ESP (Box, Distance, Name, Leaderstats)
local function createEsp(player)
    if player == LocalPlayer then return end
    if EspObjects[player] then return end

    local esp = {}
    esp.Box = Drawing.new("Square")
    esp.Box.Thickness = 1
    esp.Box.Color = Config.EspColor
    esp.Box.Filled = false
    esp.Box.Transparency = 1

    esp.Name = Drawing.new("Text")
    esp.Name.Size = 14
    esp.Name.Center = true
    esp.Name.Outline = true
    esp.Name.Color = Color3.fromRGB(255, 255, 255)

    esp.Distance = Drawing.new("Text")
    esp.Distance.Size = 12
    esp.Distance.Center = true
    esp.Distance.Outline = true
    esp.Distance.Color = Color3.fromRGB(200, 200, 200)

    esp.Leaderstats = Drawing.new("Text")
    esp.Leaderstats.Size = 12
    esp.Leaderstats.Center = true
    esp.Leaderstats.Outline = true
    esp.Leaderstats.Color = Color3.fromRGB(255, 215, 0)

    EspObjects[player] = esp
end

local function updateEsp()
    if not Config.EspEnabled then
        for _, esp in pairs(EspObjects) do
            esp.Box:Remove(); esp.Name:Remove(); esp.Distance:Remove(); esp.Leaderstats:Remove()
        end
        table.clear(EspObjects)
        return
    end

    for _, player in pairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        if not EspObjects[player] then createEsp(player) end
        local esp = EspObjects[player]
        if not esp then continue end

        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local head = char and char:FindFirstChild("Head")
        if not (hrp and head) then
            esp.Box.Visible = false; esp.Name.Visible = false; esp.Distance.Visible = false; esp.Leaderstats.Visible = false
            continue
        end

        local vector, onScreen = workspace.CurrentCamera:WorldToViewportPoint(hrp.Position)
        if not onScreen then
            esp.Box.Visible = false; esp.Name.Visible = false; esp.Distance.Visible = false; esp.Leaderstats.Visible = false
            continue
        end

        local headPos = workspace.CurrentCamera:WorldToViewportPoint(head.Position)
        local height = math.abs(headPos.Y - vector.Y) * 1.5
        local width = height / 2
        local topLeft = Vector2.new(vector.X - width / 2, vector.Y - height / 2)
        local bottomRight = topLeft + Vector2.new(width, height)

        esp.Box.Visible = true
        esp.Box.From = topLeft
        esp.Box.To = bottomRight

        esp.Name.Visible = Config.ShowName
        esp.Name.Position = Vector2.new(vector.X, topLeft.Y - 18)
        esp.Name.Text = player.Name

        esp.Distance.Visible = Config.ShowDistance
        esp.Distance.Position = Vector2.new(vector.X, bottomRight.Y + 2)
        local dist = (hrp.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
        esp.Distance.Text = string.format("%.1f studs", dist)

        esp.Leaderstats.Visible = Config.ShowLeaderstats
        if Config.ShowLeaderstats then
            local ls = player:FindFirstChild("leaderstats")
            if ls then
                local text = ""
                for _, stat in pairs(ls:GetChildren()) do
                    if stat:IsA("IntValue") or stat:IsA("StringValue") then
                        text = text .. stat.Name .. ": " .. tostring(stat.Value) .. " | "
                    end
                end
                esp.Leaderstats.Text = text
                esp.Leaderstats.Position = Vector2.new(vector.X, bottomRight.Y + 16)
            else
                esp.Leaderstats.Visible = false
            end
        end
    end
end

-- [4] FLOATING UI (Dapat Digeser)
local function createUI()
    if ScreenGui then return end
    ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "AcrezEspUI"
    ScreenGui.ResetOnSpawn = false
    ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

    MainFrame = Instance.new("Frame")
    MainFrame.Size = UDim2.new(0, 220, 0, 280)
    MainFrame.Position = UDim2.new(0.5, -110, 0.15, 0) -- Tengah agak atas
    MainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    MainFrame.BackgroundTransparency = 0.1
    MainFrame.BorderSizePixel = 0
    MainFrame.Active = true
    MainFrame.Parent = ScreenGui

    local UICorner = Instance.new("UICorner")
    UICorner.CornerRadius = UDim.new(0, 10)
    UICorner.Parent = MainFrame

    -- Title Bar (Area Drag)
    local TitleBar = Instance.new("Frame")
    TitleBar.Size = UDim2.new(1, 0, 0, 35)
    TitleBar.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    TitleBar.BorderSizePixel = 0
    TitleBar.Parent = MainFrame

    local TitleCorner = Instance.new("UICorner")
    TitleCorner.CornerRadius = UDim.new(0, 10)
    TitleCorner.Parent = TitleBar

    local Title = Instance.new("TextLabel")
    Title.Size = UDim2.new(1, -40, 1, 0)
    Title.Position = UDim2.new(0, 10, 0, 0)
    Title.BackgroundTransparency = 1
    Title.Text = "AcrezEsp"
    Title.TextColor3 = Color3.fromRGB(255, 255, 255)
    Title.Font = Enum.Font.GothamBold
    Title.TextSize = 16
    Title.TextXAlignment = Enum.TextXAlignment.Left
    Title.Parent = TitleBar

    local CloseBtn = Instance.new("TextButton")
    CloseBtn.Size = UDim2.new(0, 30, 0, 30)
    CloseBtn.Position = UDim2.new(1, -35, 0, 2)
    CloseBtn.BackgroundTransparency = 1
    CloseBtn.Text = "X"
    CloseBtn.TextColor3 = Color3.fromRGB(255, 100, 100)
    CloseBtn.Font = Enum.Font.GothamBold
    CloseBtn.TextSize = 18
    CloseBtn.Parent = TitleBar
    CloseBtn.MouseButton1Click:Connect(function()
        MainFrame.Visible = false
    end)

    -- Tombol Floating Kecil untuk Membuka UI kembali
    local FloatingBtn = Instance.new("TextButton")
    FloatingBtn.Size = UDim2.new(0, 50, 0, 50)
    FloatingBtn.Position = UDim2.new(0, 20, 0.5, 0)
    FloatingBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    FloatingBtn.Text = "AE"
    FloatingBtn.TextColor3 = Color3.fromRGB(0, 255, 100)
    FloatingBtn.Font = Enum.Font.GothamBold
    FloatingBtn.TextSize = 18
    FloatingBtn.Parent = ScreenGui
    FloatingBtn.MouseButton1Click:Connect(function()
        MainFrame.Visible = true
    end)

    -- Konten UI
    local function createToggle(text, initial, callback)
        local Frame = Instance.new("Frame")
        Frame.Size = UDim2.new(1, -20, 0, 35)
        Frame.Position = UDim2.new(0, 10, 0, 40)
        Frame.BackgroundTransparency = 1
        Frame.Parent = MainFrame

        local Label = Instance.new("TextLabel")
        Label.Size = UDim2.new(0.6, 0, 1, 0)
        Label.BackgroundTransparency = 1
        Label.Text = text
        Label.TextColor3 = Color3.fromRGB(255, 255, 255)
        Label.Font = Enum.Font.Gotham
        Label.TextSize = 14
        Label.TextXAlignment = Enum.TextXAlignment.Left
        Label.Parent = Frame

        local ToggleBtn = Instance.new("TextButton")
        ToggleBtn.Size = UDim2.new(0, 50, 0, 25)
        ToggleBtn.Position = UDim2.new(0.7, 0, 0, 5)
        ToggleBtn.BackgroundColor3 = initial and Color3.fromRGB(0, 200, 100) or Color3.fromRGB(100, 100, 100)
        ToggleBtn.Text = initial and "ON" or "OFF"
        ToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        ToggleBtn.Font = Enum.Font.GothamBold
        ToggleBtn.TextSize = 12
        ToggleBtn.Parent = Frame

        ToggleBtn.MouseButton1Click:Connect(function()
            initial = not initial
            ToggleBtn.BackgroundColor3 = initial and Color3.fromRGB(0, 200, 100) or Color3.fromRGB(100, 100, 100)
            ToggleBtn.Text = initial and "ON" or "OFF"
            callback(initial)
        end)
    end

    createToggle("Hitbox (15 stud)", Config.HitboxEnabled, function(v) Config.HitboxEnabled = v end)
    createToggle("ESP Box", Config.EspEnabled, function(v) Config.EspEnabled = v end)
    createToggle("Distance", Config.ShowDistance, function(v) Config.ShowDistance = v end)
    createToggle("Name", Config.ShowName, function(v) Config.ShowName = v end)
    createToggle("Leaderstats", Config.ShowLeaderstats, function(v) Config.ShowLeaderstats = v end)

    -- Drag Functionality
    local dragging, dragInput, dragStart, startPos
    TitleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = MainFrame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    TitleBar.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- [5] INISIALISASI & EVENT
local function onCharacterAdded(player)
    if player == LocalPlayer then return end
    task.wait(0.5)
    applyHitbox(player)
end

for _, player in pairs(Players:GetPlayers()) do
    if player ~= LocalPlayer then
        player.CharacterAdded:Connect(function() onCharacterAdded(player) end)
        if player.Character then onCharacterAdded(player) end
    end
end

Players.PlayerAdded:Connect(function(player)
    if player ~= LocalPlayer then
        player.CharacterAdded:Connect(function() onCharacterAdded(player) end)
    end
end)

Players.PlayerRemoving:Connect(function(player)
    if EspObjects[player] then
        for _, obj in pairs(EspObjects[player]) do obj:Remove() end
        EspObjects[player] = nil
    end
    HitboxOriginalSizes[player] = nil
end)

-- Loop Utama
createUI()

RunService.RenderStepped:Connect(function()
    updateEsp()
    if Config.HitboxEnabled then
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then applyHitbox(player) end
        end
    else
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then resetHitbox(player) end
        end
    end
end)

-- Loadstring untuk GitHub (Contoh)
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/rawwrefan-commits/AcrezEsp/main/AcrezEsp.lua"))()
