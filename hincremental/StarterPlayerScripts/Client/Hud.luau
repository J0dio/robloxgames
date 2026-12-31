--!strict
-- Interface : barre de progression en haut, monnaies en bas à gauche, annonces au centre.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Nombres = require(ReplicatedStorage.Shared.Nombres)
local Cinema = require(script.Parent.Cinema)
local Compagnon = require(script.Parent.Compagnon)
local Panneau = require(script.Parent.Panneau)
local Piece = require(script.Parent.Piece)

local Hud = {}

local HAUTEUR_REFERENCE = 900 -- l'interface est dessinée pour un écran de cette hauteur

local function compteur(parent: Instance, icone: GuiObject): (TextLabel, TextLabel)
	local rangee = Instance.new("Frame")
	rangee.Size = UDim2.fromOffset(250, 52)
	rangee.BackgroundTransparency = 1
	rangee.Parent = parent

	local cadre = Panneau.cadre(8)
	cadre.Position = UDim2.fromOffset(26, 0)
	cadre.Size = UDim2.new(1, -26, 1, 0)
	cadre.Parent = rangee

	local valeur = Panneau.etiquette(27, Panneau.BLANC)
	valeur.Position = UDim2.fromOffset(53, 0)
	valeur.Size = UDim2.new(1, -58, 1, 0)
	valeur.TextXAlignment = Enum.TextXAlignment.Left
	valeur.Parent = cadre

	icone.AnchorPoint = Vector2.new(0, 0.5)
	icone.Position = UDim2.fromScale(0, 0.5)
	icone.Size = UDim2.fromOffset(68, 68)
	icone.ZIndex = 3
	icone.Parent = rangee

	local gain = Panneau.etiquette(20, Panneau.VERT)
	gain.Position = UDim2.new(1, 14, 0, 0)
	gain.Size = UDim2.new(0, 160, 1, 0)
	gain.TextXAlignment = Enum.TextXAlignment.Left
	gain.Parent = rangee
	return valeur, gain
end

local function rond(taille: number): Frame
	local cercle = Panneau.cadre(taille)
	cercle.AnchorPoint = Vector2.new(0.5, 0.5)
	cercle.Size = UDim2.fromOffset(taille, taille)
	return cercle
end

