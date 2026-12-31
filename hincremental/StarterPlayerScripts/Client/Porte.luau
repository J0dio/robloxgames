--!strict
-- La porte en haut de l'escalier : son prix, et la cinématique où le cadenas cède
-- pendant que les battants s'ouvrent. Tout est joué chez le joueur : chacun a sa porte.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cinema = require(script.Parent.Cinema)
local Compagnon = require(script.Parent.Compagnon)
local Config = require(ReplicatedStorage.Shared.Config)
local Nombres = require(ReplicatedStorage.Shared.Nombres)
local Panneau = require(script.Parent.Panneau)
local Piece = require(script.Parent.Piece)

local Porte = {}

local son = Panneau.son
local animer, doux = Cinema.animer, Cinema.doux

local ANGLE = 95 -- degrés, les battants s'ouvrent vers l'étage
local FUMEE = "rbxasset://textures/particles/smoke_main.dds"
local ROUGE = Color3.fromRGB(255, 48, 22)

type Battant = { modele: Model, ferme: CFrame, sens: number }

local player = Players.LocalPlayer
local base: CFrame -- au sol, au milieu du passage ; +Z vient vers le joueur
local battants: { Battant } = {}
local porte: Model
local cadenas: Model
local annoncer: (string) -> ()

local function tourner(degres: number)
	for _, battant in battants do
		battant.modele:PivotTo(battant.ferme * CFrame.Angles(0, math.rad(degres * battant.sens), 0))
	end
end

local function laisserPasser()
	for _, battant in battants do
		for _, piece in battant.modele:GetDescendants() do
			if piece:IsA("BasePart") then
				piece.CanCollide = false
			end
		end
	end
end

-- lueur rouge qui reste dans le passage une fois la porte ouverte
local function creerLueur(force: number): PointLight
	local ancre = Panneau.ancre("Porte_Passage", base * Vector3.new(0, 6, -4))
	local lumiere = Instance.new("PointLight")
	lumiere.Color = ROUGE
	lumiere.Range = 34
	lumiere.Brightness = force
	lumiere.Parent = ancre
	ancre.Parent = workspace
	return lumiere
end

local function brume(nom: string, place: CFrame, taille: Vector3, couleur: Color3): ParticleEmitter
	local ancre = Panneau.ancre(nom, place.Position)
	ancre.Size = taille
	ancre.CFrame = place
	local fumee = Instance.new("ParticleEmitter")
	fumee.Texture = FUMEE
	fumee.Color = ColorSequence.new(couleur)
	fumee.LightEmission = 0.35
	fumee.Shape = Enum.ParticleEmitterShape.Box
	fumee.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	fumee.EmissionDirection = Enum.NormalId.Back -- vers le joueur
	fumee.SpreadAngle = Vector2.new(25, 12)
	fumee.Speed = NumberRange.new(4, 9)
	fumee.Drag = 1
	fumee.Lifetime = NumberRange.new(1.3, 2.4)
	fumee.Rotation = NumberRange.new(0, 360)
	fumee.RotSpeed = NumberRange.new(-40, 40)
	fumee.Size = NumberSequence.new(2.5, 7)
	fumee.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	fumee.Rate = 0
	fumee.Parent = ancre
	ancre.Parent = workspace
	task.delay(12, function()
		ancre:Destroy()
	end)
	return fumee
end

-- les pièces du prix s'engouffrent dans la serrure
local function payer(serrure: Vector3)
	for numero = 1, 16 do
		task.delay(numero * 0.055, function()
			local piece = Panneau.ancre("Piece_Porte", serrure)
			piece.Shape = Enum.PartType.Cylinder
			piece.Size = Vector3.new(0.07, 0.5, 0.5)
			piece.Material = Enum.Material.Neon
			piece.Color = Color3.fromRGB(104, 110, 126)
			piece.Transparency = 0
			local cote = if numero % 2 == 0 then 1 else -1
			local depart = base * Vector3.new(cote * (2 + math.random() * 2), 0.5, 8.5)
			local sommet = base * Vector3.new(cote * (1 + math.random() * 2), 6.5, 6)
			piece.Position = depart
			piece.Parent = workspace
			animer(0.6, function(a)
				local b = a * a
				local place = depart:Lerp(sommet, b):Lerp(sommet:Lerp(serrure, b), b)
				piece.CFrame = CFrame.new(place)
					* base.Rotation
					* CFrame.Angles(a * 14, math.pi / 2 + a * 9, 0)
			end)
			piece:Destroy()
			son("electronicpingshort.wav", 0.16, 0.8 + numero * 0.05)
		end)
	end
