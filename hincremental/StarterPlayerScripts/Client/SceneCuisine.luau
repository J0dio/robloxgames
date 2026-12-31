--!strict
-- La cuisine en première personne : caméra, mains du joueur, aliments et gestes à faire.
-- Tout se passe chez le joueur : les autres ne voient rien et ne sont pas gênés.
-- Les aliments sont des copies des pièces de workspace.cuisine_kebab.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Cinema = require(script.Parent.Cinema)
local Panneau = require(script.Parent.Panneau)

local SceneCuisine = {}

local COUPS_DE_COUTEAU = 3
local SECONDES_DE_SAUCE = 2.2
local GOUTTES = 120
local GROSSEUR_BRAS = 0.5 -- vus de si près, les bras normaux cachent tout
local MANCHE = Color3.fromRGB(235, 228, 215)
local ZONE_VERTE = 0.26 -- largeur de la zone à viser, entre 0 et 1
local TOURS_CURSEUR = 0.45 -- allers-retours du curseur par seconde

type Vue = { position: Vector3, tangage: number, lacet: number }
type Main = {
	cote: number, -- -1 gauche, 1 droite
	position: Vector3,
	repos: Vector3, -- position par rapport à la caméra
	auRepos: boolean,
	morceaux: { BasePart }, -- de la main vers l'épaule
}

local PIECES = {
	planche = "Cuisine_Planche",
	pains = "Cuisine_Pains_2",
	pain = "Cuisine_Pains_1",
	broche = "Cuisine_Broche_Viande_2",
	plat = "Cuisine_Broche_Plat_2",
	braises = "Cuisine_Braises",
	viande = "Cuisine_Viande_Coupee",
	couteau = "Cuisine_Couteau",
	manche = "Cuisine_Couteau_Manche",
	salade = "Cuisine_Garniture_Salade",
	tomate = "Cuisine_Garniture_Tomate",
	oignon = "Cuisine_Garniture_Oignon",
	louche = "Cuisine_Louche_1",
}

local function animer(
	duree: number,
	style: Enum.EasingStyle,
	sens: Enum.EasingDirection,
	image: (number) -> ()
)
	local debut = os.clock()
	while true do
		local a = math.min((os.clock() - debut) / duree, 1)
		image(TweenService:GetValue(a, style, sens))
		if a >= 1 then
			return
		end
		RunService.RenderStepped:Wait()
	end
end

local function doux(duree: number, image: (number) -> ())
	animer(duree, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, image)
end

local function son(nom: string, volume: number, vitesse: number)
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

local function versVue(cadre: CFrame): Vue
	local tangage, lacet = cadre:ToOrientation()
	return { position = cadre.Position, tangage = tangage, lacet = lacet }
end

local function lireDecor(): { [string]: BasePart }?
	local cuisine = workspace:FindFirstChild("cuisine_kebab")
	if not cuisine then
		return nil
	end
	local decor: { [string]: BasePart } = {}
	for cle, nom in PIECES do
		local piece = cuisine:FindFirstChild(nom, true)
		if not (piece and piece:IsA("BasePart")) then
			return nil
		end
		decor[cle] = piece
	end
	return decor
end

