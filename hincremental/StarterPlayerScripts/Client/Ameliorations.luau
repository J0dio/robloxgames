--!strict
-- Le cadre des améliorations : son contenu, ses boutons, et son arrivée dans la fumée noire.
-- Il est créé chez le joueur : personne ne le voit avant d'avoir cuisiné son kebab.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CadreModele = require(script.Parent.CadreModele)
local Cinema = require(script.Parent.Cinema)
local Config = require(ReplicatedStorage.Shared.Config)
local Nombres = require(ReplicatedStorage.Shared.Nombres)
local Panneau = require(script.Parent.Panneau)
local Piece = require(script.Parent.Piece)
local Recolte = require(script.Parent.Recolte)

local Ameliorations = {}

local degrade, arrondi, trait, son = Panneau.degrade, Panneau.arrondi, Panneau.trait, Panneau.son
local animer = Cinema.animer

-- Ce qu'un cadre vend, et avec quelle monnaie.
export type Vente = {
	titre: string,
	liste: { Config.Amelioration },
	attribut: string, -- attribut du joueur qui contient la monnaie
	icone: () -> GuiObject,
	couleur: Color3,
	fond: { Color3 }, -- haut et bas des cartes, puis haut et bas de l'anneau
}

local SECOURS = 25 -- secondes avant d'apparaître tout seul si la scène n'a pas eu lieu
local DELAI_MAINTIEN = 0.35 -- secondes avant que rester appuyé achète en continu
local ENTRE_ACHATS = 0.1
local GRIS = Color3.fromRGB(165, 160, 158)

local player = Players.LocalPlayer
local centre: CFrame
local icone: BasePart
local remote: RemoteEvent
local annoncer: (string) -> ()
local apparu = false

-- CONTENU ------------------------------------------------------------------
local function effet(cle: string, niveau: number): string
	if cle == "Gain" then
		return `x{Config.multiplicateurGain(niveau)}`
	elseif cle == "Cadence" then
		return string.format("%.2fs", Config.intervalle(niveau))
	elseif cle == "Flammes" then
		return "x" .. Nombres.prix(Config.multiplicateurFlammes(niveau))
	elseif cle == "Etincelles" then
		return `x{Config.multiplicateurBraises(niveau)}`
	elseif cle == "Rabais" then
		return string.format("-%.0f %%", (1 - Config.reductionMarches(niveau)) * 100)
	end
	return `+{Config.vitesse(niveau) - Config.VitesseDeBase}`
end

local function dessin(cle: string): GuiObject
	if cle == "Gain" or cle == "Flammes" then
		return Piece.icone(icone)
	elseif cle == "Etincelles" then
		return Piece.braise()
	end
	local texte = Instance.new("TextLabel")
	texte.BackgroundTransparency = 1
	texte.Text = if cle == "Cadence" then "⏰" elseif cle == "Rabais" then "🏷️" else "👟"
	texte.TextScaled = true
	return texte
end

-- Un bouton en relief ; renvoie aussi son dégradé et son zoom.
local function creerBouton(parent: Instance): (TextButton, UIGradient, UIScale)
	local bouton = Instance.new("TextButton")
	bouton.BackgroundColor3 = Panneau.BLANC
	bouton.AutoButtonColor = false
	bouton.Text = ""
	arrondi(bouton, UDim.new(0, 12))
	trait(bouton, Panneau.NOIR, 4)
	local couleurs = degrade(bouton, Panneau.BLANC, Panneau.BLANC)
	local zoom = Instance.new("UIScale")
	zoom.Parent = bouton
	bouton.Parent = parent
	return bouton, couleurs, zoom
end

