--!strict
-- Le menu d'accueil : la caméra se promène autour de la tour pendant que le jeu charge
-- vraiment ses modèles et ses textures, puis le bouton « Jouer » apparaît.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Panneau = require(script.Parent.Panneau)

local Menu = {}

local SECONDES_MAX = 60 -- une image introuvable ne doit pas bloquer le bouton
local PAQUET = 12
local PAQUETS_A_LA_FOIS = 6
local PART_VISIBLE = 0.45 -- à ce point du chargement, l'écran s'ouvre sur le décor

local VIOLET = Color3.fromRGB(150, 100, 255)
local MENUS = {
	Enum.CoreGuiType.PlayerList,
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.Chat,
	Enum.CoreGuiType.EmotesMenu,
	Enum.CoreGuiType.Health,
}

local player = Players.LocalPlayer

-- Tout est mesuré depuis le pied de la tour : angle (0 = devant la porte), distance, hauteur.
local CENTRE = Vector3.new(-450, 3, -330)
local function autour(angle: number, distance: number, hauteur: number): Vector3
	local a = math.rad(angle)
	return CENTRE + Vector3.new(-math.sin(a) * distance, hauteur, -math.cos(a) * distance)
end

local function entre(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Un passage en douceur de 0 à 1, qui commence à la seconde « debut ».
local function doux(temps: number, debut: number, duree: number): number
	local t = math.clamp((temps - debut) / duree, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

-- La cinématique, en secondes après le départ : la caméra attend devant la grille, file le
-- long du mur, recule jusqu'à voir la tour entière, puis tourne autour sans fin.
local MONTEE = 3.8
local DEBUT_RECUL = 2.3
local RECUL = 4.4
local MOMENT_BOUTON = 4.8 -- « Jouer » arrive quand la tour se dévoile
local TOUR_PAR_SECONDE = 3 -- en degrés
-- à la fin, la tour est à droite et le titre à gauche (tout reste au centre sur un écran étroit)
local COLONNE = 0.25
local DECALAGE_TOUR = 0.25

local function ecranLarge(): boolean
	local taille = workspace.CurrentCamera.ViewportSize
	return taille.X > taille.Y * 1.3
end

local function vue(temps: number, attente: number): (CFrame, number)
	local monte = doux(temps, 0, MONTEE)
	local recule = doux(temps, DEBUT_RECUL, RECUL)
	local tourne = math.max(0, temps - DEBUT_RECUL - RECUL * 0.5)
	-- le tour prend sa vitesse petit à petit
	local angle = 45 * doux(temps, 0.8, DEBUT_RECUL + RECUL - 0.8)
		+ TOUR_PAR_SECONDE * (tourne - 2 * (1 - math.exp(-tourne / 2)))
	-- devant la grille, la caméra avance très lentement
	local distance = entre(108 - 6 * (1 - math.exp(-attente / 5)), 165, monte)
	distance = entre(distance, 600, recule)
	local hauteur = entre(8, 390, monte)
	hauteur = entre(hauteur, 265 - 20 * (1 - math.cos(tourne * 0.06)), recule)

	local levee = entre(math.rad(12), math.rad(50), doux(temps, 0, 1.5))
	levee = entre(levee, math.atan2(306 - hauteur, distance), recule)
	local position = autour(angle, distance, hauteur)
	local champ = entre(entre(66, 80, doux(temps, 0, 1.8)), 74, recule)
	local cote = 0
	if ecranLarge() then
		local taille = workspace.CurrentCamera.ViewportSize
		local bord = math.tan(math.rad(champ / 2)) * taille.X / taille.Y
		cote = math.atan(DECALAGE_TOUR * bord) * recule
	end
	return CFrame.lookAt(position, CENTRE + Vector3.new(0, hauteur, 0))
		* CFrame.Angles(0, cote, 0)
		* CFrame.Angles(levee, 0, 0),
		champ
end
-- Clair de lune du menu. En jeu, seules les lampes éclairent la tour (Brightness 0 dans la map).
local CLAIR_DE_LUNE = {
	Lighting = {
		Ambient = Color3.fromRGB(104, 92, 176),
		OutdoorAmbient = Color3.fromRGB(104, 92, 176),
		Brightness = 1.5,
		-- la lumière vient de l'endroit exact où la lune est dessinée dans le ciel
		ClockTime = 8.6,
		GeographicLatitude = 72,
	},
	-- les fenêtres allumées rayonnent, même au loin
	Bloom = {
		Threshold = 0.9,
		Intensity = 1.1,
		Size = 24,
	},
	ColorCorrection = {
		TintColor = Color3.fromRGB(236, 232, 255),
		Saturation = 0.05,
	},
	Atmosphere = {
		Density = 0.22,
		Offset = 0,
		Haze = 0.6,
	},
}
-- tout ce que le menu a changé et qu'il faut remettre au moment de jouer
local rendre: { () -> () } = {}

local function toutRendre()
	for _, action in rendre do
		action()
	end
	table.clear(rendre)
end

local function poserClairDeLune()
	local avant: { { any } } = {}
	for nom, reglages in CLAIR_DE_LUNE :: any do
		local objet: any = if nom == "Lighting" then Lighting else Lighting:FindFirstChild(nom)
		if objet then
			for cle, valeur in reglages do
				table.insert(avant, { objet, cle, objet[cle] })
				objet[cle] = valeur
			end
		end
	end
	table.insert(rendre, function()
		for _, reglage in avant do
			reglage[1][reglage[2]] = reglage[3]
		end
	end)
end

-- Le joueur n'a ni manette ni menus de Roblox tant qu'il n'a pas cliqué sur Jouer.
local function toutCacher()
	for _, menu in MENUS do
		if StarterGui:GetCoreGuiEnabled(menu) then
			StarterGui:SetCoreGuiEnabled(menu, false)
			table.insert(rendre, function()
				StarterGui:SetCoreGuiEnabled(menu, true)
			end)
		end
	end
	local tactile = GuiService.TouchControlsEnabled
	GuiService.TouchControlsEnabled = false
	table.insert(rendre, function()
		GuiService.TouchControlsEnabled = tactile
	end)
	task.spawn(function()
		local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
		if module then
			local commandes = (require(module) :: any):GetControls()
			local rendu = false
			table.insert(rendre, function()
				rendu = true
				commandes:Enable()
			end)
			if not rendu then
				commandes:Disable()
			end
		end
	end)
end

-- Un seul exemplaire de chaque modèle et de chaque texture : les copies ne coûtent rien de plus.
local function aCharger(racines: { Instance }): { Instance }
	local vus: { [string]: boolean } = {}
	local liste: { Instance } = {}
	local function noter(objet: Instance, cle: string)
		if cle ~= "" and not vus[cle] then
			vus[cle] = true
			table.insert(liste, objet)
		end
	end
	for _, racine in racines do
		for _, objet in racine:GetDescendants() do
			if objet:IsA("MeshPart") then
				noter(objet, objet.MeshId)
			elseif objet:IsA("SurfaceAppearance") then
				-- un script n'a pas le droit de lire ses images : on se repère à la pièce qui la porte
				local piece = objet.Parent
				noter(objet, if piece and piece:IsA("MeshPart") then "SA" .. piece.MeshId else "")
			elseif
				objet:IsA("Decal")
				or objet:IsA("ParticleEmitter")
				or objet:IsA("Beam")
				or objet:IsA("Trail")
			then
				noter(objet, (objet :: any).Texture)
			elseif objet:IsA("ImageLabel") or objet:IsA("ImageButton") then
				noter(objet, (objet :: any).Image)
			elseif objet:IsA("SpecialMesh") then
				noter(objet, objet.MeshId .. objet.TextureId)
			elseif objet:IsA("Sky") then
				noter(objet, objet.SkyboxFt)
			elseif objet:IsA("Sound") then
				noter(objet, objet.SoundId)
			end
		end
	end
	return liste
end

local function charger(liste: { Instance }, fin: number, avance: (number) -> ())
	local suivant, finis = 1, 0
	local total = #liste
	for _ = 1, PAQUETS_A_LA_FOIS do
		task.spawn(function()
			while suivant <= total and os.clock() < fin do
				local debut = suivant
				suivant += PAQUET
				local paquet = table.move(liste, debut, math.min(debut + PAQUET - 1, total), 1, {})
				pcall(ContentProvider.PreloadAsync, ContentProvider, paquet)
				finis += #paquet
				avance(finis / total)
			end
		end)
	end
	while finis < total and os.clock() < fin do
		task.wait()
	end
	avance(1)
end

local function fondre(objet: GuiObject, transparence: number, duree: number): Tween
	local tween = TweenService:Create(
		objet,
		TweenInfo.new(duree, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ BackgroundTransparency = transparence }
	)
	tween:Play()
	return tween
end

-- La caméra reste devant la grille jusqu'à l'appel de « partir ».
local function filmer(): { ou: () -> CFrame, partir: () -> (), arreter: () -> () }
	local camera = workspace.CurrentCamera
	local debut = os.clock()
	local depart: number? = nil
	local souris = Vector2.zero
	local derniere = camera.CFrame
	local ailes = workspace:FindFirstChild("Moulin_Ailes", true) :: Model?
	local axe = if ailes then ailes:GetPivot() else CFrame.identity
	local champAvant = camera.FieldOfView

	local lien = RunService.PreRender:Connect(function(dt: number)
		local maintenant = os.clock()
		local plan, champ = vue(if depart then maintenant - depart else 0, maintenant - debut)
		-- le décor suit un peu la souris
		local taille = camera.ViewportSize
		local pointeur = UserInputService:GetMouseLocation()
		local vise = Vector2.new(pointeur.X / taille.X - 0.5, pointeur.Y / taille.Y - 0.5)
		souris = souris:Lerp(vise, 1 - math.exp(-3 * dt))
		derniere = plan * CFrame.Angles(-souris.Y * 0.05, -souris.X * 0.08, 0)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = derniere
		camera.FieldOfView = champ
		if ailes then
			ailes:PivotTo(axe * CFrame.Angles(0, 0, maintenant * 0.45))
		end
	end)
	local function arreter()
		lien:Disconnect()
		camera.FieldOfView = champAvant
	end
	table.insert(rendre, arreter)
	return {
		ou = function()
			return derniere
		end,
		partir = function()
			-- sans les grands mouvements pour ceux qui les ont coupés dans Roblox
			depart = os.clock() - (if GuiService.ReducedMotionEnabled then MONTEE + RECUL else 0)
		end,
		arreter = arreter,
	}
end
local function creerBarre(ecran: Instance): (Frame, Frame, TextLabel)
	local barre = Instance.new("Frame")
	barre.Name = "Barre"
	barre.AnchorPoint = Vector2.new(0.5, 0.5)
	barre.Position = UDim2.fromScale(0.5, 0.82)
	barre.Size = UDim2.new(0.42, 60, 0, 22)
	barre.BackgroundColor3 = Color3.fromRGB(18, 12, 40)
	barre.BackgroundTransparency = 0.2
	barre.ZIndex = 3
	Panneau.arrondi(barre, UDim.new(1, 0))
	Panneau.trait(barre, Panneau.OR, 2)
	local plein = Instance.new("Frame")
	plein.Size = UDim2.fromScale(0, 1)
	plein.BackgroundColor3 = Panneau.BLANC
	plein.ZIndex = 3
	Panneau.arrondi(plein, UDim.new(1, 0))
	local couleurs = Panneau.degrade(plein, Color3.fromRGB(190, 140, 255), VIOLET)
	couleurs.Rotation = 90
	plein.Parent = barre
	local etat = Panneau.etiquette(20, Panneau.BLANC)
	etat.AnchorPoint = Vector2.new(0.5, 1)
	etat.Position = UDim2.new(0.5, 0, 0, -10)
	etat.Size = UDim2.fromOffset(500, 28)
	etat.ZIndex = 3
	etat.Parent = barre
	barre.Parent = ecran
	return barre, plein, etat
end

local function creerBouton(ecran: Instance): TextButton
	local bouton = Instance.new("TextButton")
	bouton.Name = "Jouer"
	bouton.AnchorPoint = Vector2.new(0.5, 0.5)
	bouton.Position = if ecranLarge()
		then UDim2.fromScale(COLONNE, 0.62)
		else UDim2.fromScale(0.5, 0.8)
	bouton.Size = UDim2.fromOffset(300, 84)
	bouton.BackgroundColor3 = Panneau.BLANC
	bouton.AutoButtonColor = false
	bouton.Text = ""
	bouton.ZIndex = 3
	Panneau.degrade(bouton, Color3.fromRGB(126, 78, 226), Color3.fromRGB(56, 28, 128))
	Panneau.arrondi(bouton, UDim.new(0, 16))
	Panneau.trait(bouton, Panneau.OR, 4)
	local texte = Panneau.etiquette(44, Panneau.BLANC)
	texte.Text = "JOUER"
	texte.Size = UDim2.fromScale(1, 1)
	texte.ZIndex = 3
	texte.Parent = bouton
	local zoom = Instance.new("UIScale")
	zoom.Scale = 0
	zoom.Parent = bouton
	bouton.Parent = ecran

	local function grossir(taille: number, duree: number)
		TweenService:Create(
			zoom,
			TweenInfo.new(duree, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = taille }
		):Play()
	end
	grossir(1, 0.5)
	bouton.MouseEnter:Connect(function()
		grossir(1.08, 0.18)
	end)
	bouton.MouseLeave:Connect(function()
		grossir(1, 0.18)
	end)
	return bouton
end

local function attendrePret()
	while not player:GetAttribute("Pret") do
		player:GetAttributeChangedSignal("Pret"):Wait()
	end
end

-- Affiche le menu et attend le clic sur Jouer. L'écran est alors noir : on peut préparer
-- le jeu derrière, puis appeler la fonction rendue pour ouvrir sur la tour.
function Menu.demarrer(): () -> ()
	local ecran = player:WaitForChild("PlayerGui"):WaitForChild("Chargement", 10)
	if not ecran or not ecran:IsA("ScreenGui") then
		attendrePret()
		return function() end
	end
	ecran:SetAttribute("Pris", true)
	local fond = ecran:WaitForChild("Fond") :: Frame
	local titre = ecran:WaitForChild("Titre") :: TextLabel
	local noir = Instance.new("Frame")
	noir.Name = "Noir"
	noir.Size = UDim2.fromScale(1, 1)
	noir.BackgroundColor3 = Color3.new()
	noir.BackgroundTransparency = 1
	noir.BorderSizePixel = 0
	noir.Parent = ecran

	toutCacher()
	poserClairDeLune()
	local barre, plein, etat = creerBarre(ecran)

	local montre = 0
	local function afficher(avance: number, texte: string)
		montre = math.max(montre, avance)
		etat.Text = `{texte}  {math.floor(montre * 100)} %`
		TweenService
			:Create(
				plein,
				TweenInfo.new(0.25),
				{ Size = UDim2.fromScale(math.max(montre, 0.05), 1) }
			)
			:Play()
	end

	local fin = os.clock() + SECONDES_MAX
	afficher(0.02, "La nuit tombe sur le village")
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	-- le décor du menu arrive en entier, même loin du joueur
	local dehors: { Instance } = { Lighting }
	for _, nom in { "relief", "village", "toit_de_la_tour", "etages", "tour" } do
		local modele = workspace:WaitForChild(nom, 10)
		if modele then
			table.insert(dehors, modele)
		end
	end
	afficher(0.08, "La nuit tombe sur le village")

	-- d'abord ce que la caméra montre, ensuite l'intérieur de la tour
	charger(aCharger(dehors), fin, function(part)
		afficher(0.08 + part * (PART_VISIBLE - 0.08), "Les maisons s'allument")
	end)
	local film = filmer()
	local ouverture = fondre(fond, 1, 1.2)
	charger(aCharger({ workspace, ReplicatedStorage } :: { Instance }), fin, function(part)
		afficher(PART_VISIBLE + part * (0.97 - PART_VISIBLE), "Les pierres de la tour se posent")
	end)
	afficher(0.98, "Le kebab retrouve sa broche")
	attendrePret()
	afficher(1, "C'est prêt")
	task.wait(0.35)
	if ouverture.PlaybackState ~= Enum.PlaybackState.Completed then
		ouverture.Completed:Wait()
	end
	barre:Destroy()
	fond.Visible = false

	film.partir()
	if ecranLarge() then
		TweenService:Create(
			titre,
			TweenInfo.new(1.6, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
			{ Position = UDim2.fromScale(COLONNE, 0.4) }
		):Play()
	end
	if not GuiService.ReducedMotionEnabled then
		task.wait(MOMENT_BOUTON)
	end
	local bouton = creerBouton(ecran)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = bouton
	end
	bouton.Activated:Wait()
	GuiService.SelectedObject = nil
	Panneau.son("electronicpingshort.wav", 0.5, 0.8)

	-- la caméra plonge vers la porte de la tour, puis tout devient noir
	local depart = film.ou()
	film.arreter()
	bouton:Destroy()
	local camera = workspace.CurrentCamera
	local champ = camera.FieldOfView
	TweenService:Create(titre, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
	local contour = titre:FindFirstChildOfClass("UIStroke")
	if contour then
		TweenService:Create(contour, TweenInfo.new(0.4), { Transparency = 1 }):Play()
	end
	noir.BackgroundTransparency = 1
	local arrivee = depart:Lerp(CFrame.lookAt(autour(0, 190, 30), autour(0, 60, 16)), 0.4)
	local plongee = TweenService:Create(
		camera,
		TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = arrivee, FieldOfView = 40 }
	)
	plongee:Play()
	task.wait(0.35)
	fondre(noir, 0, 0.7).Completed:Wait()

	return function()
		plongee:Cancel()
		toutRendre()
		camera.FieldOfView = champ
		camera.CameraType = Enum.CameraType.Custom
		local personnage = player.Character
		local humain = personnage and personnage:FindFirstChildOfClass("Humanoid")
		if humain then
			camera.CameraSubject = humain
		end
		task.wait(0.4)
		fondre(noir, 1, 0.8).Completed:Wait()
		ecran:Destroy()
	end
end

-- Si le menu a planté : on retire son écran et le jeu commence normalement.
function Menu.secours(): () -> ()
	attendrePret()
	return function()
		local ecran = player:WaitForChild("PlayerGui"):FindFirstChild("Chargement")
		if ecran then
			ecran:Destroy()
		end
		toutRendre()
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end

return Menu