end

local function chute(bloc: Model, corps: BasePart)
	local pivot = bloc:GetPivot()
	local centre = corps.Position
	local sol = base.Position.Y + 0.95 -- couché sur le seuil
	local touche = false
	animer(1.1, function(a)
		local t = a * 1.1
		local y = centre.Y - 24 * t * t
		if y < sol then
			-- un seul petit rebond
			local reste = t - math.sqrt((centre.Y - sol) / 24)
			y = sol + math.max(4 * reste - 13 * reste * reste, 0)
			if not touche then
				touche = true
				son("snap.mp3", 0.6, 0.45)
				son("splat.wav", 0.3, 0.6)
			end
		end
		local avance = base.ZVector * 3 * math.min(t, 0.7)
		local tourne = CFrame.fromAxisAngle(base.XVector, math.rad(90) * math.min(t / 0.4, 1))
		bloc:PivotTo(
			CFrame.new(centre.X + avance.X, y, centre.Z + avance.Z)
				* tourne
				* CFrame.new(-centre)
				* pivot
		)
	end)
end

local function lireChaines(): { BasePart }
	local chaines: { BasePart } = {}
	for _, piece in cadenas:GetChildren() do
		if piece:IsA("BasePart") then
			table.insert(chaines, piece)
		end
	end
	return chaines
end