local function enfoncer(zoom: UIScale)
	zoom.Scale = 0.88
	TweenService:Create(zoom, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function carte(
	parent: Instance,
	amelioration: Config.Amelioration,
	ordre: number,
	vente: Vente
)
	local cadre = Instance.new("Frame")
	cadre.LayoutOrder = ordre
	cadre.Size = UDim2.fromOffset(292, 425)
	cadre.BackgroundColor3 = Panneau.BLANC
	cadre.BorderSizePixel = 0
	degrade(cadre, vente.fond[1], vente.fond[2])
	arrondi(cadre, UDim.new(0, 14))
	local bord = trait(cadre, vente.couleur, 4)
	cadre.Parent = parent

	-- filet argenté intérieur et losanges aux quatre coins
	local filet = Instance.new("Frame")
	filet.Position = UDim2.fromOffset(9, 9)
	filet.Size = UDim2.new(1, -18, 1, -18)
	filet.BackgroundTransparency = 1
	arrondi(filet, UDim.new(0, 8))
	trait(filet, Color3.fromRGB(110, 104, 108), 1.5)
	filet.Parent = cadre
	for _, x in { 0, 1 } do
		for _, y in { 0, 1 } do
			local losange = Instance.new("Frame")
			losange.AnchorPoint = Vector2.new(0.5, 0.5)
			losange.Position = UDim2.new(x, if x == 0 then 9 else -9, y, if y == 0 then 9 else -9)
			losange.Size = UDim2.fromOffset(13, 13)
			losange.Rotation = 45
			losange.BackgroundColor3 = Color3.fromRGB(200, 206, 216)
			losange.BorderSizePixel = 0
			trait(losange, Panneau.NOIR, 2)
			losange.Parent = cadre
		end
	end

	local nom = Panneau.etiquette(36, Panneau.BLANC)
	nom.Position = UDim2.fromOffset(0, 20)
	nom.Size = UDim2.new(1, 0, 0, 42)
	nom.Text = amelioration.nom
	nom.Parent = cadre
	local compte = Panneau.etiquette(26, Panneau.VERT)
	compte.Position = UDim2.fromOffset(0, 62)
	compte.Size = UDim2.new(1, 0, 0, 30)
	compte.Parent = cadre

	local anneau = Instance.new("Frame")
	anneau.AnchorPoint = Vector2.new(0.5, 0)
	anneau.Position = UDim2.new(0.5, 0, 0, 108)
	anneau.Size = UDim2.fromOffset(118, 118)
	anneau.BackgroundColor3 = Panneau.BLANC
	degrade(anneau, vente.fond[3], vente.fond[4])
	arrondi(anneau, UDim.new(0.5, 0))
	trait(anneau, vente.couleur:Lerp(Panneau.NOIR, 0.4), 3)
	anneau.Parent = cadre
	-- petits crans autour de l'anneau
	for cran = 0, 11 do
		local angle = cran * math.pi / 6
		local dent = Instance.new("Frame")
		dent.AnchorPoint = Vector2.new(0.5, 0.5)
		dent.Position = UDim2.new(0.5, math.cos(angle) * 69, 0.5, math.sin(angle) * 69)
		dent.Size = UDim2.fromOffset(11, 4)
		dent.Rotation = math.deg(angle) + 90
		dent.BackgroundColor3 = vente.couleur
		dent.BorderSizePixel = 0
		dent.Parent = anneau
	end
	local image = dessin(amelioration.cle)
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(0.74, 0.74)
	image.Parent = anneau
	local zoomImage = Instance.new("UIScale")
	zoomImage.Parent = anneau

	local actuel = Panneau.etiquette(38, Panneau.BLANC)
	actuel.Position = UDim2.fromOffset(0, 246)
	actuel.Size = UDim2.new(1, 0, 0, 42)
	actuel.Parent = cadre
	local suivant = Panneau.etiquette(20, GRIS)
	suivant.Position = UDim2.fromOffset(0, 288)
	suivant.Size = UDim2.new(1, 0, 0, 26)
	suivant.Parent = cadre

	local bouton, couleurs, zoom = creerBouton(cadre)
	bouton.AnchorPoint = Vector2.new(0, 1)
	bouton.Position = UDim2.new(0, 22, 1, -26)
	local ligne = Instance.new("UIListLayout")
	ligne.FillDirection = Enum.FillDirection.Horizontal
	ligne.HorizontalAlignment = Enum.HorizontalAlignment.Center
	ligne.VerticalAlignment = Enum.VerticalAlignment.Center
	ligne.SortOrder = Enum.SortOrder.LayoutOrder
	ligne.Padding = UDim.new(0, 5)
	ligne.Parent = bouton
	local jeton = vente.icone()
	jeton.Size = UDim2.fromOffset(38, 38)
	jeton.LayoutOrder = 1
	jeton.Parent = bouton
	local prixTexte = Panneau.etiquette(26, Panneau.BLANC)
	prixTexte.AutomaticSize = Enum.AutomaticSize.X
	prixTexte.Size = UDim2.fromScale(0, 1)
	prixTexte.LayoutOrder = 2
	prixTexte.Parent = bouton

	-- achète d'un coup tous les niveaux qu'on peut payer
	local boutonMax, couleursMax, zoomMax = creerBouton(cadre)
	boutonMax.AnchorPoint = Vector2.new(1, 1)
	boutonMax.Position = UDim2.new(1, -22, 1, -26)
	boutonMax.Size = UDim2.fromOffset(80, 68)
	local maxTitre = Panneau.etiquette(24, Panneau.BLANC)
	maxTitre.Position = UDim2.fromOffset(0, 8)
	maxTitre.Size = UDim2.new(1, 0, 0, 28)
	maxTitre.Text = "MAX"
	maxTitre.Parent = boutonMax
	local maxNombre = Panneau.etiquette(20, Panneau.OR)
	maxNombre.Position = UDim2.fromOffset(0, 36)
	maxNombre.Size = UDim2.new(1, 0, 0, 24)
	maxNombre.Parent = boutonMax

	local attribut = "Niveau_" .. amelioration.cle
	-- nombre de niveaux que le joueur peut payer maintenant
	local function achetables(): number
		return (
			Config.achatMax(
				amelioration,
				player:GetAttribute(attribut) :: number,
				player:GetAttribute(vente.attribut) :: number
			)
		)
	end
	local dernierNombre = -1
	local function actualiser()
		local niveau = player:GetAttribute(attribut) :: number
		local complet = niveau >= amelioration.maximum
		compte.Text = `{niveau}/{amelioration.maximum}`
		actuel.Text = effet(amelioration.cle, niveau)
		suivant.Text = if complet then "" else `ensuite {effet(amelioration.cle, niveau + 1)}`
		jeton.Visible = not complet
		prixTexte.Text = if complet
			then "AU MAX"
			else Nombres.prix(Config.prixAmelioration(amelioration, niveau))
		local nombre = achetables()
		dernierNombre = nombre
		boutonMax.Visible = not complet
		bouton.Size = UDim2.fromOffset(if complet then 248 else 160, 68)
		maxNombre.Text = `+{nombre}`
		couleursMax.Color = if nombre > 0
			then ColorSequence.new(Color3.fromRGB(255, 150, 45), Color3.fromRGB(170, 62, 10))
			else ColorSequence.new(Color3.fromRGB(105, 62, 54), Color3.fromRGB(56, 30, 28))
		if complet then
			couleurs.Color =
				ColorSequence.new(Color3.fromRGB(205, 210, 220), Color3.fromRGB(120, 126, 140))
		elseif nombre > 0 then
			couleurs.Color =
				ColorSequence.new(Color3.fromRGB(110, 215, 85), Color3.fromRGB(38, 125, 40))
		else
			couleurs.Color =
				ColorSequence.new(Color3.fromRGB(105, 62, 54), Color3.fromRGB(56, 30, 28))
		end
	end

	local function acheter(): boolean
		enfoncer(zoom)
		if achetables() > 0 then
			remote:FireServer(amelioration.cle)
			return true
		end
		return false
	end
	local function estPointeur(entree: InputObject): boolean
		return entree.UserInputType == Enum.UserInputType.MouseButton1
			or entree.UserInputType == Enum.UserInputType.Touch
	end
	-- un clic achète un niveau ; rester appuyé continue tant qu'il y a assez de pièces
	local appui = 0
	bouton.InputBegan:Connect(function(entree)
		if not estPointeur(entree) or entree.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		appui += 1
		local numero = appui
		if not acheter() then
			son("snap.mp3", 0.25, 0.7)
			return
		end
		task.wait(DELAI_MAINTIEN)
		while appui == numero and acheter() do
			task.wait(ENTRE_ACHATS)
		end
	end)
	-- écouté partout : on peut relâcher à côté du bouton
	UserInputService.InputEnded:Connect(function(entree)
		if estPointeur(entree) then
			appui += 1
		end
	end)
	-- la manette passe par Activated
	bouton.Activated:Connect(function(entree)
		if not estPointeur(entree) then
			acheter()
		end
	end)
	boutonMax.Activated:Connect(function()
		enfoncer(zoomMax)
		if achetables() > 0 then
			remote:FireServer(amelioration.cle, true)
		else
			son("snap.mp3", 0.25, 0.7)
		end
	end)
	player:GetAttributeChangedSignal(attribut):Connect(function()
		actualiser()
		-- l'achat est confirmé par le serveur : éclat sur la carte
		son("electronicpingshort.wav", 0.35, 1.1)
		bord.Color = Panneau.BLANC
		TweenService:Create(bord, TweenInfo.new(0.6), { Color = vente.couleur }):Play()
		zoomImage.Scale = 1.3
		TweenService:Create(zoomImage, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 })
			:Play()
	end)
	-- la monnaie bouge sans arrêt : la carte n'est redessinée que si le nombre d'achats change
	player:GetAttributeChangedSignal(vente.attribut):Connect(function()
		if achetables() ~= dernierNombre then
			actualiser()
		end
	end)
	actualiser()
