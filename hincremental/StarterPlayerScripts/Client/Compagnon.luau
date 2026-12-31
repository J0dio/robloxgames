--!strict
-- Le kebab compagnon : il suit son joueur partout, en sautillant.
-- Chaque client affiche les kebabs de tous les joueurs ; le serveur ne calcule rien.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ameliorations = require(script.Parent.Ameliorations)
local Cinema = require(script.Parent.Cinema)
local Magie = require(script.Parent.Magie)
local Nombres = require(ReplicatedStorage.Shared.Nombres)
local Panneau = require(script.Parent.Panneau)

local Compagnon = {}

local son, bulle = Panneau.son, Panneau.bulle
local animer = Cinema.animer

local TAILLE = 1.35
local DISTANCE = 3.4 -- studs gardés entre le kebab et son joueur
local DISTANCE_TELEPORTATION = 45
local VITESSE_MAX = 40
local LONGUEUR_SAUT = 3.2
local HAUTEUR_SAUT = 1.1
local DISTANCE_MAGIE = 90 -- plus loin, on n'affiche pas les éclats de magie
local DISTANCE_MAGIE_AUTRES = 45 -- pareil pour les kebabs des autres joueurs
local RYTHME_AUTRES = 0.45 -- secondes entre deux éclats, au plus vite, chez les autres
local DISTANCE_AUTRES = 130 -- plus loin, leur kebab n'est plus calculé du tout

export type Etat = {
	piece: BasePart,
	dore: boolean, -- gamepass « Kebab doré »
	sol: Vector3, -- point au sol, sous le kebab
	direction: Vector3, -- vers où il regarde
	phase: number, -- avancement des petits sauts
	allure: number, -- 0 immobile, 1 en pleine course
	echelle: number,
	guide: boolean, -- vrai quand la scène de surprise le dirige
	hauteur: number, -- hauteur ajoutée par la scène
	penche: number,
	magie: Magie.Etat,
	eveille: boolean, -- il absorbe la magie de la tour
	rythmeForce: number?, -- cadence imposée par la scène d'éveil
	attente: number, -- pour ce rythme imposé, et pour les kebabs des autres
	lance: number, -- gains du serveur déjà partis dans un éclat
	recu: number, -- gains arrivés au kebab
	absent: boolean, -- caché par une scène
}

local etats: { [Player]: Etat } = {}
local modele: BasePart
local annoncer: (string) -> ()
local decouverteLancee = false
local cache = false
local auContact: () -> () = function() end

local function gainsDe(player: Player): number
	local total = player:GetAttribute("GainsKebab")
	return if type(total) == "number" then total else 0
end

local function pret(player: Player): boolean
	local etapes = player:GetAttribute("EtapesCuisine")
	return type(etapes) == "number" and Config.kebabPret(etapes)
end

local function racineDe(player: Player): BasePart?
	local racine = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if racine and racine:IsA("BasePart") then racine else nil
end

local function aplat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local parametres = RaycastParams.new()
parametres.FilterType = Enum.RaycastFilterType.Exclude
parametres.RespectCanCollide = true

-- hauteur du sol sous un point, sans descendre dans le vide à côté de l'escalier
local function hauteurSol(point: Vector3, racine: BasePart): number
	local pieds = racine.Position.Y - 3
	local depart = Vector3.new(point.X, racine.Position.Y + 1.5, point.Z)
	local touche = workspace:Raycast(depart, Vector3.new(0, -14, 0), parametres)
	if touche and touche.Position.Y > pieds - 7 then
		return touche.Position.Y
	end
	return pieds
end

local function creer(sol: Vector3, direction: Vector3, leMien: boolean): Etat
	local piece = modele:Clone()
	piece.Name = "Kebab_Compagnon"
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.Parent = workspace
	return {
		piece = piece,
		dore = false,
		sol = sol,
		direction = direction,
		phase = 0,
		allure = 0,
		echelle = 0,
		guide = false,
		hauteur = 0,
		penche = 0,
		magie = Magie.creer(piece, leMien),
		eveille = true,
		rythmeForce = nil,
		attente = 0,
		lance = 0,
		recu = 0,
		absent = false,
	}
