--!strict
-- La monnaie du jeu : une pièce d'argent avec le kebab gravé au centre.
-- Tout est proportionnel, l'icône peut donc avoir n'importe quelle taille.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Panneau = require(script.Parent.Panneau)

local Piece = {}

local ARGENT_CLAIR = Color3.fromRGB(250, 252, 255)
local ARGENT = Color3.fromRGB(190, 198, 210)
local ARGENT_SOMBRE = Color3.fromRGB(112, 120, 136)

local function disque(diametre: number, haut: Color3, bas: Color3, ordre: number): Frame
	local rond = Instance.new("Frame")
	rond.AnchorPoint = Vector2.new(0.5, 0.5)
	rond.Position = UDim2.fromScale(0.5, 0.5)
	rond.Size = UDim2.fromScale(diametre, diametre)
	rond.BackgroundColor3 = Panneau.BLANC
	rond.BorderSizePixel = 0
	rond.ZIndex = ordre
	local coins = Instance.new("UICorner")
	coins.CornerRadius = UDim.new(0.5, 0)
	coins.Parent = rond
	local degrade = Instance.new("UIGradient")
	degrade.Color = ColorSequence.new(haut, bas)
	degrade.Rotation = 60
	degrade.Parent = rond
	return rond
end

-- Le kebab sans sa texture, éclairé de côté : seul le relief du métal se voit.
local function empreinte(
	modele: BasePart,
	decalage: number,
	ambiance: Color3,
	lumiere: Color3,
	teinte: Color3,
	ordre: number
): ViewportFrame
	local vue = Instance.new("ViewportFrame")
	vue.AnchorPoint = Vector2.new(0.5, 0.5)
	vue.Position = UDim2.fromScale(0.5 + decalage, 0.5 + decalage)
	vue.Size = UDim2.fromScale(0.7, 0.7)
	vue.BackgroundTransparency = 1
	vue.Ambient = ambiance
	vue.LightColor = lumiere
	vue.LightDirection = Vector3.new(0.9, -0.9, -1)
	vue.ImageColor3 = teinte
	vue.ZIndex = ordre
	local kebab = modele:Clone()
	if kebab:IsA("MeshPart") then
		kebab.TextureID = ""
	end
	kebab.Color = ARGENT_CLAIR
	kebab.Material = Enum.Material.SmoothPlastic
	kebab.CFrame = CFrame.Angles(0, math.rad(180), 0)
	kebab.Parent = vue
	local camera = Instance.new("Camera")
	camera.FieldOfView = 10
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 1.6, modele.Size.X * 6.1), Vector3.zero)
	camera.Parent = vue
	vue.CurrentCamera = camera
	return vue
end

-- Ombre en bas à droite, reflet en haut à gauche, puis le motif : il sort du métal.
local function graver(modele: BasePart, icone: Frame)
	local noir, blanc = Color3.new(), Color3.new(1, 1, 1)
	empreinte(modele, 0.016, blanc, noir, Color3.fromRGB(70, 77, 92), 4).Parent = icone
	empreinte(modele, -0.012, blanc, blanc, blanc, 5).Parent = icone
	empreinte(modele, 0, Color3.fromRGB(100, 106, 120), Color3.fromRGB(200, 205, 215), blanc, 6).Parent =
		icone
end
function Piece.icone(modele: BasePart): GuiObject
	if Config.ImagePiece ~= 0 then
		local image = Instance.new("ImageLabel")
		image.Name = "Piece"
		image.BackgroundTransparency = 1
		image.Image = `rbxassetid://{Config.ImagePiece}`
		image.ScaleType = Enum.ScaleType.Fit
		return image
	end

	local icone = Instance.new("Frame")
	icone.Name = "Piece"
	icone.BackgroundTransparency = 1

	-- tranche brillante, creux, puis fond : l'inversion des dégradés donne le relief
	local tranche = disque(1, ARGENT_CLAIR, ARGENT_SOMBRE, 1)
	local contour = Instance.new("UIStroke")
	contour.Color = Panneau.NOIR
	contour.Thickness = 2.5
	contour.Parent = tranche
	tranche.Parent = icone
	disque(0.84, ARGENT_SOMBRE, ARGENT_CLAIR, 2).Parent = icone
	disque(0.77, ARGENT_CLAIR, ARGENT, 3).Parent = icone
	graver(modele, icone)
	return icone
end

-- La Braise : une flamme bleue dans un médaillon sombre.
function Piece.braise(): GuiObject
	local icone = Instance.new("Frame")
	icone.Name = "Braise"
	icone.BackgroundTransparency = 1
	local fond = disque(1, Color3.fromRGB(34, 62, 130), Color3.fromRGB(8, 12, 38), 1)
	local contour = Instance.new("UIStroke")
	contour.Color = Color3.fromRGB(95, 185, 255)
	contour.Thickness = 2.5
	contour.Parent = fond
	fond.Parent = icone
	-- une goutte : un rond, et un carré tourné dont les côtés touchent le rond
	local function goutte(rayon: number, bas: number, couleur: Color3, ordre: number)
		local rond = disque(rayon * 2, couleur, couleur, ordre)
		rond.Position = UDim2.fromScale(0.5, bas - rayon)
		rond.Parent = icone
		local pointe = Instance.new("Frame")
		pointe.AnchorPoint = Vector2.new(0.5, 0.5)
		pointe.Position = UDim2.fromScale(0.5, bas - rayon - rayon * 0.707)
		pointe.Size = UDim2.fromScale(rayon, rayon)
		pointe.Rotation = 45
		pointe.BackgroundColor3 = couleur
		pointe.BorderSizePixel = 0
		pointe.ZIndex = ordre
		pointe.Parent = icone
	end
	goutte(0.29, 0.86, Color3.fromRGB(30, 110, 255), 2)
	goutte(0.2, 0.83, Color3.fromRGB(100, 200, 255), 3)
	goutte(0.11, 0.8, Color3.fromRGB(235, 250, 255), 4)
	return icone
end

-- Panneau flottant : un titre, puis la pièce et un prix.
function Piece.prix(ancre: BasePart, modele: BasePart, hauteur: number, distance: number)
	local titre = Panneau.texte(ancre, hauteur, distance)
	-- le kebab en 3D de la pièce ne s'affiche que si le panneau est dans l'interface du joueur
	local affiche = titre.Parent :: BillboardGui
	affiche.LightInfluence = 0
	affiche.Adornee = ancre
	affiche.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	titre.Size = UDim2.fromScale(1, 0.44)
	local ligne = Instance.new("Frame")
	ligne.BackgroundTransparency = 1
	ligne.Position = UDim2.fromScale(0, 0.44)
	ligne.Size = UDim2.fromScale(1, 0.56)
	ligne.Parent = affiche
	local rangee = Instance.new("UIListLayout")
	rangee.FillDirection = Enum.FillDirection.Horizontal
	rangee.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rangee.VerticalAlignment = Enum.VerticalAlignment.Center
	rangee.SortOrder = Enum.SortOrder.LayoutOrder
	rangee.Padding = UDim.new(0, 8)
	rangee.Parent = ligne
	local icone = Piece.icone(modele)
	icone.Size = UDim2.fromOffset(40, 40)
	icone.LayoutOrder = 1
	icone.Parent = ligne
	local montant = Panneau.etiquette(30, Panneau.BLANC)
	montant.AutomaticSize = Enum.AutomaticSize.X
	montant.Size = UDim2.fromScale(0, 1)
	montant.LayoutOrder = 2
	montant.Parent = ligne
	return { affiche = affiche, titre = titre, ligne = ligne, montant = montant }
end

return Piece
