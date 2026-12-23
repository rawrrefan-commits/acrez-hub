-- ACREZ HUB | Server-side hitbox part
-- HANYA untuk game milik sendiri. Pasang sebagai Script di ServerScriptService.
-- Membuat part hitbox server-side yang dapat dipakai sistem combat milik game.
-- Tidak otomatis membuat senjata/serangan game memakai part ini.

local Players = game:GetService("Players")

local HITBOX_SIZE = Vector3.new(15, 15, 15)

local function setupCharacter(character)
    local root = character:WaitForChild("HumanoidRootPart", 10)
    if not root then return end

    local old = character:FindFirstChild("ACREZ_Hitbox")
    if old then old:Destroy() end

    local hitbox = Instance.new("Part")
    hitbox.Name = "ACREZ_Hitbox"
    hitbox.Size = HITBOX_SIZE
    hitbox.Transparency = 1
    hitbox.Anchored = false
    hitbox.CanCollide = false
    hitbox.CanTouch = false
    hitbox.CanQuery = true
    hitbox.Massless = true
    hitbox.CFrame = root.CFrame
    hitbox.Parent = character

    local weld = Instance.new("WeldConstraint")
    weld.Part0 = root
    weld.Part1 = hitbox
    weld.Parent = hitbox
end

local function setupPlayer(player)
    player.CharacterAdded:Connect(setupCharacter)
    if player.Character then
        task.spawn(setupCharacter, player.Character)
    end
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
    setupPlayer(player)
end