local function raconter(viser: (CFrame) -> ())
	local bloc = cadenas:WaitForChild("Bloc_Cadenas") :: Model
	local corps = bloc:WaitForChild("Cadenas_Corps") :: BasePart
	local anse = bloc:WaitForChild("Cadenas_Anse") :: BasePart
	local serrure = bloc:WaitForChild("Cadenas_Serrure") :: BasePart
	local contour = bloc:FindFirstChildOfClass("Highlight")
	local yeux = porte:WaitForChild("Porte_Crane_Yeux") :: BasePart
	local regard = yeux:FindFirstChildOfClass("PointLight")
	local machoire = porte:WaitForChild("Porte_Crane_Machoire") :: BasePart
	local function plan(oeil: Vector3, cible: Vector3): CFrame
		return CFrame.lookAt(base * oeil, base * cible)
	end

	-- 1. la caméra glisse jusqu'au cadenas, les pièces entrent dans la serrure
	local depart = workspace.CurrentCamera.CFrame
	local gros = plan(Vector3.new(2.6, 4.2, 9.5), Vector3.new(0, 4.3, 2))
	Cinema.zoom(46, 1.1)
	animer(1.1, function(a)
		viser(depart:Lerp(gros, doux(a)))
	end)
	payer(serrure.Position)
	local serre = plan(Vector3.new(1.2, 4, 7.6), Vector3.new(0, 4.3, 2))
	Cinema.zoom(38, 1.5)
	animer(1.5, function(a)
		viser(gros:Lerp(serre, doux(a)))
		serrure.Color = ROUGE:Lerp(Color3.fromRGB(255, 225, 140), a)
	end)

	-- 2. il tremble, l'anse saute : au même instant les battants cognent
	local place = bloc:GetPivot()
	son("swordslash.wav", 0.35, 0.45)
	animer(0.7, function(a)
		local force = 0.07 * a
		bloc:PivotTo(
			CFrame.new((math.random() - 0.5) * force, (math.random() - 0.5) * force, 0) * place
		)
		tourner(math.sin(a * 40) * 0.8 * a)
	end)
	bloc:PivotTo(place)
	son("snap.mp3", 0.6, 0.8)
	local pivotAnse = anse:GetPivot()
	local cadreAnse = pivotAnse:ToObjectSpace(anse.CFrame)
	animer(0.55, function(a)
		local monte = TweenService:GetValue(
			math.min(a * 2, 1),
			Enum.EasingStyle.Back,
			Enum.EasingDirection.Out
		)
		local tourne = doux(math.clamp(a * 2 - 1, 0, 1))
		anse.CFrame = pivotAnse
			* CFrame.new(0, 0.7 * monte, 0)
			* CFrame.Angles(0, math.rad(120 * tourne), 0)
			* cadreAnse
		tourner(3 * monte)
	end)

	-- 3. tout lâche d'un coup : cadenas, chaînes et battants, vus de loin
	if contour then
		contour.Enabled = false
	end
	son("snap.mp3", 0.7, 0.55)
	son("swordslash.wav", 0.5, 0.3)
	task.spawn(chute, bloc, corps)
	local chaines = lireChaines()
	for _, chaine in chaines do
		local tombe = if chaine.Name == "Cadenas_Ancres" then 0 else 4.5
		TweenService:Create(
			chaine,
			TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = chaine.CFrame - Vector3.new(0, tombe, 0), Transparency = 1 }
		):Play()
	end
	laisserPasser()
	local lumiere = creerLueur(0)
	TweenService:Create(lumiere, TweenInfo.new(2.6), { Brightness = 3 }):Play()
	brume(
		"Porte_Poussiere",
		base * CFrame.new(0, 0.8, 2),
		Vector3.new(11, 1, 1),
		Color3.fromRGB(110, 70, 60)
	):Emit(22)
	local souffle = brume("Porte_Brume", base * CFrame.new(0, 5, -4), Vector3.new(9, 9, 1), ROUGE)
	souffle.Rate = 26

	-- le crâne se réveille : ses yeux flambent, sa mâchoire s'ouvre
	TweenService:Create(yeux, TweenInfo.new(0.4), { Color = Color3.fromRGB(255, 150, 60) }):Play()
	if regard then
		TweenService:Create(regard, TweenInfo.new(0.4), { Brightness = 5, Range = 16 }):Play()
	end
	TweenService:Create(
		machoire,
		TweenInfo.new(0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ CFrame = machoire.CFrame - Vector3.new(0, 0.7, 0) }
	):Play()

	local loin = plan(Vector3.new(-3.5, 2.2, 21), Vector3.new(0, 8.2, 0))
	local entree = plan(Vector3.new(0, 4.6, 10), Vector3.new(0, 6, -8))
	Cinema.zoom(74, 0.35)
	animer(0.35, function(a)
		viser(
			serre:Lerp(
				loin,
				TweenService:GetValue(a, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
			)
		)
		tourner(3 + 5 * a)
	end)
	Cinema.zoom(54, 3.4)
	animer(3.4, function(a)
		local secousse = 0.09 * (1 - a) ^ 2
		viser(
			loin:Lerp(entree, doux(a))
				* CFrame.new((math.random() - 0.5) * secousse, (math.random() - 0.5) * secousse, 0)
		)
		-- lourde : elle démarre lentement puis se pose
		tourner(8 + (ANGLE - 8) * doux(math.min(a / 0.85, 1)))
	end)
	souffle.Rate = 0
	son("splat.wav", 0.35, 0.4)
	TweenService:Create(lumiere, TweenInfo.new(2), { Brightness = 1.4 }):Play()
	annoncer("La porte est ouverte !")
	task.wait(1.6)
end

local function jouer()
	local camera = workspace.CurrentCamera
	local personnage = player.Character
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	Cinema.debut()
	if personnage and racine and racine:IsA("BasePart") then
		racine.Anchored = true
		Cinema.cacher(personnage, true)
	end
	Compagnon.cacher(true)
	local vue = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("ScenePorte", Enum.RenderPriority.Camera.Value + 1, function()
		camera.CFrame = vue
	end)
	local ok, erreur = pcall(raconter, function(cadre: CFrame)
		vue = cadre
	end)
	if not ok then
		warn(`[Porte] {erreur}`)
	end

	-- toujours tout remettre en place, même après une erreur
	RunService:UnbindFromRenderStep("ScenePorte")
	camera.CameraType = Enum.CameraType.Custom
	tourner(ANGLE)
	laisserPasser()
	Compagnon.cacher(false)
	if personnage and racine and racine:IsA("BasePart") then
		Cinema.cacher(personnage, false)
		racine.Anchored = false
	end
	Cinema.fin()
	for _, piece in cadenas:GetDescendants() do
		if piece:IsA("BasePart") then
			piece.CanCollide = false
			TweenService:Create(piece, TweenInfo.new(1), { Transparency = 1 }):Play()
		end
	end
end

-- pas assez de pièces : la porte tremble mais le cadenas la retient
local function resister()
	son("snap.mp3", 0.4, 0.6)
	animer(0.6, function(a)
		tourner(math.abs(math.sin(a * 3 * math.pi)) * 3 * (1 - a))
	end)
	tourner(0)
end

-- la porte en haut du deuxième escalier : fermée tant que l'étage 3 n'existe pas
local function annoncerSuite()
	local suite = workspace:WaitForChild("porte_etage_3") :: Model
	local ancre = Panneau.ancre("Porte_Etage_3", suite:GetPivot() * Vector3.new(0, 3.6, 3.6))
	ancre.Parent = workspace
	local texte = Panneau.texte(ancre, 6.4, 60)
	texte.Text = "Étage 3\nBientôt"
	texte.TextColor3 = Panneau.OR
end

function Porte.demarrer(reperes: Instance, ouvrir: RemoteEvent, annonce: (string) -> ())
	annoncer = annonce
	task.spawn(annoncerSuite)
	porte = workspace:WaitForChild("porte_sombre") :: Model
	cadenas = workspace:WaitForChild("cadenas") :: Model
	base = porte:GetPivot()
	for nom, sens in { Gauche = 1, Droite = -1 } do
		local modele = porte:WaitForChild("Battant_" .. nom) :: Model
		table.insert(battants, { modele = modele, ferme = modele:GetPivot(), sens = sens })
	end

	if player:GetAttribute("PorteOuverte") then
		tourner(ANGLE) -- déjà payée lors d'une partie précédente
		laisserPasser()
		creerLueur(1.4)
		cadenas:Destroy()
		return
	end

	local ancre = Panneau.ancre("Porte_Prix", base * Vector3.new(0, 3.6, 3.6))
	ancre.Parent = workspace
	local bouton = Panneau.bouton(ancre, "Ouvrir", 0.6, 10)
	bouton.ObjectText = "Porte de l'étage 2"
	local prix = Piece.prix(ancre, reperes:WaitForChild("Kebab") :: BasePart, 6.4, 60)
	prix.titre.Text = "Porte de l'étage 2"
	prix.montant.Text = Nombres.prix(Config.PrixPorte)

	local function actualiser()
		local assez = (player:GetAttribute("Essence") :: number) >= Config.PrixPorte
		prix.montant.TextColor3 = if assez then Panneau.OR else Panneau.ROUGE
	end
	local lien = player:GetAttributeChangedSignal("Essence"):Connect(actualiser)
	actualiser()

	local occupe = false
	bouton.Triggered:Connect(function()
		if occupe then
			return
		end
		local manque = Config.PrixPorte - (player:GetAttribute("Essence") :: number)
		if manque <= 0 then
			ouvrir:FireServer()
			return
		end
		occupe = true
		annoncer(`Il te manque {Nombres.prix(manque)} pièces !`)
		resister()
		occupe = false
	end)
	player:GetAttributeChangedSignal("PorteOuverte"):Connect(function()
		if player:GetAttribute("PorteOuverte") then
			lien:Disconnect()
			prix.affiche:Destroy()
			ancre:Destroy()
			jouer()
		end
	end)
end

return Porte
