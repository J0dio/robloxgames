--!strict
-- Un brouillard bloque chaque marche que le joueur ne peut pas encore payer. Dès qu'il a de quoi,
-- il entre dedans sans s'arrêter et le brouillard s'écarte. Il est créé chez le joueur :
-- chacun voit donc sa propre progression, même à plusieurs sur le même escalier.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Nombres = require(ReplicatedStorage.Shared.Nombres)
local Panneau = require(script.Parent.Panneau)
local Piece = require(script.Parent.Piece)

local Brouillard = {}

local FUMEE = "rbxasset://textures/particles/smoke_main.dds"
local COULEUR = ColorSequence.new(Color3.fromRGB(120, 130, 165)) -- bleuté, car les lampes tirent sur l'orange
local DUREE_DISSIPATION = 1.2
local FONDU = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local DISTANCE_ECART = 11 -- studs : le brouillard payable s'écarte devant le joueur
local MARCHES_ECARTEES = 4
-- La fumée coûte cher à la carte graphique : seules les prochaines marches en font beaucoup,
-- elles cachent celles de derrière.
local MARCHES_DENSES = 3
local DEBIT_DENSE = 8 -- particules par seconde
local DEBIT_LEGER = 4

type Marche = {
	mur: Part,
	nuage: Part,
	fumee: ParticleEmitter,
	clarte: NumberValue, -- 0 : brouillard épais, 1 : effacé
}

local function creerPiece(nom: string, cadre: CFrame, taille: Vector3, bloque: boolean): Part
	local piece = Instance.new("Part")
	piece.Name = nom
	piece.CFrame = cadre
	piece.Size = taille
	piece.Transparency = 1
	piece.Anchored = true
	piece.CanCollide = bloque
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	return piece
end

local function creerFumee(): ParticleEmitter
	local fumee = Instance.new("ParticleEmitter")
	fumee.Texture = FUMEE
	fumee.Color = COULEUR
	fumee.LightInfluence = 1
	fumee.Shape = Enum.ParticleEmitterShape.Box
	fumee.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	fumee.Rotation = NumberRange.new(0, 360)
	fumee.RotSpeed = NumberRange.new(-12, 12)
	return fumee
end

local function transparence(clarte: number): NumberSequence
	local epais = 0.15 + 0.85 * clarte
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, epais),
		NumberSequenceKeypoint.new(0.8, epais),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function creerMarche(repere: CFrameValue, parent: Instance): Marche
	local taille = repere:GetAttribute("Taille") :: Vector3
	local mur = creerPiece("Mur", repere.Value, taille, true)

	-- le nuage reste bas et en retrait, pour ne pas déborder sur la marche déjà payée
	local nuage = creerPiece(
		"Nuage",
		repere.Value * CFrame.new(0, -4, 0.3),
		Vector3.new(taille.X - 5, taille.Y - 8, math.max(taille.Z - 3, 1)),
		false
	)
	local fumee = creerFumee()
	fumee.Lifetime = NumberRange.new(5, 7)
	fumee.Rate = DEBIT_LEGER
	fumee.Speed = NumberRange.new(0, 0.2)
	fumee.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 8),
		NumberSequenceKeypoint.new(1, 11),
	})
	fumee.Transparency = transparence(0)
	fumee.Parent = nuage
	local clarte = Instance.new("NumberValue")
	clarte.Name = "Clarte"
	clarte.Changed:Connect(function(valeur)
		fumee.Transparency = transparence(valeur)
	end)
	clarte.Parent = nuage

	mur.Parent = parent
	nuage.Parent = parent
	return { mur = mur, nuage = nuage, fumee = fumee, clarte = clarte }
end

-- Ouvert, le nuage s'efface en une demi-seconde ; refermé, il se reforme.
local function ecarter(marche: Marche, ouvert: boolean)
	if marche.fumee.Enabled == ouvert then
		marche.fumee.Enabled = not ouvert
		TweenService:Create(marche.clarte, FONDU, { Value = if ouvert then 1 else 0 }):Play()
	end
end

local function dissiper(marche: Marche)
	marche.mur:Destroy()
	ecarter(marche, true)
	local souffle = creerFumee()
	souffle.Enabled = false
	souffle.Lifetime = NumberRange.new(0.5, DUREE_DISSIPATION - 0.2)
	souffle.Speed = NumberRange.new(3, 9)
	souffle.SpreadAngle = Vector2.new(180, 180)
	souffle.Drag = 1.5
	souffle.Acceleration = Vector3.new(0, 2, 0)
	souffle.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 4),
		NumberSequenceKeypoint.new(1, 8),
	})
	souffle.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.82),
		NumberSequenceKeypoint.new(0.5, 0.92),
		NumberSequenceKeypoint.new(1, 1),
	})
	souffle.Parent = marche.nuage
	souffle:Emit(4)
	Debris:AddItem(marche.nuage, DUREE_DISSIPATION)
end

