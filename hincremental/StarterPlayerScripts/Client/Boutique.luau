--!strict
-- La boutique des gamepass : une fenêtre, ouverte par le bouton à gauche de l'écran
-- ou au comptoir de l'échoppe (workspace.boutique).
-- L'achat passe par la fenêtre officielle de Roblox ; le serveur donne ensuite l'effet.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Panneau = require(script.Parent.Panneau)

local Boutique = {}

local ROBUX = utf8.char(0xE002)
local LARGEUR, HAUTEUR = 960, 500
local GRIS_HAUT, GRIS_BAS = Color3.fromRGB(105, 62, 54), Color3.fromRGB(56, 30, 28)
local VERT_HAUT, VERT_BAS = Color3.fromRGB(110, 215, 85), Color3.fromRGB(38, 125, 40)
local OR_HAUT, OR_BAS = Color3.fromRGB(255, 200, 80), Color3.fromRGB(176, 104, 18)

local player = Players.LocalPlayer

-- prix actuel sur Roblox, ou nil si le gamepass n'est pas en vente
local function prixDe(id: number): number?
	local ok, infos = pcall(function()
		return MarketplaceService:GetProductInfoAsync(id, Enum.InfoType.GamePass)
	end)
	if ok and infos.IsForSale then
		return infos.PriceInRobux
	end
	return nil
end

local function carte(parent: Instance, pass: Config.Pass, ordre: number)
	local cadre = Instance.new("Frame")
	cadre.LayoutOrder = ordre
	cadre.Size = UDim2.fromOffset(212, 366)
	cadre.BackgroundColor3 = Panneau.BLANC
	cadre.BorderSizePixel = 0
	Panneau.degrade(cadre, Color3.fromRGB(58, 28, 20), Color3.fromRGB(16, 9, 9))
	Panneau.arrondi(cadre, UDim.new(0, 14))
	Panneau.trait(cadre, Panneau.BORD, 3)
	cadre.Parent = parent

	local image = Instance.new("ImageLabel")
	image.AnchorPoint = Vector2.new(0.5, 0)
	image.Position = UDim2.new(0.5, 0, 0, 12)
	image.Size = UDim2.fromOffset(126, 126)
	image.BackgroundTransparency = 1
	image.Image = `rbxassetid://{pass.image}`
	Panneau.arrondi(image, UDim.new(0.5, 0))
	image.Parent = cadre

	local nom = Panneau.etiquette(26, Panneau.OR)
	nom.Position = UDim2.fromOffset(0, 142)
	nom.Size = UDim2.new(1, 0, 0, 34)
	nom.Text = pass.nom
	nom.Parent = cadre
	local description = Panneau.etiquette(18, Panneau.BLANC)
	description.Position = UDim2.fromOffset(14, 182)
	description.Size = UDim2.new(1, -28, 0, 96)
	description.TextWrapped = true
	description.TextYAlignment = Enum.TextYAlignment.Top
	description.Text = pass.description
	description.Parent = cadre

	local bouton = Instance.new("TextButton")
	bouton.AnchorPoint = Vector2.new(0.5, 1)
	bouton.Position = UDim2.new(0.5, 0, 1, -18)
	bouton.Size = UDim2.fromOffset(178, 58)
	bouton.BackgroundColor3 = Panneau.BLANC
	bouton.AutoButtonColor = false
	bouton.Text = ""
	Panneau.arrondi(bouton, UDim.new(0, 12))
	Panneau.trait(bouton, Panneau.NOIR, 3)
	local couleurs = Panneau.degrade(bouton, GRIS_HAUT, GRIS_BAS)
	bouton.Parent = cadre
	local texte = Panneau.etiquette(25, Panneau.BLANC)
	texte.Size = UDim2.fromScale(1, 1)
	texte.Parent = bouton

	local prix: number? = nil
	local attribut = "Pass_" .. pass.cle
	local function actualiser()
		if player:GetAttribute(attribut) == true then
			texte.Text = "Débloqué"
			couleurs.Color = ColorSequence.new(OR_HAUT, OR_BAS)
		elseif prix then
			texte.Text = `{ROBUX} {prix}`
			couleurs.Color = ColorSequence.new(VERT_HAUT, VERT_BAS)
		else
			texte.Text = "Bientôt"
			couleurs.Color = ColorSequence.new(GRIS_HAUT, GRIS_BAS)
		end
	end
	bouton.Activated:Connect(function()
		if prix and player:GetAttribute(attribut) ~= true then
			MarketplaceService:PromptGamePassPurchase(player, pass.id)
		else
			Panneau.son("snap.mp3", 0.25, 0.7)
		end
	end)
	player:GetAttributeChangedSignal(attribut):Connect(actualiser)
	actualiser()
	if pass.id ~= 0 then
		task.spawn(function()
			prix = prixDe(pass.id)
			actualiser()
		end)
	end