end

local function surface(support: Part, nom: string): SurfaceGui
	local ecran = Instance.new("SurfaceGui")
	ecran.Name = nom
	ecran.Face = Enum.NormalId.Front
	ecran.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	ecran.PixelsPerStud = 50
	ecran.LightInfluence = 0
	ecran.Brightness = 1.4
	ecran.MaxDistance = 140
	ecran.ResetOnSpawn = false
	ecran.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ecran.Parent = player:WaitForChild("PlayerGui")
	ecran.Adornee = support
	return ecran
end

-- Affiche le titre et les cartes sur un cadre déjà posé dans le monde.
function Ameliorations.remplir(cadre: CadreModele.Cadre, vente: Vente)
	local titre = surface(cadre.titre, "Titre_" .. vente.titre)
	local texte = Panneau.etiquette(56, Panneau.OR)
	texte.Size = UDim2.fromScale(1, 1)
	texte.Text = vente.titre
	texte.Parent = titre

	local ecran = surface(cadre.ecran, "Cartes_" .. vente.titre)
	local rangee = Instance.new("UIListLayout")
	rangee.FillDirection = Enum.FillDirection.Horizontal
	rangee.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rangee.VerticalAlignment = Enum.VerticalAlignment.Center
	rangee.SortOrder = Enum.SortOrder.LayoutOrder
	rangee.Padding = UDim.new(0, 18)
	rangee.Parent = ecran
	for ordre, amelioration in vente.liste do
		carte(ecran, amelioration, ordre, vente)
	end
