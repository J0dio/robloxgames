--!strict
-- Tout premier script du jeu : il affiche l'écran de chargement avant que le reste arrive.
-- La suite (progression, caméra, bouton Jouer) est dans client/Menu.luau.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local SECONDES_DE_SECOURS = 90

local ecran = Instance.new("ScreenGui")
ecran.Name = "Chargement"
ecran.ScreenInsets = Enum.ScreenInsets.None
ecran.ResetOnSpawn = false
ecran.DisplayOrder = 50

local fond = Instance.new("Frame")
fond.Name = "Fond"
fond.Size = UDim2.fromScale(1, 1)
fond.BackgroundColor3 = Color3.new(1, 1, 1)
fond.BorderSizePixel = 0
fond.Active = true
local nuit = Instance.new("UIGradient")
nuit.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(12, 11, 38)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(43, 27, 96)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 11, 34)),
})
nuit.Rotation = 90
nuit.Parent = fond
fond.Parent = ecran

local titre = Instance.new("TextLabel")
titre.Name = "Titre"
titre.AnchorPoint = Vector2.new(0.5, 0.5)
titre.Position = UDim2.fromScale(0.5, 0.24)
titre.Size = UDim2.fromScale(0.86, 0.22)
titre.BackgroundTransparency = 1
titre.FontFace = Font.new("rbxasset://fonts/families/GrenzeGotisch.json", Enum.FontWeight.Bold)
titre.Text = "Hincremental"
titre.TextColor3 = Color3.new(1, 1, 1)
titre.TextScaled = true
titre.ZIndex = 3
local or_ = Instance.new("UIGradient")
or_.Color = ColorSequence.new(Color3.fromRGB(255, 236, 178), Color3.fromRGB(236, 146, 62))
or_.Rotation = 90
or_.Parent = titre
local contour = Instance.new("UIStroke")
contour.Color = Color3.fromRGB(26, 12, 48)
contour.Thickness = 5
contour.Parent = titre
titre.Parent = ecran

ecran.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- si le menu ne démarre jamais, on ne laisse pas le joueur bloqué derrière l'écran
task.delay(SECONDES_DE_SECOURS, function()
	if not ecran:GetAttribute("Pris") then
		ecran:Destroy()
	end
end)