-- Les bras du joueur, avec sa forme et sa couleur de peau.
local function creerBras(personnage: Model?, parent: Instance): { Main }
	local mains: { Main } = {
		{
			cote = -1,
			position = Vector3.zero,
			repos = Vector3.new(-1.3, -1.9, -2.1),
			auRepos = true,
			morceaux = {},
		},
		{
			cote = 1,
			position = Vector3.zero,
			repos = Vector3.new(1.3, -1.9, -2.1),
			auRepos = true,
			morceaux = {},
		},
	}
	if not personnage then
		return mains
	end
	local modele = Instance.new("Model")
	modele.Name = "Bras"
	for _, main in mains do
		local cote = if main.cote < 0 then "Left" else "Right"
		for _, nom in { cote .. "Hand", cote .. "LowerArm", cote .. "UpperArm", cote .. " Arm" } do
			local original = personnage:FindFirstChild(nom)
			if original and original:IsA("BasePart") then
				local morceau = original:Clone()
				for _, enfant in morceau:GetDescendants() do
					if not (enfant:IsA("SurfaceAppearance") or enfant:IsA("SpecialMesh")) then
						enfant:Destroy()
					end
				end
				morceau.Size *= GROSSEUR_BRAS
				if morceau:IsA("MeshPart") then
					morceau.TextureID = "" -- couleur de peau unie
				end
				morceau.Anchored = true
				morceau.CanCollide = false
				morceau.CanQuery = false
				morceau.CanTouch = false
				morceau.CastShadow = false
				morceau.LocalTransparencyModifier = 0
				morceau.Parent = modele
				table.insert(main.morceaux, morceau)
			end
		end
		-- le dernier morceau est allongé pour sortir de l'écran
		local dernier = main.morceaux[#main.morceaux]
		if dernier then
			dernier.Size = Vector3.new(dernier.Size.X * 1.15, 5, dernier.Size.Z * 1.15)
			if #main.morceaux > 1 then
				dernier.Color = MANCHE
			end
		end
	end
	modele.Parent = parent
	return mains
end

local function placerBras(main: Main, camera: CFrame)
	local epaule = camera * Vector3.new(main.cote * 2.3, -3.2, 0.6)
	local axe = epaule - main.position
	if axe.Magnitude < 0.1 then
		return
	end
	axe = axe.Unit
	local droite = camera.RightVector
	droite = (droite - axe * droite:Dot(axe)).Unit
	local hauteur = 0
	for numero, morceau in main.morceaux do
		local longueur = morceau.Size.Y
		-- la prise se fait au milieu de la main ; les morceaux se chevauchent un peu
		local centre = if numero == 1 and #main.morceaux > 1
			then 0
			else hauteur + longueur / 2 - 0.1
		if #main.morceaux == 1 then
			centre = longueur / 2 - 0.3
		end
		morceau.CFrame = CFrame.fromMatrix(main.position + axe * centre, droite, axe)
		hauteur = centre + longueur / 2
	end
end

-- INTERFACE DE LA SCÈNE ----------------------------------------------------
local function creerEcran(player: Player)
	local ecran = Instance.new("ScreenGui")
	ecran.Name = "SceneCuisine"
	ecran.IgnoreGuiInset = true
	ecran.ResetOnSpawn = false
	ecran.DisplayOrder = 20
	ecran.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- toute la surface sert de bouton : pratique au doigt
	local surface = Instance.new("TextButton")
	surface.Size = UDim2.fromScale(1, 1)
	surface.BackgroundTransparency = 1
	surface.Text = ""
	surface.AutoButtonColor = false
	surface.Modal = true
	surface.ZIndex = 2
	surface.Parent = ecran

	local bloc = Instance.new("Frame")
	bloc.AnchorPoint = Vector2.new(0.5, 1)
	bloc.Position = UDim2.fromScale(0.5, 0.88)
	bloc.Size = UDim2.fromOffset(640, 100)
	bloc.BackgroundTransparency = 1
	bloc.Parent = ecran
	local echelle = Instance.new("UIScale")
	echelle.Parent = bloc

	local consigne = Panneau.etiquette(34, Panneau.BLANC)
	consigne.Size = UDim2.new(1, 0, 0, 44)
	consigne.Parent = bloc

	local jauge = Panneau.cadre(10)
	jauge.AnchorPoint = Vector2.new(0.5, 1)
	jauge.Position = UDim2.new(0.5, 0, 1, -6)
	jauge.Size = UDim2.fromOffset(420, 26)
	jauge.Visible = false
	jauge.Parent = bloc
	local zone = Instance.new("Frame")
	zone.BorderSizePixel = 0
	zone.BackgroundColor3 = Panneau.VERT
	zone.Parent = jauge
	local coins = Instance.new("UICorner")
	coins.CornerRadius = UDim.new(0, 10)
	coins.Parent = zone
	local curseur = Instance.new("Frame")
	curseur.AnchorPoint = Vector2.new(0.5, 0.5)
	curseur.Size = UDim2.fromOffset(10, 42)
	curseur.BorderSizePixel = 0
	curseur.BackgroundColor3 = Panneau.BLANC
	curseur.ZIndex = 3
	curseur.Parent = jauge
	local contour = Instance.new("UIStroke")
	contour.Color = Panneau.NOIR
	contour.Thickness = 3
	contour.Parent = curseur

	local fondu = Instance.new("Frame")
	fondu.Size = UDim2.fromScale(1, 1)
	fondu.BackgroundColor3 = Color3.new()
	fondu.BackgroundTransparency = 1
	fondu.ZIndex = 10
	fondu.Parent = ecran

	ecran.Parent = player:WaitForChild("PlayerGui")
	echelle.Scale = math.clamp(ecran.AbsoluteSize.Y / 900, 0.55, 1.4)
	return {
		ecran = ecran,
		surface = surface,
		consigne = consigne,
		jauge = jauge,
		zone = zone,
		curseur = curseur,
		fondu = fondu,
	}
end

-- Clic, doigt, espace ou bouton A de la manette. Bloque ces touches pour le personnage.
local function creerAction(surface: TextButton): (InputContext, InputAction)
	local contexte = Instance.new("InputContext")
	contexte.Name = "SceneCuisine"
	contexte.Priority = 5000
	contexte.Sink = true
	local action = Instance.new("InputAction")
	action.Name = "Geste"
	action.Type = Enum.InputActionType.Bool
	action.Parent = contexte
	local toucher = Instance.new("InputBinding")
	toucher.UIButton = surface
	toucher.Parent = action
	for _, touche in { Enum.KeyCode.Space, Enum.KeyCode.ButtonA } do
		local liaison = Instance.new("InputBinding")
		liaison.KeyCode = touche
		liaison.Parent = action
	end
	contexte.Parent = ReplicatedStorage
	return contexte, action
end

-- LA SCÈNE -----------------------------------------------------------------
local function raconter(
	decor: { [string]: BasePart },
	ui: any,
	action: InputAction,
	dossier: Folder,
	mains: { Main },
	poserVue: (Vue) -> (),
	lireVue: () -> Vue,
	kebabFini: () -> ()
)
	local gauche, droite = mains[1], mains[2]
	-- repère du cuisinier sur la planche : x à droite, y en haut, z vers lui
	local planche = decor.planche.CFrame * CFrame.new(0, decor.planche.Size.Y / 2, 0)
	local broche = decor.broche.CFrame
	local grille = decor.braises.CFrame * CFrame.new(0, 1.31, 0)

	local vuePlanche =
		versVue(planche * CFrame.lookAt(Vector3.new(0, 4, 4), Vector3.new(0, 0.3, 0)))
	local vuePains =
		versVue(planche * CFrame.lookAt(Vector3.new(-1.8, 4, 4), Vector3.new(-4, 0.3, 0)))
	local vueBroche =
		versVue(broche * CFrame.lookAt(Vector3.new(0, 0.9, -5.6), Vector3.new(0, -1.3, 0)))
	local vueGrille =
		versVue(grille * CFrame.lookAt(Vector3.new(0, 2.7, -4.9), Vector3.new(0, -0.3, -1.2)))

	local function regarder(vue: Vue, duree: number)
		local depart = lireVue()
		local tour = (vue.lacet - depart.lacet + math.pi) % (2 * math.pi) - math.pi
		doux(duree, function(a)
			poserVue({
				position = depart.position:Lerp(vue.position, a),
				tangage = depart.tangage + (vue.tangage - depart.tangage) * a,
				lacet = depart.lacet + tour * a,
			})
		end)
	end

	local function copier(cle: string, taille: Vector3, cadre: CFrame): BasePart
		local piece = decor[cle]:Clone()
		piece.Size = taille
		piece.CFrame = cadre
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CanTouch = false
		piece.LocalTransparencyModifier = 0
		piece.Parent = dossier
		return piece
	end

	local function bouger(main: Main, but: Vector3, duree: number)
		local depart = main.position
		main.auRepos = false
		doux(duree, function(a)
			main.position = depart:Lerp(but, a)
		end)
	end

	-- la main emmène l'objet jusqu'à son but, en passant un peu au-dessus
	local function porter(main: Main, objet: BasePart, but: CFrame, duree: number, prise: Vector3)
		local depart = objet.CFrame
		main.auRepos = false
		doux(duree, function(a)
			local cadre = depart:Lerp(but, a) + Vector3.new(0, math.sin(a * math.pi) * 0.8, 0)
			objet.CFrame = cadre
			main.position = cadre.Position + prise
		end)
	end

	local function tasser(objet: BasePart)
		local taille = objet.Size
		animer(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out, function(a)
			objet.Size = Vector3.new(
				taille.X * (1.2 - 0.2 * a),
				taille.Y * (0.55 + 0.45 * a),
				taille.Z * (1.2 - 0.2 * a)
			)
		end)
	end

	local function particules(
		parent: Instance,
		texture: string,
		couleur: Color3,
		taille: number,
		vitesse: number
	): ParticleEmitter
		local emetteur = Instance.new("ParticleEmitter")
		emetteur.Texture = texture
		emetteur.Color = ColorSequence.new(couleur)
		emetteur.Size = NumberSequence.new(taille * 0.4, taille)
		emetteur.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		emetteur.Lifetime = NumberRange.new(0.7, 1.4)
		emetteur.Speed = NumberRange.new(vitesse * 0.5, vitesse)
		emetteur.SpreadAngle = Vector2.new(35, 35)
		emetteur.Rotation = NumberRange.new(0, 360)
		emetteur.EmissionDirection = Enum.NormalId.Top
		emetteur.Rate = 0
		emetteur.Parent = parent
		return emetteur
	end
	local FUMEE = "rbxasset://textures/particles/smoke_main.dds"
	local ETINCELLE = "rbxasset://textures/particles/sparkles_main.dds"

	local function dire(message: string, couleur: Color3?)
		ui.consigne.Text = message
		ui.consigne.TextColor3 = couleur or Panneau.BLANC
	end

	-- 1. LE PAIN
	poserVue(vuePlanche)
	TweenService:Create(ui.fondu, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
	dire("D'abord, le pain...")
	task.wait(0.4)
	local pile = decor.pains.CFrame * CFrame.new(0, decor.pains.Size.Y / 2, 0)
	task.spawn(regarder, vuePains, 0.6)
	bouger(gauche, pile.Position + Vector3.new(0, 0.3, 0), 0.65)
	local pain = copier("pain", Vector3.new(2.6, 0.4, 2.2), pile * CFrame.new(0, 0.1, 0))
	task.spawn(regarder, vuePlanche, 0.8)
	porter(
		gauche,
		pain,
		planche * CFrame.new(0, 0.2, 0.1),
		0.85,
		planche:VectorToWorldSpace(Vector3.new(-1.2, 0.2, 0.2))
	)
	son("splat.wav", 0.25, 1.4)
	gauche.auRepos = true
	tasser(pain)

	-- 2. LA VIANDE
	local couteau = copier("couteau", decor.couteau.Size, CFrame.identity)
	local manche = copier("manche", decor.manche.Size, CFrame.identity)
	local ecartLame = decor.manche.CFrame:ToObjectSpace(decor.couteau.CFrame)
	local vueCoupe = CFrame.new(vueBroche.position) * CFrame.fromOrientation(0, vueBroche.lacet, 0)
	-- lame pointée vers la viande, tranchant vers le bas
	local axeLame = vueCoupe:VectorToWorldSpace(Vector3.new(-0.62, 0.08, -0.78)).Unit
	local travers = Vector3.new(0, 1, 0):Cross(axeLame).Unit
	local orientation = CFrame.fromMatrix(Vector3.zero, axeLame, travers)
	local tenirCouteau = RunService.RenderStepped:Connect(function()
		manche.CFrame = CFrame.new(droite.position) * orientation
		couteau.CFrame = manche.CFrame * ecartLame
	end)
	dire("")
	regarder(vueBroche, 1)
	bouger(droite, vueCoupe * Vector3.new(1.25, 0.1, -2.3), 0.3)

	local plat = decor.plat.CFrame * CFrame.new(0, decor.plat.Size.Y / 2, 0)
	local tranches: { BasePart } = {}
	for coup = 1, COUPS_DE_COUTEAU do
		dire(`Clique pour couper ! {coup - 1}/{COUPS_DE_COUTEAU}`)
		action.Pressed:Wait()
		son("swordslash.wav", 0.4, 0.9 + coup * 0.1)
		bouger(droite, vueCoupe * Vector3.new(1.15, -1.5, -2.35), 0.18)
		dire(`Clique pour couper ! {coup}/{COUPS_DE_COUTEAU}`, Panneau.VERT)
		local x = (coup - 2) * 0.75
		local haut = broche * CFrame.new(x, 0.1, -1.75) * CFrame.Angles(math.rad(80), 0, 0)
		local bas = plat * CFrame.new(x, 0.25, -1.5) * CFrame.Angles(0, coup, 0)
		local tranche = copier("viande", Vector3.new(1.5, 0.35, 0.8), haut)
		table.insert(tranches, tranche)
		task.spawn(function()
			animer(0.45, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out, function(a)
				tranche.CFrame = haut:Lerp(bas, a)
			end)
		end)
		bouger(droite, vueCoupe * Vector3.new(1.25, 0.1, -2.3), 0.22)
	end
	task.wait(0.3)
	tenirCouteau:Disconnect()
	couteau:Destroy()
	manche:Destroy()

	-- 3. LA CUISSON
	dire("")
	local milieu = plat * Vector3.new(0, 0.5, -1.5)
	bouger(droite, milieu, 0.3)
	for _, tranche in tranches do
		tranche:Destroy()
	end
	local viande =
		copier("viande", Vector3.new(2.3, 0.45, 1.3), CFrame.new(milieu) * broche.Rotation)
	local surGrille = grille * CFrame.new(0, 0.25, -1.2)
	task.spawn(regarder, vueGrille, 0.95)
	porter(droite, viande, surGrille, 1, Vector3.new(0, 0.35, 0))
	droite.auRepos = true
	son("splat.wav", 0.3, 1.8)

	local peau = viande:FindFirstChildOfClass("SurfaceAppearance")
	local fumee = particules(viande, FUMEE, Color3.fromRGB(215, 205, 195), 2, 3)
	fumee.Rate = 14
	local etincelles = particules(viande, ETINCELLE, Color3.fromRGB(255, 150, 50), 0.6, 9)
	etincelles.LightEmission = 1
	etincelles.Rate = 8

	ui.jauge.Visible = true
	ui.zone.Size = UDim2.fromScale(ZONE_VERTE, 1)
	ui.zone.Position = UDim2.fromScale(0.62 - ZONE_VERTE / 2, 0)
	dire("Clique dans le vert !")
	local debut = os.clock()
	local pressions = 0
	local ecoute = action.Pressed:Connect(function()
		pressions += 1
	end)
	local vues = 0
	local messageJusqua = 0
	while true do
		local t = os.clock() - debut
		local phase = (t * TOURS_CURSEUR * 2) % 2
		local place = if phase > 1 then 2 - phase else phase
		ui.curseur.Position = UDim2.fromScale(place, 0.5)
		if peau then
			local cuisson = math.min(t / 5, 1)
			peau.Color = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(150, 115, 95), cuisson)
		end
		if pressions > vues then
			vues = pressions
			if math.abs(place - 0.62) <= ZONE_VERTE / 2 then
				break
			end
			-- raté : une grosse flamme, et on réessaie
			dire(if place < 0.62 then "Trop tôt !" else "Trop tard !", Panneau.ROUGE)
			messageJusqua = t + 0.9
			etincelles:Emit(30)
			fumee:Emit(8)
			son("snap.mp3", 0.4, 0.8)
		elseif messageJusqua > 0 and t > messageJusqua then
			messageJusqua = 0
			dire("Clique dans le vert !")
		end
		RunService.RenderStepped:Wait()
	end
	ecoute:Disconnect()
	ui.jauge.Visible = false
	dire("Parfait !", Panneau.VERT)
	son("electronicpingshort.wav", 0.35, 1.2)
	etincelles:Emit(20)
	-- la viande saute et se retourne
	doux(0.6, function(a)
		viande.CFrame = surGrille
			* CFrame.new(0, math.sin(a * math.pi) * 1.6, 0)
			* CFrame.Angles(a * 2 * math.pi, 0, 0)
	end)
	fumee.Rate = 5
	etincelles.Rate = 0
	bouger(droite, viande.Position + Vector3.new(0, 0.35, 0), 0.3)
	dire("")
	task.spawn(regarder, vuePlanche, 1)
	porter(droite, viande, planche * CFrame.new(0, 0.55, 0.1), 1.1, Vector3.new(0, 0.35, 0))
	son("splat.wav", 0.3, 1.2)
	viande.Size = Vector3.new(1.9, 0.4, 1.1)
	tasser(viande)
	fumee.Rate = 0

	-- 4. LA GARNITURE
	dire("La garniture !")
	local garniture: { BasePart } = { pain, viande }
	local couches = {
		{ cle = "salade", taille = Vector3.new(1.9, 0.4, 1.5), hauteur = 0.65 },
		{ cle = "tomate", taille = Vector3.new(1.4, 0.45, 1.1), hauteur = 0.8 },
		{ cle = "oignon", taille = Vector3.new(1.2, 0.35, 0.9), hauteur = 1 },
	}
	for numero, couche in couches do
		local main = if numero % 2 == 0 then gauche else droite
		local dehors = planche * Vector3.new(main.cote * 5.5, 1.6, 0.6)
		bouger(main, dehors, 0.22)
		local objet = copier(couche.cle, couche.taille, CFrame.new(dehors) * planche.Rotation)
		table.insert(garniture, objet)
		porter(
			main,
			objet,
			planche * CFrame.new(0, couche.hauteur, 0.1),
			0.42,
			planche:VectorToWorldSpace(Vector3.new(main.cote * 0.5, 0.35, 0.2))
		)
		main.auRepos = true
		son("splat.wav", 0.25, 1.2 + numero * 0.15)
		tasser(objet)
	end

	-- 5. LA SAUCE
	dire("Maintiens pour la sauce !")
	local louche = copier("louche", decor.louche.Size, CFrame.identity)
	local bout = Vector3.new(0, -0.75, 0)
	local tenirLouche = RunService.RenderStepped:Connect(function()
		louche.CFrame = CFrame.new(droite.position + bout) * planche.Rotation
	end)
	local function trajet(a: number): Vector3
		return planche * Vector3.new(-0.85 + 1.7 * a, 1.2, 0.1 + math.sin(a * 6 * math.pi) * 0.42)
	end
	local au_dessus = Vector3.new(0, 1.7, 0)
	bouger(droite, trajet(0) + au_dessus, 0.4)
	ui.jauge.Visible = true
	ui.curseur.Visible = false
	ui.zone.Position = UDim2.fromScale(0, 0)
	local verse = 0
	local gouttes = 0
	local derniere = os.clock()
	while verse < 1 do
		local maintenant = os.clock()
		if action:GetState() then
			verse = math.min(verse + (maintenant - derniere) / SECONDES_DE_SAUCE, 1)
		end
		derniere = maintenant
		ui.zone.Size = UDim2.fromScale(verse, 1)
		droite.position = trajet(verse) + au_dessus
		while gouttes < verse * GOUTTES do
			gouttes += 1
			local a = gouttes / GOUTTES
			local but = trajet(a)
			-- la garniture est bombée : la sauce descend sur les bords
			local ecart = planche:PointToObjectSpace(but)
			but -= Vector3.new(0, 0.55 * (ecart.X ^ 2 + (ecart.Z - 0.1) ^ 2), 0)
			local goutte = Instance.new("Part")
			goutte.Shape = Enum.PartType.Ball
			goutte.Size = Vector3.one * 0.17
			goutte.Color = Color3.fromRGB(255, 246, 226)
			goutte.Material = Enum.Material.SmoothPlastic
			goutte.Anchored = true
			goutte.CanCollide = false
			goutte.CanQuery = false
			goutte.CanTouch = false
			goutte.CastShadow = false
			goutte.Position = but + Vector3.new(0, 0.9, 0)
			goutte.Parent = dossier
			table.insert(garniture, goutte)
			TweenService:Create(
				goutte,
				TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = but }
			):Play()
		end
		RunService.RenderStepped:Wait()
	end
	ui.jauge.Visible = false
	dire("")
	task.wait(0.2)
	tenirLouche:Disconnect()
	louche:Destroy()

	-- 6. LE KEBAB : tout se resserre, puis KebabPret le fait surgir
	task.spawn(bouger, gauche, planche * Vector3.new(-1.5, 0.6, 0.3), 0.35)
	bouger(droite, planche * Vector3.new(1.5, 0.6, 0.3), 0.35)
	local centre = planche * Vector3.new(0, 0.5, 0.1)
	local tailles = {}
	local places = {}
	for numero, objet in garniture do
		tailles[numero] = objet.Size
		places[numero] = objet.Position
	end
	animer(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In, function(a)
		for numero, objet in garniture do
			objet.Size = tailles[numero] * math.max(1 - a, 0.02)
			objet.Position = places[numero]:Lerp(centre, a)
		end
	end)
	for _, objet in garniture do
		objet.Transparency = 1
	end
	local nuage = Panneau.ancre("Nuage", centre)
	nuage.Parent = dossier
	particules(nuage, FUMEE, Color3.fromRGB(255, 245, 230), 3, 5):Emit(25)
	son("electronicpingshort.wav", 0.4, 0.9)
	gauche.auRepos = true
	droite.auRepos = true
	kebabFini()
	Cinema.zoom(52, 1.6)
	dire("Ton kebab est prêt !", Panneau.OR)
	task.wait(2.4)
	TweenService:Create(ui.fondu, TweenInfo.new(0.3), { BackgroundTransparency = 0 }):Play()
	task.wait(0.35)