end

function Boutique.demarrer(annoncer: (string) -> ())
	local interface = player:WaitForChild("PlayerGui")
	local hud = interface:WaitForChild("Hud") :: ScreenGui

	-- BOUTON (dans le Hud : il disparaît avec lui pendant les scènes)
	local ouvrir = Instance.new("TextButton")
	ouvrir.Name = "Boutique"
	ouvrir.AnchorPoint = Vector2.new(0, 0.5)
	ouvrir.Position = UDim2.new(0, 14, 0.5, 0)
	ouvrir.Size = UDim2.fromOffset(104, 104)
	ouvrir.BackgroundColor3 = Panneau.BLANC
	ouvrir.AutoButtonColor = false
	ouvrir.Text = ""
	Panneau.degrade(ouvrir, Color3.fromRGB(190, 52, 22), Color3.fromRGB(74, 14, 10))
	Panneau.arrondi(ouvrir, UDim.new(0, 16))
	Panneau.trait(ouvrir, Panneau.OR, 3)
	local dessin = Instance.new("TextLabel")
	dessin.BackgroundTransparency = 1
	dessin.AnchorPoint = Vector2.new(0.5, 0)
	dessin.Position = UDim2.new(0.5, 0, 0, 10)
	dessin.Size = UDim2.fromOffset(54, 54)
	dessin.Text = "🛒"
	dessin.TextScaled = true
	dessin.Parent = ouvrir
	local legende = Panneau.etiquette(20, Panneau.BLANC)
	legende.Position = UDim2.new(0, 0, 1, -36)
	legende.Size = UDim2.new(1, 0, 0, 26)
	legende.Text = "Boutique"
	legende.Parent = ouvrir
	local zoomBouton = Instance.new("UIScale")
	zoomBouton.Parent = ouvrir
	ouvrir.Parent = hud

	-- FENÊTRE
	local ecran = Instance.new("ScreenGui")
	ecran.Name = "Boutique"
	ecran.ResetOnSpawn = false
	ecran.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ecran.DisplayOrder = 5
	ecran.Enabled = false
	local fenetre = Panneau.cadre(18)
	fenetre.AnchorPoint = Vector2.new(0.5, 0.5)
	fenetre.Position = UDim2.fromScale(0.5, 0.5)
	fenetre.Size = UDim2.fromOffset(LARGEUR, HAUTEUR)
	fenetre.BackgroundTransparency = 0.04
	fenetre.Active = true
	fenetre.Parent = ecran
	local zoom = Instance.new("UIScale")
	zoom.Parent = fenetre

	local titre = Panneau.etiquette(44, Panneau.OR)
	titre.Position = UDim2.fromOffset(0, 16)
	titre.Size = UDim2.new(1, 0, 0, 56)
	titre.Text = "BOUTIQUE"
	titre.Parent = fenetre
	local fermer = Instance.new("TextButton")
	fermer.AnchorPoint = Vector2.new(1, 0)
	fermer.Position = UDim2.new(1, -18, 0, 18)
	fermer.Size = UDim2.fromOffset(52, 52)
	fermer.BackgroundColor3 = Panneau.BLANC
	fermer.AutoButtonColor = false
	fermer.Text = ""
	Panneau.degrade(fermer, Color3.fromRGB(230, 70, 50), Color3.fromRGB(130, 24, 18))
	Panneau.arrondi(fermer, UDim.new(0, 12))
	Panneau.trait(fermer, Panneau.NOIR, 3)
	local croix = Panneau.etiquette(30, Panneau.BLANC)
	croix.Size = UDim2.fromScale(1, 1)
	croix.Text = "X"
	croix.Parent = fermer
	fermer.Parent = fenetre

	local rangee = Instance.new("Frame")
	rangee.Position = UDim2.fromOffset(0, 92)
	rangee.Size = UDim2.new(1, 0, 0, 380)
	rangee.BackgroundTransparency = 1
	rangee.Parent = fenetre
	local ligne = Instance.new("UIListLayout")
	ligne.FillDirection = Enum.FillDirection.Horizontal
	ligne.HorizontalAlignment = Enum.HorizontalAlignment.Center
	ligne.VerticalAlignment = Enum.VerticalAlignment.Center
	ligne.SortOrder = Enum.SortOrder.LayoutOrder
	ligne.Padding = UDim.new(0, 16)
	ligne.Parent = rangee
	for ordre, pass in Config.Passes do
		carte(rangee, pass, ordre)
	end

	-- même taille apparente sur téléphone et sur grand écran
	local facteur = 1
	local function ajuster()
		local taille = hud.AbsoluteSize
		if taille.Y <= 0 then
			return
		end
		facteur =
			math.clamp(math.min(taille.Y / (HAUTEUR + 110), taille.X / (LARGEUR + 60)), 0.3, 1.4)
		zoom.Scale = facteur
		zoomBouton.Scale = math.clamp(math.min(taille.Y / 900, taille.X / 700), 0.5, 1.4)
	end
	hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)
	ajuster()

	local function montrer(oui: boolean)
		if ecran.Enabled == oui then
			return
		end
		ecran.Enabled = oui
		Panneau.son("snap.mp3", 0.3, if oui then 1.2 else 0.9)
		if oui then
			zoom.Scale = facteur * 0.8
			TweenService:Create(
				zoom,
				TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = facteur }
			):Play()
		end
	end
	ouvrir.Activated:Connect(function()
		montrer(not ecran.Enabled)
	end)
	fermer.Activated:Connect(function()
		montrer(false)
	end)
	-- à part : l'échoppe peut arriver plus tard, le reste ne l'attend pas
	task.spawn(function()
		local echoppe = workspace:WaitForChild("boutique") :: Model
		local devant = echoppe:GetPivot() * Vector3.new(0, 4.2, 5)
		local ancre = Panneau.ancre("Comptoir_Boutique", devant)
		local parler = Panneau.bouton(ancre, "Voir les gamepass", 0, 9)
		parler.ObjectText = "Marchand"
		ancre.Parent = workspace
		parler.Triggered:Connect(function()
			montrer(true)
		end)
		-- on s'éloigne : la fenêtre ouverte au comptoir se ferme
		parler.PromptHidden:Connect(function()
			local racine = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if racine and racine:IsA("BasePart") and (racine.Position - devant).Magnitude > 9 then
				montrer(false)
			end
		end)
	end)
	-- une scène commence : la fenêtre se ferme
	hud:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not hud.Enabled then
			montrer(false)
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(_acheteur: Player, id: number, achete: boolean)
			for _, pass in Config.Passes do
				if achete and pass.id ~= 0 and pass.id == id then
					Panneau.son("electronicpingshort.wav", 0.5, 0.9)
					annoncer(`{pass.nom} débloqué !`)
				end
			end
		end
	)
	ecran.Parent = interface
end

return Boutique