function Brouillard.demarrer(reperes: Instance)
	local player = Players.LocalPlayer
	local dossier = reperes:WaitForChild("Marches")
	local total = reperes:GetAttribute("NombreMarches") :: number

	local modele = Instance.new("Model")
	modele.Name = "brouillard"
	modele.Parent = workspace

	local payees = player:GetAttribute("Marches") :: number
	local marches: { [number]: Marche } = {}
	-- les étages suivants attendent que la porte soit ouverte
	local parEtage = Config.MarchesParEtage
	local derniere = 0
	local function epaissir()
		for numero = payees + 1, math.min(payees + MARCHES_DENSES, derniere) do
			local marche = marches[numero]
			if marche then
				marche.fumee.Rate = DEBIT_DENSE
			end
		end
	end
	local function preparer()
		local fin = if player:GetAttribute("PorteOuverte") then total else parEtage
		for numero = math.max(payees, derniere) + 1, fin do
			local repere = dossier:WaitForChild(tostring(numero)) :: CFrameValue
			marches[numero] = creerMarche(repere, modele)
		end
		derniere = fin
		epaissir()
	end
	preparer()

	-- Le mur s'ouvre avant l'achat, sur toutes les marches que les pièces permettent d'enchaîner :
	-- attendre la réponse du serveur arrêterait le joueur un instant.
	local function ouvrirMurs()
		local reste = player:GetAttribute("Essence") :: number
		local rabais = player:GetAttribute("Niveau_Rabais") :: number
		local libre = Config.kebabPret(player:GetAttribute("EtapesCuisine") :: number)
		for numero = payees + 1, derniere do
			local marche = marches[numero]
			if libre then
				reste -= Config.prixMarche(numero, rabais)
				libre = reste >= 0
			end
			if marche and marche.mur.CanCollide == libre then
				marche.mur.CanCollide = not libre
			end
		end
	end

	-- les nuages que le joueur peut payer s'écartent à son approche : il voit où il va
	local function ecarterDevant()
		local personnage = player.Character
		local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
		if not (racine and racine:IsA("BasePart")) then
			return
		end
		for numero = payees + 1, math.min(payees + MARCHES_ECARTEES, derniere) do
			local marche = marches[numero]
			if marche then
				local ecart = marche.mur.CFrame:PointToObjectSpace(racine.Position)
				local moitie = marche.mur.Size / 2
				ecarter(
					marche,
					not marche.mur.CanCollide
						and math.abs(ecart.X) < moitie.X
						and math.abs(ecart.Y) < moitie.Y + 6
						and ecart.Z > -moitie.Z - DISTANCE_ECART
				)
			end
		end
	end
	task.spawn(function()
		while true do
			ecarterDevant()
			task.wait(0.1)
		end
	end)

	-- panneau du prix : un seul, toujours sur la prochaine marche
	local ancre = Panneau.ancre("Prochaine_Marche", Vector3.zero)
	local prixAffiche = Piece.prix(ancre, reperes:WaitForChild("Kebab") :: BasePart, 2, 90)
	local affiche, texte, ligne, montant =
		prixAffiche.affiche, prixAffiche.titre, prixAffiche.ligne, prixAffiche.montant

	local function actualiserPrix()
		local numero = (player:GetAttribute("Marches") :: number) + 1
		if numero > derniere then
			return
		end
		local pret = Config.kebabPret(player:GetAttribute("EtapesCuisine") :: number)
		local prix = Config.prixMarche(numero, player:GetAttribute("Niveau_Rabais") :: number)
		local assez = (player:GetAttribute("Essence") :: number) >= prix
		ligne.Visible = pret
		texte.Size = UDim2.fromScale(1, if pret then 0.44 else 1)
		if not pret then
			texte.Text = "Cuisine d'abord\nton kebab"
		else
			texte.Text = `Marche {(numero - 1) % parEtage + 1}/{parEtage}`
			montant.Text = Nombres.prix(prix)
			montant.TextColor3 = if assez then Panneau.OR else Panneau.ROUGE
		end
	end

	local function placerPanneau()
		local numero = (player:GetAttribute("Marches") :: number) + 1
		if numero > derniere then
			affiche.Enabled = false
			ancre.Parent = nil
			return
		end
		affiche.Enabled = true
		local repere = dossier:WaitForChild(tostring(numero)) :: CFrameValue
		local taille = repere:GetAttribute("Taille") :: Vector3
		-- devant le brouillard, à hauteur du joueur
		ancre.CFrame = repere.Value * CFrame.new(0, -taille.Y / 2 + 3, -taille.Z / 2 - 0.5)
		ancre.Parent = modele
		-- à refaire une fois l'ancre dans le monde, sinon le panneau reste invisible
		affiche.Adornee = nil
		affiche.Adornee = ancre
		actualiserPrix()
	end

	player:GetAttributeChangedSignal("Marches"):Connect(function()
		local nouvelles = player:GetAttribute("Marches") :: number
		for numero = payees + 1, nouvelles do
			local marche = marches[numero]
			if marche then
				marches[numero] = nil
				dissiper(marche)
			end
		end
		payees = nouvelles
		epaissir()
		ouvrirMurs()
		placerPanneau()
	end)
	player:GetAttributeChangedSignal("PorteOuverte"):Connect(function()
		preparer()
		ouvrirMurs()
		placerPanneau()
	end)
	for _, nom in { "Essence", "Niveau_Rabais", "EtapesCuisine" } do
		player:GetAttributeChangedSignal(nom):Connect(function()
			ouvrirMurs()
			actualiserPrix()
		end)
	end
	ouvrirMurs()
	placerPanneau()
end

return Brouillard