end

-- Joue la scène. kebabFini : le kebab doit apparaître. ecranNoir : juste avant de rendre la vue.
function SceneCuisine.jouer(kebabFini: () -> (), ecranNoir: () -> ())
	local player = Players.LocalPlayer
	local decor = lireDecor()
	local personnage = player.Character
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	if not decor or not (racine and racine:IsA("BasePart")) then
		kebabFini() -- décor introuvable : on ne bloque jamais le joueur
		return
	end

	local camera = workspace.CurrentCamera
	local dossier = Instance.new("Folder")
	dossier.Name = "Scene_Cuisine"
	dossier.Parent = workspace
	local ui = creerEcran(player)
	local contexte, action = creerAction(ui.surface)

	Cinema.debut()
	TweenService:Create(ui.fondu, TweenInfo.new(0.3), { BackgroundTransparency = 0 }):Play()
	task.wait(0.35)
	racine.Anchored = true
	camera.CameraType = Enum.CameraType.Scriptable
	local champ = camera.FieldOfView
	camera.FieldOfView = 70

	local mains = creerBras(personnage, dossier)
	local vue = versVue(camera.CFrame)
	local caches: { [BasePart | Decal]: true } = {}
	for _, cle in { "viande", "couteau", "manche" } do
		caches[decor[cle]] = true
	end

	RunService:BindToRenderStep("SceneCuisine", Enum.RenderPriority.Last.Value - 10, function(dt)
		local t = os.clock()
		-- légère respiration pour que la vue reste vivante
		local cadre = CFrame.new(vue.position + Vector3.new(0, math.sin(t * 1.8) * 0.03, 0))
			* CFrame.fromOrientation(
				vue.tangage + math.sin(t * 1.3) * 0.004,
				vue.lacet + math.sin(t * 0.9) * 0.005,
				0
			)
		camera.CFrame = cadre
		for _, main in mains do
			if main.auRepos then
				main.position = main.position:Lerp(cadre * main.repos, 1 - math.exp(-9 * dt))
			end
			placerBras(main, cadre)
		end
		-- les personnages sont cachés, sinon ils passent devant la caméra
		for _, autre in Players:GetPlayers() do
			if autre.Character then
				for _, element in autre.Character:GetDescendants() do
					if element:IsA("BasePart") or element:IsA("Decal") then
						caches[element] = true
					end
				end
			end
		end
		for element in caches do
			element.LocalTransparencyModifier = 1
		end
	end)

	local prevenu = false
	local function finir()
		if not prevenu then
			prevenu = true
			kebabFini()
		end
	end
	local ok, erreur = pcall(function()
		raconter(decor, ui, action, dossier, mains, function(nouvelle)
			vue = nouvelle
		end, function()
			return vue
		end, finir)
	end)
	if not ok then
		warn(`[SceneCuisine] {erreur}`)
	end

	-- toujours tout remettre en place, même après une erreur
	RunService:UnbindFromRenderStep("SceneCuisine")
	for element in caches do
		element.LocalTransparencyModifier = 0
	end
	contexte:Destroy()
	dossier:Destroy()
	racine.Anchored = false
	camera.FieldOfView = champ
	camera.CameraType = Enum.CameraType.Custom
	finir()
	ecranNoir()
	Cinema.fin()
	TweenService:Create(ui.fondu, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
	task.wait(0.4)
	ui.ecran:Destroy()
end

return SceneCuisine