end

-- une statue d'or qui scintille, visible par tous les joueurs
local function dorer(etat: Etat)
	etat.dore = true
	local piece = etat.piece
	for _, enfant in piece:GetChildren() do
		if enfant:IsA("SurfaceAppearance") then
			enfant:Destroy()
		end
	end
	if piece:IsA("MeshPart") then
		piece.TextureID = ""
	end
	piece.Color = Color3.fromRGB(255, 196, 60)
	piece.Material = Enum.Material.SmoothPlastic
	piece.Reflectance = 0.08
	local eclats = Instance.new("ParticleEmitter")
	eclats.Name = "Or"
	eclats.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	eclats.Color = ColorSequence.new(Color3.fromRGB(255, 220, 110))
	eclats.LightEmission = 1
	eclats.Lifetime = NumberRange.new(0.5, 1)
	eclats.Speed = NumberRange.new(0.5, 1.5)
	eclats.SpreadAngle = Vector2.new(180, 180)
	eclats.Size = NumberSequence.new(0.35, 0)
	eclats.Rate = 7
	eclats.Parent = piece
end

-- pas d'éclats à montrer (scène, trop loin) : les gains arrivent directement
local function toutRecevoir(etat: Etat, player: Player)
	Magie.vider(etat.magie)
	local total = gainsDe(player)
	etat.lance = total
	if etat.recu ~= total then
		etat.recu = total
		if player == Players.LocalPlayer then
			auContact()
		end
	end
end

-- les éclats de magie qu'il attire : un par gain, et le montant s'affiche à l'impact
local function absorber(etat: Etat, player: Player, dt: number)
	local centre = etat.piece.Position
	local leMien = player == Players.LocalPlayer
	local distance = (workspace.CurrentCamera.CFrame.Position - centre).Magnitude
	if
		not etat.eveille
		or distance > (if leMien then DISTANCE_MAGIE else DISTANCE_MAGIE_AUTRES)
	then
		toutRecevoir(etat, player)
		return
	end
	local niveau = player:GetAttribute("Niveau_Cadence")
	local cadence = if type(niveau) == "number" then niveau else 0
	local maximum = (Config.amelioration("Cadence") :: Config.Amelioration).maximum
	-- les gains des autres ne sont pas envoyés ici : leurs éclats sont un simple décor
	local rythme = etat.rythmeForce
		or (if leMien then nil else math.max(Config.intervalle(cadence), RYTHME_AUTRES))
	local total = gainsDe(player)
	if rythme then
		-- scène d'éveil ou autre joueur : des éclats de décor, sans montant
		etat.lance = total
		etat.recu = total
		etat.attente += dt
		if etat.attente >= rythme then
			etat.attente = 0
			Magie.lancer(etat.magie, centre, 0.4 + rythme, 0)
		end
	elseif total > etat.lance then
		-- plus la cadence est haute, plus les éclats foncent
		local _, foisCadence = Config.avantages(player)
		local intervalle = Config.intervalle(cadence) / foisCadence
		Magie.lancer(etat.magie, centre, 0.35 + intervalle * 0.45, total - etat.lance)
		etat.lance = total
	end
	local gain =
		Magie.actualiser(etat.magie, centre, if etat.rythmeForce then 1 else cadence / maximum, dt)
	if gain > 0 then
		etat.recu = math.min(etat.recu + gain, etat.lance)
		if leMien then
			auContact()
			if not etat.guide then
				Magie.nombre(centre, "+" .. Nombres.court(gain), etat.magie.palette)
			end
		end
	end
end

