--!strict
-- Style commun à toute l'interface, et petits éléments posés dans le monde.
-- Ils sont créés chez le joueur, donc chacun voit seulement les siens.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Panneau = {}

Panneau.POLICE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
Panneau.BLANC = Color3.fromRGB(255, 255, 255)
Panneau.OR = Color3.fromRGB(255, 205, 70)
Panneau.VERT = Color3.fromRGB(120, 240, 130)
Panneau.ROUGE = Color3.fromRGB(255, 105, 85)
Panneau.NOIR = Color3.fromRGB(20, 12, 8)
Panneau.FOND_HAUT = Color3.fromRGB(92, 52, 24)
Panneau.FOND_BAS = Color3.fromRGB(40, 22, 12)
Panneau.BORD = Color3.fromRGB(240, 150, 50)

-- Texte gras avec un contour noir, lisible sur n'importe quel décor.
function Panneau.etiquette(taille: number, couleur: Color3): TextLabel
	local texte = Instance.new("TextLabel")
	texte.BackgroundTransparency = 1
	texte.FontFace = Panneau.POLICE
	texte.TextSize = taille
	texte.TextColor3 = couleur
	texte.Text = ""
	local contour = Instance.new("UIStroke")
	contour.Thickness = math.max(2, taille / 11)
	contour.Color = Panneau.NOIR
	contour.LineJoinMode = Enum.LineJoinMode.Round
	contour.Parent = texte
	return texte
end

function Panneau.degrade(parent: Instance, haut: Color3, bas: Color3): UIGradient
	local couleurs = Instance.new("UIGradient")
	couleurs.Color = ColorSequence.new(haut, bas)
	couleurs.Rotation = 90
	couleurs.Parent = parent
	return couleurs
end

function Panneau.arrondi(parent: Instance, rayon: UDim)
	local coins = Instance.new("UICorner")
	coins.CornerRadius = rayon
	coins.Parent = parent
end

function Panneau.trait(parent: Instance, couleur: Color3, epaisseur: number): UIStroke
	local bord = Instance.new("UIStroke")
	bord.Color = couleur
	bord.Thickness = epaisseur
	bord.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bord.Parent = parent
	return bord
end

function Panneau.son(nom: string, volume: number, vitesse: number)
	local bruit = Instance.new("Sound")
	bruit.SoundId = "rbxasset://sounds/" .. nom
	bruit.Volume = volume
	bruit.PlaybackSpeed = vitesse
	bruit.Parent = SoundService
	bruit.Ended:Once(function()
		bruit:Destroy()
	end)
	bruit:Play()
end

-- Cadre sombre en dégradé avec une bordure vive.
function Panneau.cadre(rayon: number): Frame
	local cadre = Instance.new("Frame")
	cadre.BackgroundColor3 = Panneau.BLANC
	cadre.BackgroundTransparency = 0.1
	local degrade = Instance.new("UIGradient")
	degrade.Color = ColorSequence.new(Panneau.FOND_HAUT, Panneau.FOND_BAS)
	degrade.Rotation = 90
	degrade.Parent = cadre
	local coins = Instance.new("UICorner")
	coins.CornerRadius = UDim.new(0, rayon)
	coins.Parent = cadre
	local bord = Instance.new("UIStroke")
	bord.Color = Panneau.BORD
	bord.Thickness = 3
	bord.Parent = cadre
	return cadre
end

function Panneau.ancre(nom: string, position: Vector3): Part
	local ancre = Instance.new("Part")
	ancre.Name = nom
	ancre.Size = Vector3.one * 0.2
	ancre.Position = position
	ancre.Transparency = 1
	ancre.Anchored = true
	ancre.CanCollide = false
	ancre.CanQuery = false
	ancre.CanTouch = false
	return ancre
end

function Panneau.bouton(
	parent: Instance,
	action: string,
	duree: number,
	distance: number
): ProximityPrompt
	local bouton = Instance.new("ProximityPrompt")
	bouton.ActionText = action
	bouton.HoldDuration = duree
	bouton.MaxActivationDistance = distance
	bouton.RequiresLineOfSight = false
	bouton.Parent = parent
	return bouton
end

function Panneau.texte(parent: Instance, hauteur: number, distanceMax: number): TextLabel
	local affiche = Instance.new("BillboardGui")
	affiche.Size = UDim2.fromOffset(320, 76)
	affiche.StudsOffsetWorldSpace = Vector3.new(0, hauteur, 0)
	affiche.AlwaysOnTop = true
	affiche.MaxDistance = distanceMax
	affiche.ResetOnSpawn = false
	local texte = Panneau.etiquette(26, Panneau.BLANC)
	texte.Size = UDim2.fromScale(1, 1)
	texte.Parent = affiche
	affiche.Parent = parent
	return texte
end

-- Un grand signe qui surgit au-dessus d'une tête : "?", "!"...
function Panneau.bulle(tete: Instance, signe: string, couleur: Color3, duree: number)
	local texte = Panneau.texte(tete, 2.6, 200)
	texte.Text = signe
	texte.TextColor3 = couleur
	texte.TextSize = 72
	local zoom = Instance.new("UIScale")
	zoom.Scale = 0
	zoom.Parent = texte
	TweenService:Create(
		zoom,
		TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
	task.delay(duree, function()
		local affiche = texte.Parent
		if affiche then
			affiche:Destroy()
		end
	end)
end

return Panneau
