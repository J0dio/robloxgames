--!strict
-- La cinématique du Grand Feu : le kebab est attiré par les flammes bleues, saute dedans,
-- et le joueur le croit perdu... jusqu'à ce qu'il revienne avec une aura bleue.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cinema = require(script.Parent.Cinema)
local Compagnon = require(script.Parent.Compagnon)
local Feu = require(script.Parent.Feu)
local Magie = require(script.Parent.Magie)
local Panneau = require(script.Parent.Panneau)

local SceneFeu = {}

local animer, doux, son, bulle = Cinema.animer, Cinema.doux, Panneau.son, Panneau.bulle

local ARRET = 15.5 -- distance entre le kebab arrêté et le centre du feu
local NOM_GRIS = "Gris_Feu"

local player = Players.LocalPlayer

local function sortie(a: number): number
	return TweenService:GetValue(a, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
end

-- LA POSE DU JOUEUR ---------------------------------------------------------
-- Angles en degrés de chaque articulation : à genoux, dos courbé, mains sur la tête.
local EFFONDRE: { [string]: Vector3 } = {
	Waist = Vector3.new(-28, 0, 0),
	Neck = Vector3.new(-26, 0, 0),
	RightShoulder = Vector3.new(142, 0, -14),
	LeftShoulder = Vector3.new(142, 0, 14),
	RightElbow = Vector3.new(96, 0, 0),
	LeftElbow = Vector3.new(96, 0, 0),
	RightHip = Vector3.new(12, 0, 0),
	LeftHip = Vector3.new(12, 0, 0),
	RightKnee = Vector3.new(-102, 0, 0),
	LeftKnee = Vector3.new(-102, 0, 0),
}
-- le recul de surprise : bras ouverts, buste en arrière
local SURPRIS: { [string]: Vector3 } = {
	Waist = Vector3.new(14, 0, 0),
	Neck = Vector3.new(6, 0, 0),
	RightShoulder = Vector3.new(58, 0, 34),
	LeftShoulder = Vector3.new(58, 0, -34),
	RightElbow = Vector3.new(62, 0, 0),
	LeftElbow = Vector3.new(62, 0, 0),
}

type Pose = {
	regler: (cible: { [string]: Vector3 }, poids: number) -> (),
	trembler: (force: number) -> (),
	finir: () -> (),
}

local function prendrePose(personnage: Model): Pose
	-- les articulations sont des Motor6D ou des AnimationConstraint selon l'avatar
	local joints: { [string]: any } = {}
	for _, objet in personnage:GetDescendants() do
		if objet:IsA("Motor6D") or objet:IsA("AnimationConstraint") then
			joints[objet.Name] = objet
		end
	end
	local pose, poids, tremble = EFFONDRE, 0, 0
	local lien = RunService.PreSimulation:Connect(function()
		if poids <= 0 then
			return
		end
		for nom, angles in pose do
			local joint = joints[nom]
			if joint then
				local bruit = math.sin(os.clock() * 47 + #nom) * tremble
				local but = CFrame.Angles(
					math.rad(angles.X + bruit),
					math.rad(angles.Y),
					math.rad(angles.Z + bruit * 0.6)
				)
				joint.Transform = joint.Transform:Lerp(but, poids)
			end
		end
	end)
	return {
		regler = function(cible, nouveau)
			pose = cible
			poids = nouveau
		end,
		trembler = function(force)
			tremble = force
		end,
		finir = function()
			lien:Disconnect()
		end,
	}
end

-- Retire peu à peu les couleurs de l'écran. force 0 les rend.
local function griser(force: number, duree: number)
	local existant = Lighting:FindFirstChild(NOM_GRIS)
	local gris = (existant or Instance.new("ColorCorrectionEffect")) :: ColorCorrectionEffect
	gris.Name = NOM_GRIS
	gris.Parent = Lighting
	TweenService:Create(gris, TweenInfo.new(duree), {
		Saturation = -0.85 * force,
		Contrast = 0.12 * force,
	}):Play()
	if force == 0 then
		task.delay(duree, function()
			gris:Destroy()
		end)
	end
end

-- Une lampe froide, pour lire la scène quand le feu est éteint.
local function eclairer(place: Vector3, portee: number, force: number): () -> ()
	local lampe = Panneau.ancre("Lampe_Scene", place)
	local lumiere = Instance.new("PointLight")
	lumiere.Color = Color3.fromRGB(170, 200, 255)
	lumiere.Range = portee
	lumiere.Brightness = 0
	lumiere.Parent = lampe
	lampe.Parent = workspace
	TweenService:Create(lumiere, TweenInfo.new(0.8), { Brightness = force }):Play()
	local function eteindre()
		TweenService:Create(lumiere, TweenInfo.new(0.6), { Brightness = 0 }):Play()
		task.delay(0.6, function()
			lampe:Destroy()
		end)
	end
	return eteindre
end

local function battement(volume: number)
	son("action_jump_land.mp3", volume, 0.42)
	task.delay(0.24, son, "action_jump_land.mp3", volume * 0.7, 0.36)
end

-- LA SCÈNE ------------------------------------------------------------------
type Acteurs = {
	etat: Compagnon.Etat,
	racine: BasePart,
	tete: BasePart,
	pose: Pose,
	viser: (CFrame) -> (),
	annoncer: (string) -> (),
	montrerCadre: () -> CFrame, -- fait apparaître le panneau, renvoie la caméra pour le voir
}

local function raconter(acteurs: Acteurs)
	local etat, racine, tete, pose = acteurs.etat, acteurs.racine, acteurs.tete, acteurs.pose
	local viser, annoncer = acteurs.viser, acteurs.annoncer
	local HAUT = Vector3.yAxis
	local solY = Feu.sol.Position.Y
	local centre = Feu.sol.Position
	local place = racine.Position
	local versFeu = Vector3.new(centre.X - place.X, 0, centre.Z - place.Z).Unit
	-- le côté dégagé, loin de la porte par laquelle on vient d'entrer
	local cote = versFeu:Cross(HAUT)
	local porte = (workspace:WaitForChild("porte_sombre") :: Model):GetPivot().Position
	if ((place + cote) - porte).Magnitude < ((place - cote) - porte).Magnitude then
		cote = -cote
	end
	local pieds = Vector3.new(place.X, solY, place.Z)
	local debout = CFrame.lookAt(place, place + versFeu)
	racine.CFrame = debout
	local function secouer(cadre: CFrame, force: number): CFrame
		return cadre * CFrame.new((math.random() - 0.5) * force, (math.random() - 0.5) * force, 0)
	end

	etat.sol = pieds + cote * 3.2 + versFeu * 6
	etat.direction = versFeu
	etat.allure = 0
	etat.echelle = 1

	-- 1. le Grand Feu gronde au loin
	local derriere =
		CFrame.lookAt(pieds - versFeu * 8 + cote * 3.5 + HAUT * 5.4, centre + HAUT * 9.5)
	local derriere2 = derriere + versFeu * 2.5
	Cinema.zoom(58, 0)
	Feu.regler(0.55, 8)
	viser(derriere)
	task.wait(0.4)
	Feu.sursaut(1.7)
	son("action_falling.ogg", 0.35, 0.55)
	son("impact_explosion_03.mp3", 0.25, 0.6)
	annoncer("Le Grand Feu...")
	animer(2.2, function(a)
		viser(secouer(derriere:Lerp(derriere2, doux(a)), 0.05 * (1 - a)))
	end)

	-- 2. le kebab est hypnotisé
	local function regardKebab(distance: number, hauteur: number): CFrame
		local cible = etat.sol + HAUT * (1.3 + etat.hauteur)
		return CFrame.lookAt(
			cible + versFeu * distance + cote * distance * 0.45 + HAUT * hauteur,
			cible
		)
	end
	Cinema.zoom(42, 0)
	bulle(etat.piece, "!", Color3.fromRGB(130, 205, 255), 1.1)
	son("electronicpingshort.wav", 0.35, 0.8)
	animer(1.7, function(a)
		viser(regardKebab(7 - 2 * a, 0.6))
		etat.penche = math.sin(a * 55) * 0.07 * a
	end)
	etat.penche = 0

	-- 3. il court, la caméra le suit au ras du sol
	local depart = etat.sol
	local arrivee = Vector3.new(centre.X, solY, centre.Z) - versFeu * ARRET
	Cinema.zoom(64, 0.5)
	etat.allure = 1
	local course = (arrivee - depart).Magnitude
	local avant = 0
	animer(2.7, function(a)
		-- il démarre vite et ne freine qu'à la fin
		local b = TweenService:GetValue(a, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		etat.sol = depart:Lerp(arrivee, b)
		etat.phase += (b - avant) * course / 3.2
		avant = b
		etat.allure = if a < 0.85 then 1 else 1 - (a - 0.85) / 0.15
		local cible = etat.sol + versFeu * 7 + HAUT * (2 + 4 * a)
		viser(CFrame.lookAt(etat.sol - versFeu * (6.5 + a) + cote * 3 + HAUT * 1.7, cible))
	end)
	etat.allure = 0

	-- 4. minuscule devant les flammes ; le joueur regarde sans bouger
	local cotes = CFrame.lookAt(
		arrivee + cote * 15 - versFeu * 4 + HAUT * 2.2,
		centre - versFeu * 8 + HAUT * 7.5
	)
	Cinema.zoom(66, 0)
	Feu.regler(1.25, 2)
	animer(1.5, function(a)
		viser(cotes + cote * a)
		etat.penche = -0.12 * math.sin(a * math.pi)
	end)
	etat.penche = 0
	local function regardJoueur(distance: number, hauteur: number, decale: number): CFrame
		local cible = tete.Position
		return CFrame.lookAt(
			cible + versFeu * distance + cote * decale + HAUT * hauteur,
			cible - HAUT * 0.3
		)
	end
	Cinema.zoom(40, 0)
	bulle(tete, "?", Panneau.BLANC, 1)
	son("electronicpingshort.wav", 0.25, 0.6)
	animer(1.3, function(a)
		viser(regardJoueur(9 - a, 0, 2))
	end)

	-- 5. un dernier regard en arrière, puis il saute
	Cinema.zoom(44, 0)
	local dos = CFrame.lookAt(
		arrivee - versFeu * 8.5 + cote * 2.5 + HAUT * 1.8,
		arrivee + HAUT * 1.5 + versFeu * 2
	)
	viser(dos)
	animer(0.45, function(a)
		etat.direction = CFrame.Angles(0, math.pi * doux(a), 0) * versFeu
	end)
	task.wait(0.75)
	animer(0.3, function(a)
		etat.direction = CFrame.Angles(0, math.pi * (1 + doux(a)), 0) * versFeu
	end)
	etat.direction = versFeu
	animer(0.35, function(a)
		etat.penche = math.sin(a * 6 * math.pi) * 0.12
	end)
	etat.penche = 0
	son("action_jump.mp3", 0.5, 0.8)
	son("swordslash.wav", 0.3, 0.5)
	local saut = CFrame.lookAt(
		arrivee + cote * 12 - versFeu * 2 + HAUT * 3,
		centre - versFeu * 5 + HAUT * 11
	)
	Cinema.zoom(60, 0)
	local dedans = Vector3.new(centre.X, solY, centre.Z)
	animer(1.35, function(a)
		-- ralenti au sommet : le temps s'arrête presque
		local t = a + math.sin(a * 2 * math.pi) * 0.09
		etat.sol = arrivee:Lerp(dedans, t)
		etat.hauteur = 11 * t + math.sin(t * math.pi) * 7
		etat.penche = -t * 2 * math.pi
		viser(saut + HAUT * a)
	end)
	etat.absent = true
	etat.penche = 0
	Feu.sursaut(2.1)
	Magie.voile(0.6, 0.5, 0.5, Magie.BLEU)
	son("impact_explosion_03.mp3", 0.6, 0.9)
	son("swordslash.wav", 0.5, 0.3)
	animer(0.7, function(a)
		viser(secouer(saut + HAUT, 0.5 * (1 - a) ^ 2))
	end)

	-- 6. le feu s'éteint
	Feu.regler(0.1, 1.6)
	griser(0.8, 1.8)
	Magie.voile(0.15, 1.8, nil, Magie.BLEU)
	local eteindreJoueur = eclairer(tete.Position + versFeu * 7 + HAUT * 3 + cote * 4, 22, 2.2)
	local eteindreVasque = eclairer(centre - versFeu * 17 + HAUT * 17, 26, 1)
	son("action_falling.ogg", 0.25, 0.35)
	local large = CFrame.lookAt(centre - versFeu * 30 + cote * 5 + HAUT * 9, centre + HAUT * 8)
	animer(2, function(a)
		viser(large - versFeu * 2 * a)
	end)

	-- 7. le joueur comprend, recule, et s'effondre
	Cinema.zoom(50, 0)
	bulle(tete, "NON !", Panneau.ROUGE, 1.2)
	son("ouch.ogg", 0.5, 0.75)
	local recul = debout - versFeu * 2.2
	animer(0.5, function(a)
		local b = sortie(a)
		pose.regler(SURPRIS, b)
		pose.trembler(4)
		racine.CFrame = debout:Lerp(recul, b)
		viser(secouer(regardJoueur(9, 0.2, 1.5), 0.12 * (1 - a)))
	end)
	animer(0.55, function()
		viser(regardJoueur(9, 0.2, 1.5))
	end)
	local genoux = recul - HAUT * 1.35
	animer(0.6, function(a)
		local b = TweenService:GetValue(a, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		pose.regler(EFFONDRE, b)
		racine.CFrame = recul:Lerp(genoux, b)
		viser(regardJoueur(9 - a, 0.2 + 0.6 * a, 1.5))
	end)
	son("action_jump_land.mp3", 0.6, 0.6)
	pose.trembler(2.6)
	Cinema.zoom(38, 3.4)
	task.spawn(function()
		for _ = 1, 4 do
			battement(0.6)
			task.wait(0.85)
		end
	end)
	animer(3.4, function(a)
		viser(regardJoueur(8 - 1.5 * a, 0.8 - 0.5 * a, 1.5 - 2 * a))
	end)

	-- 8. suspense : une étincelle, puis une autre, puis le sol vibre
	Cinema.zoom(50, 0)
	local proche = CFrame.lookAt(centre - versFeu * 15 + HAUT * 14.5, Feu.coeur)
	local plusProche = CFrame.lookAt(centre - versFeu * 12 + HAUT * 14, Feu.coeur + HAUT)
	for numero, attente in { 1.3, 1, 0.8 } do
		if numero > 1 then
			Feu.etincelle(3 + numero, 1.4)
			son("electronicpingshort.wav", 0.2 + numero * 0.06, 0.4 + numero * 0.15)
		end
		animer(attente, function(a)
			local avance = (numero - 1 + a) / 3
			viser(secouer(proche:Lerp(plusProche, avance), if numero == 3 then 0.16 * a else 0))
		end)
	end

	-- 9. la colonne de feu : il en sort, le même, avec une aura bleue
	Magie.teinter(etat.magie, Magie.BLEU)
	etat.sol = dedans
	etat.hauteur = 9
	etat.direction = -versFeu
	etat.echelle = 0.4
	etat.absent = false
	etat.rythmeForce = 0.05
	eteindreVasque()
	griser(0, 0.4)
	Magie.voile(0.3, 0.6, 0.6, Magie.BLEU)
	Feu.sursaut(2.2)
	Feu.regler(1.9, 4)
	Magie.onde(Feu.coeur, etat.magie)
	son("impact_explosion_03.mp3", 0.8, 0.7)
	son("swordslash.wav", 0.5, 0.5)
	local colonne = CFrame.lookAt(centre - versFeu * 25 + cote * 4 + HAUT * 4, centre + HAUT * 14)
	Cinema.zoom(70, 0)
	animer(1.1, function(a)
		etat.hauteur = 9 + 8.5 * sortie(a)
		etat.direction = CFrame.Angles(0, (1 - a) ^ 2 * 14, 0) * -versFeu
		viser(secouer(colonne, 0.7 * (1 - a) ^ 2))
	end)
	etat.direction = -versFeu
	annoncer("Il a dompté le feu bleu !")
	Feu.regler(1.1, 1.5)
	Cinema.zoom(42, 1.8)
	animer(1.9, function(a)
		local cible = etat.piece.Position
		local gros = CFrame.lookAt(
			cible - versFeu * (12 - 4 * a) + cote * (3 - 5 * a) - HAUT * (1 - a),
			cible
		)
		viser(if a < 0.35 then colonne:Lerp(gros, doux(a / 0.35)) else gros)
		etat.hauteur = 17.5 + math.sin(a * 5) * 0.4
	end)

	-- 10. il revient d'un grand bond, le joueur se relève
	etat.rythmeForce = nil
	Magie.voile(0, 0.5)
	local retour = pieds + versFeu * 4.5
	Cinema.zoom(58, 0)
	son("swordslash.wav", 0.4, 0.7)
	local accueil = CFrame.lookAt(
		pieds + versFeu * 1.5 + cote * 11 + HAUT * 2.6,
		pieds + versFeu * 1.5 + HAUT * 2
	)
	animer(0.9, function(a)
		etat.sol = dedans:Lerp(retour, a)
		etat.hauteur = 17.5 * (1 - a * a)
		viser(accueil)
	end)
	etat.hauteur = 0
	Magie.onde(etat.piece.Position, etat.magie)
	son("action_jump_land.mp3", 0.7, 0.8)
	bulle(tete, "!", Panneau.OR, 1.5)
	son("electronicpingshort.wav", 0.5, 1.5)
	pose.trembler(0)
	animer(0.6, function(a)
		pose.regler(EFFONDRE, 1 - doux(a))
		racine.CFrame = genoux:Lerp(recul, doux(a))
		viser(secouer(accueil, 0.2 * (1 - a) ^ 2))
	end)
	pose.regler(EFFONDRE, 0)
	for numero = 1, 3 do
		son("splat.wav", 0.18, 1.7 + numero * 0.15)
		animer(0.34, function(a)
			etat.hauteur = math.sin(a * math.pi) * 1.5
			etat.penche = math.sin(a * 2 * math.pi) * 0.25
		end)
	end
	etat.penche = 0

	eteindreJoueur()

	-- 11. le panneau des Braises sort du sol
	Feu.regler(1, 2)
	local vue = acteurs.montrerCadre()
	Cinema.zoom(60, 0)
	annoncer("Braises débloquées !")
	animer(2.6, function(a)
		viser(vue + vue.LookVector * 3 * doux(a))
	end)
end

-- Joue la scène, puis remet tout en place, même après une erreur.
function SceneFeu.jouer(annoncer: (string) -> (), montrerCadre: () -> CFrame)
	local personnage = player.Character
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	local tete = personnage and personnage:FindFirstChild("Head")
	local etat = Compagnon.mien()
	if
		not (personnage and etat)
		or not (racine and racine:IsA("BasePart"))
		or not (tete and tete:IsA("BasePart"))
	then
		montrerCadre()
		return
	end

	Cinema.debut()
	etat.guide = true
	racine.Anchored = true
	local depart = racine.CFrame
	local pose = prendrePose(personnage)
	local camera = workspace.CurrentCamera
	local vue = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("SceneFeu", Enum.RenderPriority.Camera.Value + 1, function()
		camera.CFrame = vue
	end)
	local ok, erreur = pcall(raconter, {
		etat = etat,
		racine = racine,
		tete = tete,
		pose = pose,
		viser = function(cadre: CFrame)
			vue = cadre
		end,
		annoncer = annoncer,
		montrerCadre = montrerCadre,
	})
	if not ok then
		warn(`[SceneFeu] {erreur}`)
		montrerCadre()
	end

	RunService:UnbindFromRenderStep("SceneFeu")
	-- on reprend la main face au feu
	local regard = racine.CFrame.LookVector
	camera.CFrame = CFrame.lookAlong(racine.Position - regard * 12 + Vector3.new(0, 4, 0), regard)
	camera.CameraType = Enum.CameraType.Custom
	pose.finir()
	if racine.Parent then
		racine.CFrame = CFrame.lookAlong(
			Vector3.new(racine.Position.X, depart.Y, racine.Position.Z),
			racine.CFrame.LookVector
		)
		racine.Anchored = false
	end
	Feu.regler(1, 2)
	griser(0, 0.2)
	Magie.voile(0, 0.2)
	Magie.teinter(etat.magie, Magie.BLEU)
	etat.absent = false
	etat.rythmeForce = nil
	etat.hauteur = 0
	etat.penche = 0
	etat.guide = false
	Cinema.fin()
end

return SceneFeu