local function suivre(etat: Etat, racine: BasePart, dt: number)
	local vers = aplat(racine.Position - etat.sol)
	local distance = vers.Magnitude
	if (racine.Position - etat.sol).Magnitude > DISTANCE_TELEPORTATION then
		-- trop loin (réapparition, téléportation) : il ressurgit à côté
		local place = racine.CFrame * Vector3.new(2.5, 0, 2.5)
		etat.sol = Vector3.new(place.X, hauteurSol(place, racine), place.Z)
		etat.echelle = 0
		return
	end
	local vitesse = math.min(math.max(distance - DISTANCE, 0) * 6, VITESSE_MAX)
	if distance > 0.1 then
		local unite = vers / distance
		etat.sol += unite * vitesse * dt
		local melange = etat.direction:Lerp(unite, 1 - math.exp(-8 * dt))
		if melange.Magnitude > 0.01 then
			etat.direction = melange.Unit
		end
	end
	local y = hauteurSol(etat.sol, racine)
	etat.sol = Vector3.new(
		etat.sol.X,
		etat.sol.Y + (y - etat.sol.Y) * (1 - math.exp(-14 * dt)),
		etat.sol.Z
	)
	etat.allure += (math.min(vitesse / 10, 1) - etat.allure) * (1 - math.exp(-10 * dt))
	etat.phase += math.max(vitesse, etat.allure * 6) * dt / LONGUEUR_SAUT
end

local function dessiner(etat: Etat, dt: number)
	etat.echelle += (1 - etat.echelle) * (1 - math.exp(-9 * dt))
	local vague = math.abs(math.sin(etat.phase * math.pi))
	local saut = vague * HAUTEUR_SAUT * etat.allure
	-- il s'écrase en touchant le sol et s'étire en l'air ; immobile, il respire
	local etirement = (vague - 0.45) * 0.28 * etat.allure
		+ math.sin(os.clock() * 3) * 0.025 * (1 - etat.allure)
	local taille = modele.Size
		* TAILLE
		* math.max(etat.echelle, 0.02)
		* (1 + etat.magie.eclat * 0.07) -- il gonfle un peu à chaque éclat avalé
	local taillee = Vector3.new(
		taille.X * (1 - etirement * 0.5),
		taille.Y * (1 + etirement),
		taille.Z * (1 - etirement * 0.5)
	)
	etat.piece.Size = taillee
	local centre = etat.sol + Vector3.new(0, taillee.Y / 2 + saut + etat.hauteur, 0)
	-- l'avant du kebab est du côté -Z
	etat.piece.CFrame = CFrame.lookAt(centre, centre + etat.direction)
		* CFrame.Angles(0, 0, etat.penche + math.sin(etat.phase * math.pi) * 0.12 * etat.allure)
end

-- Le sol se cherche sans toucher les personnages : la liste ne change que quand l'un d'eux apparaît.
local function ignorerPersonnages()
	local ignores: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignores, player.Character)
		end
	end
	parametres.FilterDescendantsInstances = ignores
end

local function image(dt: number)
	local oeil = workspace.CurrentCamera.CFrame.Position
	for _, player in Players:GetPlayers() do
		local etat = etats[player]
		local racine = racineDe(player)
		if
			racine
			and player ~= Players.LocalPlayer
			and (racine.Position - oeil).Magnitude > DISTANCE_AUTRES
		then
			racine = nil -- trop loin : traité comme un personnage absent
		end
		if not etat and racine and pret(player) then
			local place = racine.CFrame * Vector3.new(2.5, 0, 2.5)
			etat = creer(
				Vector3.new(place.X, hauteurSol(place, racine), place.Z),
				aplat(racine.CFrame.LookVector),
				player == Players.LocalPlayer
			)
			etat.lance = gainsDe(player)
			etat.recu = etat.lance
			etats[player] = etat
		end
		if etat then
			-- personnage absent ou trop loin pour être chargé : kebab caché
			local visible = (racine ~= nil or etat.guide) and not cache and not etat.absent
			local parent = if visible then workspace else nil
			if etat.piece.Parent ~= parent then
				etat.piece.Parent = parent
			end
			if racine and not etat.guide then
				suivre(etat, racine, dt)
			end
			-- pendant la scène du Grand Feu, c'est elle qui choisit le moment
			local bleu = player:GetAttribute("Brasier") == true and not etat.guide
			if bleu and etat.magie.palette ~= Magie.BLEU then
				Magie.teinter(etat.magie, Magie.BLEU)
			end
			if not etat.dore and player:GetAttribute("Pass_KebabDore") == true then
				dorer(etat)
			end
			if visible then
				dessiner(etat, dt)
				absorber(etat, player, dt)
			else
				toutRecevoir(etat, player)
			end
		end
	end