end

local function vendreEnPieces(cadre: CadreModele.Cadre)
	Ameliorations.remplir(cadre, {
		titre = "AMÉLIORATIONS",
		liste = Config.Ameliorations,
		attribut = "Essence",
		icone = function()
			return Piece.icone(icone)
		end,
		couleur = CadreModele.BRAISE,
		fond = {
			Color3.fromRGB(34, 20, 17),
			Color3.fromRGB(12, 7, 7),
			Color3.fromRGB(82, 36, 18),
			Color3.fromRGB(26, 12, 9),
		},
	})
end

-- APPARITION ---------------------------------------------------------------
local function allumer(cadre: CadreModele.Cadre, force: number)
	for _, lueur in cadre.lueurs do
		lueur.Color = CadreModele.ETEINT:Lerp(CadreModele.BRAISE, force)
	end
	for _, lumiere in cadre.lumieres do
		lumiere.Brightness = 1.1 * force
	end
end

local function fumeeNoire(taille: Vector3, place: CFrame): (Part, ParticleEmitter)
	local zone = Panneau.ancre("Fumee_Noire", place.Position)
	zone.Size = taille
	zone.CFrame = place
	local fumee = Instance.new("ParticleEmitter")
	fumee.Texture = "rbxasset://textures/particles/smoke_main.dds"
	fumee.Color = ColorSequence.new(Color3.fromRGB(8, 6, 10), Color3.fromRGB(26, 20, 28))
	fumee.Shape = Enum.ParticleEmitterShape.Box
	fumee.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	fumee.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3),
		NumberSequenceKeypoint.new(1, 9),
	})
	fumee.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.05),
		NumberSequenceKeypoint.new(0.65, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	fumee.Lifetime = NumberRange.new(1.4, 2.2)
	fumee.Rotation = NumberRange.new(0, 360)
	fumee.RotSpeed = NumberRange.new(-70, 70)
	fumee.Speed = NumberRange.new(1, 4)
	fumee.EmissionDirection = Enum.NormalId.Top
	fumee.SpreadAngle = Vector2.new(60, 60)
	fumee.Rate = 0
	fumee.Parent = zone
	zone.Parent = workspace
	return zone, fumee
end

local function apparaitre(anime: boolean)
	if apparu then
		return
	end
	apparu = true
	local cadre = CadreModele.creer(centre)
	if not anime then
		cadre.modele.Parent = workspace
		vendreEnPieces(cadre)
		Recolte.apparaitre()
		return
	end

	-- 1. la fumée noire rampe au sol puis avale tout
	local hauteur = CadreModele.HAUTEUR + CadreModele.SOUS_LE_CADRE
	local auSol, nappe =
		fumeeNoire(Vector3.new(26, 1, 6), centre * CFrame.new(0, -CadreModele.HAUTEUR / 2 - 1, -1))
	local autour, colonne = fumeeNoire(Vector3.new(23, hauteur, 2), centre * CFrame.new(0, 0, -2))
	nappe.Rate = 45
	son("splat.wav", 0.4, 0.35)
	task.wait(0.7)
	colonne.Rate = 130
	son("swordslash.wav", 0.3, 0.4)
	task.wait(1.15)

	-- 2. le cadre grandit, éteint, caché dans la fumée
	allumer(cadre, 0)
	cadre.braises.Enabled = false
	cadre.modele:ScaleTo(0.55)
	cadre.modele:PivotTo(cadre.modele:GetPivot() * CFrame.new(0, -2.5, 0))
	local pivot = cadre.modele:GetPivot()
	cadre.modele.Parent = workspace
	animer(0.55, function(a)
		local b = TweenService:GetValue(a, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		cadre.modele:ScaleTo(0.55 + 0.45 * b)
		cadre.modele:PivotTo(pivot * CFrame.new(0, 2.5 * b, 0))
	end)
	cadre.modele:ScaleTo(1)

	-- 3. la fumée est soufflée, les braises prennent
	colonne.Rate = 0
	nappe.Rate = 0
	nappe.Speed = NumberRange.new(9, 18)
	nappe.SpreadAngle = Vector2.new(85, 85)
	nappe.Drag = 2
	nappe:Emit(35)
	son("swordslash.wav", 0.35, 0.65)
	task.wait(0.5)
	for _, force in { 0.6, 0.1, 0.8, 0.25, 1 } do
		allumer(cadre, force)
		son("snap.mp3", 0.2, 0.6 + force * 0.4)
		task.wait(0.09)
	end
	vendreEnPieces(cadre)
	Recolte.apparaitre()
	cadre.braises.Enabled = true
	cadre.braises:Emit(50)
	son("electronicpingshort.wav", 0.4, 0.8)
	task.delay(4, function()
		auSol:Destroy()
		autour:Destroy()
	end)
end

-- La suite de la scène de surprise : la caméra va voir le cadre arriver.
function Ameliorations.scene(depart: CFrame, viser: (CFrame) -> ())
	if apparu then
		return
	end
	local vise = centre * Vector3.new(0, 0.8, 0)
	local loin = CFrame.lookAt(centre * Vector3.new(5, -2.5, -25), vise)
	local pres = CFrame.lookAt(centre * Vector3.new(0, 0.6, -18), vise)
	Cinema.zoom(66, 1)
	animer(1, function(a)
		viser(
			depart:Lerp(
				loin,
				TweenService:GetValue(a, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			)
		)
	end)
	task.spawn(apparaitre, true)
	Cinema.zoom(52, 3.4)
	animer(3.4, function(a)
		local tremble = if a > 0.2 and a < 0.65 then 0.05 else 0
		local cadre = loin:Lerp(
			pres,
			TweenService:GetValue(a, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		)
		viser(cadre * CFrame.new(math.random() * tremble, math.random() * tremble, 0))
	end)
	annoncer("Améliorations débloquées !")
	task.wait(1.5)
end

function Ameliorations.demarrer(reperes: Instance, ameliorer: RemoteEvent, annonce: (string) -> ())
	remote = ameliorer
	annoncer = annonce
	icone = reperes:WaitForChild("Kebab") :: BasePart
	local planche = reperes:WaitForChild("Cuisine"):WaitForChild("1") :: CFrameValue
	local monte = CadreModele.HAUTEUR / 2 + CadreModele.SOUS_LE_CADRE
	centre = CFrame.new(planche.Value.Position + Config.CadreDecalage + Vector3.new(0, monte, 0))
		* CFrame.Angles(0, math.rad(Config.CadreAngle), 0)

	if Config.kebabPret(player:GetAttribute("EtapesCuisine") :: number) then
		apparaitre(false) -- déjà débloqué lors d'une partie précédente
		return
	end
	player:GetAttributeChangedSignal("EtapesCuisine"):Connect(function()
		if Config.kebabPret(player:GetAttribute("EtapesCuisine") :: number) then
			task.delay(SECOURS, apparaitre, true)
		end
	end)
end

return Ameliorations
