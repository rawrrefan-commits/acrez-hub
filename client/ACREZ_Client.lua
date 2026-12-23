-- ACREZ HUB | Client ESP + Mobile UI
-- Pasang sebagai LocalScript di StarterPlayerScripts untuk game milik sendiri.
-- Visual ESP hanya untuk karakter yang direplikasi ke client.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local CONFIG = {
    Box = true,
    Name = true,
    Distance = true,
    Leaderstats = true,
    UpdateRate = 0.15,
}

local old = PlayerGui:FindFirstChild("ACREZ_HUB")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "ACREZ_HUB"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = PlayerGui

local purple = Color3.fromRGB(174, 119, 255)
local dark = Color3.fromRGB(20, 16, 31)
local panel = Color3.fromRGB(34, 27, 49)

local function corner(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 10)
    c.Parent = obj
end

local floating = Instance.new("TextButton")
floating.Name = "FloatingButton"
floating.Size = UDim2.fromOffset(54, 54)
floating.Position = UDim2.new(0, 18, 0.45, 0)
floating.BackgroundColor3 = panel
floating.Text = "A"
floating.TextColor3 = Color3.new(1,1,1)
floating.TextSize = 25
floating.Font = Enum.Font.GothamBold
floating.Parent = gui
corner(floating, 18)
local fs = Instance.new("UIStroke", floating)
fs.Color = purple
fs.Thickness = 2

local window = Instance.new("Frame")
window.Size = UDim2.fromOffset(285, 300)
window.Position = UDim2.new(0.5, -142, 0.5, -150)
window.BackgroundColor3 = dark
window.Visible = false
window.Parent = gui
corner(window, 14)
local ws = Instance.new("UIStroke", window)
ws.Color = purple
ws.Thickness = 1.5

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 42)
title.Position = UDim2.fromOffset(12, 0)
title.BackgroundTransparency = 1
title.Text = "ACREZ HUB"
title.TextColor3 = Color3.new(1,1,1)
title.TextSize = 18
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = window

local close = Instance.new("TextButton")
close.Size = UDim2.fromOffset(32, 30)
close.Position = UDim2.new(1, -42, 0, 6)
close.BackgroundColor3 = Color3.fromRGB(75, 43, 99)
close.Text = "×"
close.TextColor3 = Color3.new(1,1,1)
close.TextSize = 22
close.Font = Enum.Font.GothamBold
close.Parent = window
corner(close, 8)
close.MouseButton1Click:Connect(function() window.Visible = false end)
floating.MouseButton1Click:Connect(function() window.Visible = not window.Visible end)

-- Drag window using touch or mouse
local dragging, dragInput, dragStart, startPos
title.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = window.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
title.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and input == dragInput then
        local delta = input.Position - dragStart
        window.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

local list = Instance.new("Frame")
list.Position = UDim2.fromOffset(12, 52)
list.Size = UDim2.new(1, -24, 1, -62)
list.BackgroundTransparency = 1
list.Parent = window
local layout = Instance.new("UIListLayout", list)
layout.Padding = UDim.new(0, 8)

local function makeToggle(label, key)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 38)
    b.BackgroundColor3 = panel
    b.TextColor3 = Color3.new(1,1,1)
    b.TextSize = 13
    b.Font = Enum.Font.GothamMedium
    b.Parent = list
    corner(b, 8)

    local function refresh()
        b.Text = label .. "     " .. (CONFIG[key] and "ON" or "OFF")
        b.BackgroundColor3 = CONFIG[key] and Color3.fromRGB(67, 42, 95) or panel
    end
    b.MouseButton1Click:Connect(function()
        CONFIG[key] = not CONFIG[key]
        refresh()
    end)
    refresh()
end

makeToggle("Box ESP", "Box")
makeToggle("Player Name", "Name")
makeToggle("Distance", "Distance")
makeToggle("Leaderstats", "Leaderstats")

local info = Instance.new("TextLabel")
info.Size = UDim2.new(1, 0, 0, 30)
info.BackgroundTransparency = 1
info.Text = "ACREZ • Client visual tools"
info.TextColor3 = Color3.fromRGB(175, 160, 195)
info.TextSize = 10
info.Font = Enum.Font.Gotham
info.Parent = list

local drawings = {}

local function removeESP(player)
    local data = drawings[player]
    if data then
        if data.box then data.box:Destroy() end
        if data.billboard then data.billboard:Destroy() end
        drawings[player] = nil
    end
end

local function getStatsText(player)
    local folder = player:FindFirstChild("leaderstats")
    if not folder then return "" end
    local values = {}
    for _, stat in ipairs(folder:GetChildren()) do
        if stat:IsA("ValueBase") then
            table.insert(values, stat.Name .. ": " .. tostring(stat.Value))
        end
    end
    return table.concat(values, " | ")
end

local function addESP(player)
    if player == LocalPlayer or drawings[player] then return end
    local character = player.Character
    if not character then return end
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local box = Instance.new("BoxHandleAdornment")
    box.Name = "ACREZ_Box"
    box.Adornee = root
    box.Size = Vector3.new(4, 6, 2)
    box.AlwaysOnTop = true
    box.ZIndex = 5
    box.Transparency = 0.55
    box.Color3 = purple
    box.Parent = gui

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "ACREZ_Info"
    billboard.Adornee = root
    billboard.Size = UDim2.fromOffset(220, 62)
    billboard.StudsOffset = Vector3.new(0, 4, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = gui

    local text = Instance.new("TextLabel")
    text.Name = "Info"
    text.Size = UDim2.fromScale(1, 1)
    text.BackgroundTransparency = 1
    text.TextColor3 = Color3.new(1,1,1)
    text.TextStrokeTransparency = 0.25
    text.TextSize = 12
    text.Font = Enum.Font.GothamBold
    text.TextWrapped = true
    text.Parent = billboard

    drawings[player] = {box = box, billboard = billboard, text = text}
end

local function refreshPlayer(player)
    if player == LocalPlayer then return end
    if not player.Character then removeESP(player); return end
    local root = player.Character:FindFirstChild("HumanoidRootPart")
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not root then removeESP(player); return end
    if not drawings[player] then addESP(player) end
    local d = drawings[player]
    if not d then return end

    d.box.Visible = CONFIG.Box
    local distance = myRoot and math.floor((myRoot.Position - root.Position).Magnitude) or 0
    local lines = {}
    if CONFIG.Name then table.insert(lines, player.DisplayName .. " (@" .. player.Name .. ")") end
    if CONFIG.Distance then table.insert(lines, tostring(distance) .. " studs") end
    if CONFIG.Leaderstats then
        local stats = getStatsText(player)
        if stats ~= "" then table.insert(lines, stats) end
    end
    d.text.Text = table.concat(lines, "\n")
    d.billboard.Enabled = CONFIG.Name or CONFIG.Distance or CONFIG.Leaderstats
end

local function watchPlayer(player)
    if player == LocalPlayer then return end
    player.CharacterAdded:Connect(function()
        task.wait(0.8)
        addESP(player)
    end)
    player.CharacterRemoving:Connect(function()
        removeESP(player)
    end)
    if player.Character then addESP(player) end
end

for _, p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(removeESP)

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
    elapsed += dt
    if elapsed < CONFIG.UpdateRate then return end
    elapsed = 0
    for _, p in ipairs(Players:GetPlayers()) do
        refreshPlayer(p)
    end
end)