end

-- Le kebab du joueur, pour qu'une scène le dirige (mettre guide à vrai).
function Compagnon.mien(): Etat?
	return etats[Players.LocalPlayer]
end

-- pendant une autre scène, il ne passe pas devant la caméra
function Compagnon.cacher(oui: boolean)
	cache = oui
end

-- LA SURPRISE --------------------------------------------------------------
local function etincelles(piece: BasePart, nombre: number)
	local emetteur = Instance.new("ParticleEmitter")
	emetteur.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emetteur.Color = ColorSequence.new(Color3.fromRGB(255, 205, 90))
	emetteur.LightEmission = 0.6
	emetteur.Lifetime = NumberRange.new(0.5, 1)
	emetteur.Speed = NumberRange.new(4, 9)
	emetteur.SpreadAngle = Vector2.new(180, 180)
	emetteur.Size = NumberSequence.new(0.6, 0)
	emetteur.Rate = 0
	emetteur.Parent = piece
	emetteur:Emit(nombre)
	task.delay(1.2, function()
		emetteur:Destroy()
	end)
end

local function raconter(
	etat: Etat,
	planche: BasePart,
	personnage: Model,
	racine: BasePart,
	humain: Humanoid,
	viser: (CFrame) -> (),
	marcher: (Vector3) -> ()
)
	local dessus = planche.Position + Vector3.new(0, planche.Size.Y / 2, 0)
	local salle = aplat(planche.CFrame.LookVector).Unit -- du comptoir vers la salle
	local cote = salle:Cross(Vector3.new(0, 1, 0))
	local tete = personnage:FindFirstChild("Head") or racine

	-- tout est préparé pendant que l'écran est noir
	local hauteurRacine = racine.Position.Y
	local depart = dessus + salle * 5
	depart = Vector3.new(depart.X, hauteurRacine, depart.Z)
	personnage:PivotTo(CFrame.lookAt(depart, depart + salle))
	etat.sol = dessus
	etat.direction = salle
	etat.echelle = 1

	local base = Vector3.new(dessus.X, hauteurRacine, dessus.Z)
	local oeil = base + salle * 23 + cote * 4 + Vector3.new(0, 2.2, 0)
	local but = base + salle * 8 + Vector3.new(0, 0.3, 0)
	viser(CFrame.lookAt(oeil, but))
	task.wait(0.5)

	local function avancer(distance: number)
		local arrivee = (racine.Position - base):Dot(salle) + distance
		local debut = os.clock()
		marcher(salle * 0.55)
		while (racine.Position - base):Dot(salle) < arrivee and os.clock() - debut < 3 do
			RunService.RenderStepped:Wait()
		end
		marcher(Vector3.zero)
	end

	-- 1. le joueur s'en va, le kebab frémit puis saute du comptoir
	task.spawn(avancer, 7)
	task.wait(0.35)
	animer(0.6, function(a)
		etat.penche = math.sin(a * 6 * math.pi) * 0.22 * (1 - a * 0.3)
	end)
	etat.penche = 0
	son("splat.wav", 0.25, 1.7)
	local haut = etat.sol
	local bas = base + salle * 5.2
	bas = Vector3.new(bas.X, hauteurSol(bas, racine), bas.Z)
	animer(0.5, function(a)
		etat.sol = haut:Lerp(bas, a)
		etat.hauteur = math.sin(a * math.pi) * 2.2
	end)
	etat.hauteur = 0

	-- 2. il le suit ; le joueur s'arrête, repart, et a un doute
	etat.guide = false
	task.wait(0.55)
	avancer(4)
	task.wait(0.45)
	bulle(tete, "?", Panneau.BLANC, 0.9)
	son("electronicpingshort.wav", 0.25, 0.7)
	task.wait(0.95)

	-- 3. il se retourne : surprise !
	local avant = racine.CFrame
	animer(0.22, function(a)
		racine.CFrame = CFrame.new(racine.Position)
			* avant.Rotation
			* CFrame.Angles(0, math.pi * a, 0)
	end)
	bulle(tete, "!", Panneau.OR, 1.4)
	son("electronicpingshort.wav", 0.5, 1.5)
	humain:ChangeState(Enum.HumanoidStateType.Jumping)
	local large = CFrame.lookAt(oeil, but)
	Cinema.zoom(54, 0.3)
	local milieu = (racine.Position + etat.sol) / 2 + Vector3.new(0, 0.6, 0)
	local proche = CFrame.lookAt(milieu - salle * 3 + cote * 7.5 + Vector3.new(0, 1.2, 0), milieu)
	animer(0.3, function(a)
		viser(
			large:Lerp(
				proche,
				TweenService:GetValue(a, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			)
		)
	end)
	task.wait(0.55)

	-- 4. le kebab saute de joie
	etat.guide = true
	etat.allure = 0
	etincelles(etat.piece, 25)
	annoncer("Il te suit partout !")
	for saut = 1, 3 do
		son("splat.wav", 0.18, 1.7 + saut * 0.15)
		animer(0.34, function(a)
			etat.hauteur = math.sin(a * math.pi) * 1.3
			etat.penche = math.sin(a * 2 * math.pi) * 0.25
		end)
	end
	task.wait(0.5)

	-- 5. l'éveil : il découvre son pouvoir et aspire la magie de la tour
	local place = etat.sol
	local versOeil = (cote - salle * 0.35).Unit
	local regard = etat.direction
	local function plan(distance: number, hauteur: number, angle: number): CFrame
		local cible = etat.sol + Vector3.new(0, 1.2 + etat.hauteur, 0)
		local sens = CFrame.Angles(0, angle, 0) * versOeil
		return CFrame.lookAt(cible + sens * distance + Vector3.new(0, hauteur, 0), cible)
	end
	Magie.voile(1, 0.6)
	son("swordslash.wav", 0.3, 0.35)
	animer(0.6, function(a)
		local b = TweenService:GetValue(a, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		viser(proche:Lerp(plan(6.5, 1.4, 0), b))
		etat.direction = regard:Lerp(versOeil, b).Unit
	end)
	Cinema.cacher(personnage, true)
	local effacerCercle = Magie.cercle(place, Magie.ROUGE)
	annoncer("Il absorbe la magie de la tour !")
	etat.eveille = true
	Cinema.zoom(44, 2.4)
	task.spawn(function()
		for note = 0, 7 do
			son("electronicpingshort.wav", 0.12 + note * 0.02, 0.45 + note * 0.1)
			task.wait(0.4 - note * 0.03)
		end
	end)
	animer(2.4, function(a)
		-- les éclats arrivent de plus en plus vite, il s'élève et tremble
		etat.rythmeForce = 0.2 * 0.2 ^ a
		etat.hauteur = 1.5
			* TweenService:GetValue(a, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		etat.penche = math.sin(a * 60) * 0.06 * a
		viser(plan(6.5 - 2 * a, 1.4 - 0.9 * a, a * 0.5))
	end)
	-- décharge de puissance
	Cinema.zoom(66, 0.12)
	effacerCercle()
	Magie.voile(0.35, 0.6, 0.3)
	Magie.onde(etat.piece.Position, etat.magie)
	son("swordslash.wav", 0.45, 0.5)
	son("electronicpingshort.wav", 0.4, 0.6)
	etat.penche = 0
	animer(1, function(a)
		local secousse = 0.16 * (1 - a) ^ 2
		viser(
			plan(4.5 + 2.5 * a, 0.5 + 0.9 * a, 0.5)
				* CFrame.new((math.random() - 0.5) * secousse, (math.random() - 0.5) * secousse, 0)
		)
	end)
	etat.rythmeForce = nil
	Cinema.zoom(60, 0.6)
	Magie.voile(0, 0.5)
	animer(0.3, function(a)
		etat.hauteur = 1.5 * (1 - a * a)
	end)
	son("splat.wav", 0.18, 1.8)
	task.wait(0.35)
	Cinema.cacher(personnage, false)
end

-- À appeler écran noir, juste après la scène de cuisine.
function Compagnon.decouvrir()
	local player = Players.LocalPlayer
	local personnage = player.Character
	local racine = racineDe(player)
	local humain = personnage and personnage:FindFirstChildOfClass("Humanoid")
	local cuisine = workspace:FindFirstChild("cuisine_kebab")
	local planche = cuisine and cuisine:FindFirstChild("Cuisine_Planche", true)
	local etat = etats[player]
	if
		not (personnage and racine and humain and etat)
		or not (planche and planche:IsA("BasePart"))
	then
		return
	end
	decouverteLancee = true

	local camera = workspace.CurrentCamera
	local vue = camera.CFrame
	local marche = Vector3.zero
	etat.guide = true
	camera.CameraType = Enum.CameraType.Scriptable
	Cinema.debut()
	Cinema.zoom(62, 0)
	-- juste après les commandes du joueur, pour décider de la marche à leur place
	RunService:BindToRenderStep("Decouverte", Enum.RenderPriority.Character.Value + 1, function()
		humain:Move(marche)
		camera.CFrame = vue
	end)

	task.spawn(function()
		local ok, erreur = pcall(
			raconter,
			etat,
			planche,
			personnage,
			racine,
			humain,
			function(cadre: CFrame)
				vue = cadre
			end,
			function(sens: Vector3)
				marche = sens
			end
		)
		if ok then
			ok, erreur = pcall(Ameliorations.scene, vue, function(cadre: CFrame)
				vue = cadre
			end)
		end
		if not ok then
			warn(`[Compagnon] {erreur}`)
		end
		RunService:UnbindFromRenderStep("Decouverte")
		Magie.voile(0, 0.2)
		Cinema.cacher(personnage, false)
		etat.eveille = true
		etat.rythmeForce = nil
		etat.guide = false
		etat.hauteur = 0
		etat.penche = 0
		camera.CameraType = Enum.CameraType.Custom
		Cinema.fin()
	end)
end

-- Pièces encore en vol : le compteur les ajoute seulement quand elles touchent le kebab.
function Compagnon.enVol(): number
	local player = Players.LocalPlayer
	local etat = etats[player]
	return if etat then math.max(gainsDe(player) - etat.recu, 0) else 0
end

-- action : appelée à chaque éclat arrivé.
function Compagnon.surContact(action: () -> ())
	auContact = action
end

function Compagnon.demarrer(reperes: Instance, annonce: (string) -> ())
	local player = Players.LocalPlayer
	modele = reperes:WaitForChild("Kebab") :: BasePart
	annoncer = annonce

	-- le kebab vient d'être cuisiné : il attend caché que la surprise commence
	player:GetAttributeChangedSignal("EtapesCuisine"):Connect(function()
		if pret(player) and not etats[player] then
			local etat = creer(Vector3.new(0, -500, 0), Vector3.new(0, 0, 1), true)
			etat.eveille = false
			etat.guide = true
			etats[player] = etat
			task.delay(8, function()
				if not decouverteLancee then
					etat.eveille = true
					etat.guide = false -- pas de scène possible : il rejoint le joueur
				end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(parti)
		local etat = etats[parti]
		if etat then
			Magie.detruire(etat.magie)
			etat.piece:Destroy()
			etats[parti] = nil
		end
	end)
	local function suivrePersonnage(autre: Player)
		autre.CharacterAdded:Connect(ignorerPersonnages)
	end
	Players.PlayerAdded:Connect(suivrePersonnage)
	for _, autre in Players:GetPlayers() do
		suivrePersonnage(autre)
	end
	ignorerPersonnages()
	RunService:BindToRenderStep("Compagnons", Enum.RenderPriority.Character.Value + 2, image)
end

return Compagnon