local function portrait(player: Player): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`
	image.ZIndex = 4
	local coins = Instance.new("UICorner")
	coins.CornerRadius = UDim.new(1, 0)
	coins.Parent = image
	return image
end

-- Renvoie une fonction qui affiche une grande annonce au centre.
function Hud.demarrer(reperes: Instance): (string) -> ()
	local player = Players.LocalPlayer
	local total = reperes:GetAttribute("NombreMarches") :: number
	local parEtage = Config.MarchesParEtage

	local ecran = Instance.new("ScreenGui")
	ecran.Name = "Hud"
	ecran.ResetOnSpawn = false
	ecran.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- BARRE DE PROGRESSION
	local haut = Instance.new("Frame")
	haut.AnchorPoint = Vector2.new(0.5, 0)
	haut.Position = UDim2.new(0.5, 0, 0, 6)
	haut.Size = UDim2.fromOffset(620, 110)
	haut.BackgroundTransparency = 1
	haut.Parent = ecran

	local barre = Panneau.cadre(9)
	barre.Position = UDim2.fromOffset(20, 16)
	barre.Size = UDim2.new(1, -40, 0, 16)
	barre.Parent = haut
	local rempli = Instance.new("Frame")
	rempli.BackgroundColor3 = Panneau.OR
	rempli.BorderSizePixel = 0
	rempli.Size = UDim2.fromScale(0, 1)
	rempli.Parent = barre
	local coins = Instance.new("UICorner")
	coins.CornerRadius = UDim.new(0, 9)
	coins.Parent = rempli

	local arrivee = rond(44)
	arrivee.Position = UDim2.fromScale(1, 0.5)
	arrivee.ZIndex = 2
	arrivee.Parent = barre
	local cible = Panneau.etiquette(24, Panneau.OR)
	cible.Size = UDim2.fromScale(1, 1)
	cible.ZIndex = 3
	cible.Parent = arrivee

	local moi = rond(44)
	moi.Position = UDim2.fromScale(0, 0.5)
	moi.ZIndex = 3
	portrait(player).Parent = moi
	moi.Parent = barre

	local droite = Panneau.etiquette(20, Panneau.OR)
	droite.AnchorPoint = Vector2.new(1, 0)
	droite.Position = UDim2.new(1, 0, 0, 50)
	droite.Size = UDim2.fromScale(0.5, 0.22)
	droite.TextXAlignment = Enum.TextXAlignment.Right
	droite.Parent = haut
	local objectif = Panneau.etiquette(23, Panneau.BLANC)
	objectif.Position = UDim2.fromOffset(0, 80)
	objectif.Size = UDim2.new(1, 0, 0, 28)
	objectif.Parent = haut

	-- MONNAIES : les Braises au-dessus des pièces
	local bas = Instance.new("Frame")
	bas.AnchorPoint = Vector2.new(0, 1)
	bas.Position = UDim2.new(0, 14, 1, -18)
	bas.Size = UDim2.fromOffset(250, 122)
	bas.BackgroundTransparency = 1
	local pile = Instance.new("UIListLayout")
	pile.VerticalAlignment = Enum.VerticalAlignment.Bottom
	pile.SortOrder = Enum.SortOrder.LayoutOrder
	pile.Padding = UDim.new(0, 18)
	pile.Parent = bas
	bas.Parent = ecran
	local modele = reperes:WaitForChild("Kebab") :: BasePart
	local iconeBraise = Piece.braise()
	local braises, bonus = compteur(bas, iconeBraise)
	local ligneBraises = iconeBraise.Parent :: Frame
	bonus.TextColor3 = Color3.fromRGB(130, 205, 255)
	local iconePiece = Piece.icone(modele)
	local essence, gain = compteur(bas, iconePiece);
	(iconePiece.Parent :: Frame).LayoutOrder = 2

	-- ANNONCE
	local annonce = Panneau.etiquette(54, Panneau.OR)
	annonce.AnchorPoint = Vector2.new(0.5, 0.5)
	annonce.Size = UDim2.fromOffset(900, 80)
	annonce.Visible = false
	-- dans son propre écran : elle reste lisible pendant les cinématiques
	local ecranAnnonce = Instance.new("ScreenGui")
	ecranAnnonce.Name = "Annonces"
	ecranAnnonce.IgnoreGuiInset = true
	ecranAnnonce.ResetOnSpawn = false
	ecranAnnonce.DisplayOrder = 16
	annonce.Parent = ecranAnnonce
	ecranAnnonce.Parent = player:WaitForChild("PlayerGui")
	local zoom = Instance.new("UIScale")
	zoom.Parent = annonce

	-- même taille apparente sur téléphone et sur grand écran
	local echelles: { UIScale } = {}
	for _, bloc in { haut, bas } do
		local echelle = Instance.new("UIScale")
		echelle.Parent = bloc
		table.insert(echelles, echelle)
	end
	local facteur = 1
	local function ajusterTaille()
		local taille = ecran.AbsoluteSize
		if taille.Y <= 0 then
			return
		end
		facteur = math.clamp(math.min(taille.Y / HAUTEUR_REFERENCE, taille.X / 700), 0.5, 1.4)
		for _, echelle in echelles do
			echelle.Scale = facteur
		end
	end
	ecran:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajusterTaille)

	local function actualiserEssence()
		-- les pièces encore en vol s'ajoutent quand elles touchent le kebab
		local arrivees = (player:GetAttribute("Essence") :: number) - Compagnon.enVol()
		essence.Text = Nombres.court(math.max(arrivees, 0))
	end

	local function actualiserBraises()
		ligneBraises.Visible = player:GetAttribute("Brasier") == true
		braises.Text = Nombres.court(player:GetAttribute("Braises") :: number)
		local niveau = player:GetAttribute("Niveau_Flammes") :: number
		bonus.Text = `pièces x{Nombres.prix(Config.multiplicateurFlammes(niveau))}`
	end

	-- que faire à l'étage 2
	local function objectifFeu(marches: number): string
		if not player:GetAttribute("Brasier") then
			return "Suis la lueur bleue !"
		elseif player:GetAttribute("Niveau_Flammes") == 0 then
			local flammes = Config.amelioration("Flammes") :: Config.Amelioration
			local assez = (player:GetAttribute("Braises") :: number) >= flammes.prix
			return if assez then "Achète les Flammes !" else "Brûle tes pièces au Grand Feu !"
		elseif marches < total then
			return "Monte l'escalier !"
		end
		return "Étage 3 : bientôt !"
	end

	local function actualiserReste()
		local etapes = player:GetAttribute("EtapesCuisine") :: number
		local marches = player:GetAttribute("Marches") :: number
		local pret = Config.kebabPret(etapes)
		gain.Visible = pret
		gain.Text = `+{Nombres.court(player:GetAttribute("ParSeconde") :: number, true)}/s`
		if player:GetAttribute("PorteOuverte") then
			objectif.Text = objectifFeu(marches)
		elseif not pret then
			local etape = Config.EtapesCuisine[etapes + 1]
			objectif.Text = etape.objectif .. " !"
		elseif marches < parEtage then
			objectif.Text = "Monte l'escalier !"
		else
			objectif.Text = `Ouvre la porte : {Nombres.prix(Config.PrixPorte)} pièces`
		end
		local etage = if player:GetAttribute("PorteOuverte") then 2 else 1
		cible.Text = tostring(etage + 1)
		droite.Text = `Étage {etage + 1}`
		local avance = (marches - (etage - 1) * parEtage) / parEtage
		local duree = TweenInfo.new(0.35, Enum.EasingStyle.Quad)
		TweenService:Create(rempli, duree, { Size = UDim2.fromScale(avance, 1) }):Play()
		TweenService:Create(moi, duree, { Position = UDim2.fromScale(avance, 0.5) }):Play()
	end

	player:GetAttributeChangedSignal("Essence"):Connect(actualiserEssence)
	Compagnon.surContact(actualiserEssence)
	for _, nom in { "Brasier", "Braises", "Niveau_Flammes" } do
		player:GetAttributeChangedSignal(nom):Connect(actualiserBraises)
	end
	for _, nom in
		{
			"EtapesCuisine",
			"Marches",
			"ParSeconde",
			"PorteOuverte",
			"Brasier",
			"Braises",
			"Niveau_Flammes",
		}
	do
		player:GetAttributeChangedSignal(nom):Connect(actualiserReste)
	end
	actualiserBraises()
	actualiserEssence()
	actualiserReste()
	ecran.Parent = player:WaitForChild("PlayerGui")
	ajusterTaille()

	local derniere = 0
	return function(message: string)
		derniere += 1
		local numero = derniere
		annonce.Text = message
		-- en cinématique, elle devient un sous-titre dans la bande noire du bas
		local sousTitre = Cinema.enCours()
		annonce.Position = UDim2.fromScale(0.5, if sousTitre then 0.945 else 0.74)
		local taille = if sousTitre then facteur * 0.75 else facteur
		annonce.Visible = true
		zoom.Scale = 0
		TweenService:Create(
			zoom,
			TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = taille }
		):Play()
		task.delay(2.8, function()
			if numero ~= derniere then
				return
			end
			TweenService:Create(zoom, TweenInfo.new(0.25), { Scale = 0 }):Play()
			task.wait(0.25)
			if numero == derniere then
				annonce.Visible = false
			end
		end)
	end
end

return Hud
