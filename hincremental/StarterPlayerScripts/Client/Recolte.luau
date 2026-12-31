--!strict
-- Le cercle au sol devant le cadre : tant que le joueur est dedans, une pièce apparaît en bas
-- de l'écran. On clique dessus, ou on la tranche avec la souris (Lame) pour gagner un peu plus.
-- C'est le serveur qui calcule et vérifie.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Lame = require(script.Parent.Lame)
local Nombres = require(ReplicatedStorage.Shared.Nombres)
local Panneau = require(script.Parent.Panneau)
local Piece = require(script.Parent.Piece)

local Recolte = {}

local arrondi, trait, son = Panneau.arrondi, Panneau.trait, Panneau.son

local PIXELS = 40 -- par stud, pour le dessin au sol
local DISTANCE_ANIMATION = 50 -- plus loin, les anneaux au sol ne tournent plus
local ROUGE = Color3.fromRGB(255, 52, 26)
local ORANGE = Color3.fromRGB(255, 140, 50)
local TAILLE_BOUTON = 140
local ECLATS = 4
local GOUTTES = 9
local COUPES_AIDE = 3 -- l'aide disparaît après tant de découpes

local player = Players.LocalPlayer
local modele: BasePart
local remote: RemoteEvent
local centre: Vector3
local apparu = false

local function tween(
	objet: Instance,
	duree: number,
	style: Enum.EasingStyle,
	but: { [string]: any }
)
	TweenService:Create(objet, TweenInfo.new(duree, style, Enum.EasingDirection.Out), but):Play()
end

-- LE CERCLE AU SOL ----------------------------------------------------------
local function rond(parent: Instance, diametre: number, couleur: Color3, epaisseur: number): Frame
	local cercle = Instance.new("Frame")
	cercle.AnchorPoint = Vector2.new(0.5, 0.5)
	cercle.Position = UDim2.fromScale(0.5, 0.5)
	cercle.Size = UDim2.fromScale(diametre, diametre)
	cercle.BackgroundTransparency = 1
	arrondi(cercle, UDim.new(0.5, 0))
	trait(cercle, couleur, epaisseur)
	cercle.Parent = parent
	return cercle
end

local function crans(
	cercle: Frame,
	nombre: number,
	taille: Vector2,
	couleur: Color3,
	duree: number
): Tween
	for numero = 0, nombre - 1 do
		local angle = numero * 2 * math.pi / nombre
		local cran = Instance.new("Frame")
		cran.AnchorPoint = Vector2.new(0.5, 0.5)
		cran.Position = UDim2.fromScale(0.5 + math.cos(angle) * 0.5, 0.5 + math.sin(angle) * 0.5)
		cran.Size = UDim2.fromOffset(taille.X, taille.Y)
		cran.Rotation = math.deg(angle) + 45
		cran.BackgroundColor3 = couleur
		cran.BorderSizePixel = 0
		cran.Parent = cercle
	end
	return TweenService:Create(
		cercle,
		TweenInfo.new(math.abs(duree), Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
		{ Rotation = if duree > 0 then 360 else -360 }
	)
end

-- Renvoie le zoom du dessin et la lumière, pour les faire réagir aux clics, et les rotations.
local function dessinerSol(): (UIScale, PointLight, TextLabel, { Tween })
	local diametre = Config.ZoneRayon * 2
	local dalle = Panneau.ancre("Zone_Recolte", centre + Vector3.new(0, 0.1, 0))
	dalle.Size = Vector3.new(diametre + 1, 0.1, diametre + 1)
	dalle.CFrame = CFrame.new(dalle.Position) * CFrame.Angles(0, math.rad(Config.CadreAngle), 0)
	dalle.Parent = workspace

	local ecran = Instance.new("SurfaceGui")
	ecran.Name = "ZoneRecolte"
	ecran.Face = Enum.NormalId.Top
	ecran.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	ecran.PixelsPerStud = PIXELS
	ecran.LightInfluence = 0
	ecran.Brightness = 1.6
	ecran.MaxDistance = 150
	ecran.ResetOnSpawn = false
	ecran.Parent = player:WaitForChild("PlayerGui")
	ecran.Adornee = dalle

	local fond = Instance.new("Frame")
	fond.AnchorPoint = Vector2.new(0.5, 0.5)
	fond.Position = UDim2.fromScale(0.5, 0.5)
	fond.Size = UDim2.fromOffset(diametre * PIXELS, diametre * PIXELS)
	fond.BackgroundColor3 = Color3.fromRGB(40, 4, 6)
	fond.BackgroundTransparency = 0.45
	arrondi(fond, UDim.new(0.5, 0))
	trait(fond, ROUGE, 9)
	fond.Parent = ecran
	local zoom = Instance.new("UIScale")
	zoom.Scale = 0
	zoom.Parent = fond

	local rotations = {
		crans(rond(fond, 0.86, ORANGE, 3), 12, Vector2.new(16, 16), ORANGE, 24),
		crans(rond(fond, 0.66, ROUGE, 5), 24, Vector2.new(9, 9), ROUGE, -18),
	}
	local piece = Piece.icone(modele)
	piece.AnchorPoint = Vector2.new(0.5, 0.5)
	piece.Position = UDim2.fromScale(0.5, 0.5)
	piece.Size = UDim2.fromScale(0.5, 0.5)
	piece.Rotation = 180 -- à l'endroit pour celui qui regarde le cadre
	piece.Parent = fond
	tween(zoom, 0.7, Enum.EasingStyle.Back, { Scale = 1 })

	local lumiere = Instance.new("PointLight")
	lumiere.Color = ROUGE
	lumiere.Range = 11
	lumiere.Brightness = 0.8
	lumiere.Parent = dalle

	local titre = Panneau.texte(dalle, 4.5, 70)
	titre.Text = "Zone de récolte"
	titre.TextColor3 = Panneau.OR
	local affiche = titre.Parent :: BillboardGui
	affiche.Adornee = dalle
	affiche.Parent = player:WaitForChild("PlayerGui")
	return zoom, lumiere, titre, rotations
end

-- LE BOUTON EN BAS DE L'ÉCRAN -------------------------------------------------
local function envoler(parent: Instance, message: string)
	local texte = Panneau.etiquette(34, Panneau.OR)
	texte.AnchorPoint = Vector2.new(0.5, 0.5)
	texte.Position = UDim2.new(0.5, math.random(-46, 46), 0, -8)
	texte.Size = UDim2.fromOffset(200, 40)
	texte.Text = message
	texte.ZIndex = 5
	texte.Parent = parent
	tween(texte, 0.8, Enum.EasingStyle.Quad, {
		Position = texte.Position - UDim2.fromOffset(0, 74),
		TextTransparency = 1,
	})
	local bord = texte:FindFirstChildOfClass("UIStroke")
	if bord then
		tween(bord, 0.8, Enum.EasingStyle.Quad, { Transparency = 1 })
	end
	for _ = 1, ECLATS do
		local angle = math.rad(math.random(200, 340))
		local distance = math.random(70, 125)
		local petite = Piece.icone(modele)
		petite.AnchorPoint = Vector2.new(0.5, 0.5)
		petite.Position = UDim2.fromScale(0.5, 0.5)
		petite.Size = UDim2.fromOffset(30, 30)
		petite.ZIndex = 1
		petite.Parent = parent
		tween(petite, 0.5, Enum.EasingStyle.Quart, {
			Position = UDim2.new(0.5, math.cos(angle) * distance, 0.5, math.sin(angle) * distance),
			Size = UDim2.fromOffset(6, 6),
			Rotation = math.random(-200, 200),
		})
		task.delay(0.5, function()
			petite:Destroy()
		end)
	end
	task.delay(0.8, function()
		texte:Destroy()
	end)
end

-- La lame traverse la pièce sans la couper : un trait de lumière et des gouttes de feu.
local function entailler(bloc: Frame, direction: Vector2)
	local angle = math.deg(math.atan2(direction.Y, direction.X))
	for _, style in { { ORANGE, 34, 0.4, 4 }, { Panneau.BLANC, 14, 0, 5 } } do
		local trace = Instance.new("Frame")
		trace.AnchorPoint = Vector2.new(0.5, 0.5)
		trace.Position = UDim2.fromScale(0.5, 0.5)
		trace.Size = UDim2.fromOffset(TAILLE_BOUTON * 0.6, style[2] :: number)
		trace.Rotation = angle
		trace.BackgroundColor3 = style[1] :: Color3
		trace.BackgroundTransparency = style[3] :: number
		trace.BorderSizePixel = 0
		trace.ZIndex = style[4] :: number
		arrondi(trace, UDim.new(0.5, 0))
		trace.Parent = bloc
		tween(
			trace,
			0.34,
			Enum.EasingStyle.Quad,
			{ Size = UDim2.fromOffset(TAILLE_BOUTON * 1.9, 0) }
		)
		task.delay(0.34, function()
			trace:Destroy()
		end)
	end
	for numero = 1, GOUTTES do
		-- elles giclent de chaque côté du trait, poussées dans le sens du geste
		local cote = Vector2.new(-direction.Y, direction.X) * (if numero % 2 == 0 then 1 else -1)
		local but = direction * math.random(-20, 110) + cote * math.random(35, 105)
		local taille = math.random(7, 15)
		local goutte = Instance.new("Frame")
		goutte.AnchorPoint = Vector2.new(0.5, 0.5)
		goutte.Position = UDim2.fromScale(0.5, 0.5)
		goutte.Size = UDim2.fromOffset(taille, taille)
		goutte.BackgroundColor3 = if math.random() < 0.5 then ORANGE else ROUGE
		goutte.BorderSizePixel = 0
		goutte.ZIndex = 4
		arrondi(goutte, UDim.new(0.5, 0))
		goutte.Parent = bloc
		tween(goutte, 0.45, Enum.EasingStyle.Quart, {
			Position = UDim2.new(0.5, but.X, 0.5, but.Y),
			Size = UDim2.fromOffset(0, 0),
		})
		task.delay(0.45, function()
			goutte:Destroy()
		end)
	end
end

-- coup reçoit vrai pour une découpe, faux pour un clic.
local function creerBouton(hud: ScreenGui, coup: (boolean) -> ())
	local bloc = Instance.new("Frame")
	bloc.Name = "Recolte"
	bloc.AnchorPoint = Vector2.new(0.5, 1)
	bloc.Position = UDim2.new(0.5, 0, 1, -34)
	bloc.Size = UDim2.fromOffset(TAILLE_BOUTON, TAILLE_BOUTON)
	bloc.BackgroundTransparency = 1
	bloc.Visible = false
	bloc.Parent = hud
	local echelle = Instance.new("UIScale")
	echelle.Scale = 0
	echelle.Parent = bloc

	local bouton = Instance.new("TextButton")
	bouton.Name = "Piece"
	bouton.AnchorPoint = Vector2.new(0.5, 0.5)
	bouton.Position = UDim2.fromScale(0.5, 0.5)
	bouton.Size = UDim2.fromScale(1, 1)
	bouton.BackgroundTransparency = 1
	bouton.Text = ""
	bouton.ZIndex = 3
	bouton.Parent = bloc
	local piece = Piece.icone(modele)
	piece.AnchorPoint = Vector2.new(0.5, 0.5)
	piece.Position = UDim2.fromScale(0.5, 0.5)
	piece.Size = UDim2.fromScale(1, 1)
	piece.ZIndex = 3
	piece.Parent = bouton
	local zoom = Instance.new("UIScale")
	zoom.Parent = bouton

	local aide = Panneau.etiquette(20, Panneau.BLANC)
	aide.AnchorPoint = Vector2.new(0.5, 0)
	aide.Position = UDim2.new(0.5, 0, 1, 2)
	aide.Size = UDim2.fromOffset(460, 26)
	aide.Parent = bloc

	local dernier = 0
	local coupes = 0
	local function frapper(tranche: boolean)
		local maintenant = os.clock()
		local parSeconde = player:GetAttribute("ParSeconde") :: number
		local gain = Config.gainRecolte(parSeconde, maintenant - dernier, tranche)
		dernier = maintenant
		envoler(bloc, "+" .. Nombres.court(gain))
		coup(tranche)
	end

	bouton.Activated:Connect(function()
		if os.clock() - dernier < 0.1 then
			return -- le doigt qui vient de trancher se relève sur le bouton
		end
		-- elle s'écrase, rebondit et penche d'un côté ou de l'autre
		zoom.Scale = 0.78
		tween(zoom, 0.35, Enum.EasingStyle.Back, { Scale = 1 })
		piece.Rotation = if math.random() < 0.5 then -16 else 16
		tween(piece, 0.4, Enum.EasingStyle.Back, { Rotation = 0 })
		son("electronicpingshort.wav", 0.28, 1.15 + math.random() * 0.35)
		frapper(false)
	end)

	local armer = Lame.creer(bouton, function(direction: Vector2)
		entailler(bloc, direction)
		-- la lame l'emporte un peu dans son élan
		bouton.Position = UDim2.new(0.5, direction.X * 18, 0.5, direction.Y * 18)
		tween(bouton, 0.4, Enum.EasingStyle.Back, { Position = UDim2.fromScale(0.5, 0.5) })
		zoom.Scale = 1.14
		tween(zoom, 0.3, Enum.EasingStyle.Quad, { Scale = 1 })
		piece.Rotation = if direction.X < 0 then -20 else 20
		tween(piece, 0.45, Enum.EasingStyle.Back, { Rotation = 0 })
		son("swordslash.wav", 0.2, 1.2 + math.random() * 0.4)
		coupes += 1
		aide.Visible = coupes < COUPES_AIDE
		frapper(true)
	end)
	local montre = 0
	return function(oui: boolean)
		montre += 1
		local numero = montre
		armer(oui)
		if oui then
			local tactile = UserInputService.PreferredInput == Enum.PreferredInput.Touch
			aide.Text = if tactile
				then "Glisse ton doigt dessus pour trancher"
				else "Passe la souris dessus pour trancher"
			bloc.Visible = true
			local taille = math.clamp(hud.AbsoluteSize.Y / 900, 0.6, 1.4)
			tween(echelle, 0.35, Enum.EasingStyle.Back, { Scale = taille })
		else
			tween(echelle, 0.15, Enum.EasingStyle.Quad, { Scale = 0 })
			task.delay(0.15, function()
				if montre == numero then
					bloc.Visible = false
				end
			end)
		end
	end
end

local function estDedans(): boolean
	local racine = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (racine and racine:IsA("BasePart")) then
		return false
	end
	local ecart = racine.Position - centre
	return Vector2.new(ecart.X, ecart.Z).Magnitude < Config.ZoneRayon and math.abs(ecart.Y) < 9
end

-- Appelé quand le cadre des améliorations arrive.
function Recolte.apparaitre()
	if apparu then
		return
	end
	apparu = true
	local zoom, lumiere, titre, rotations = dessinerSol()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud") :: ScreenGui
	local montrer = creerBouton(hud, function(tranche: boolean)
		remote:FireServer(tranche)
		zoom.Scale = 0.94
		tween(zoom, 0.3, Enum.EasingStyle.Back, { Scale = 1 })
		lumiere.Brightness = 3
		tween(lumiere, 0.4, Enum.EasingStyle.Quad, { Brightness = 1.6 })
	end)
	task.spawn(function()
		local dedans, tourne = false, false
		while true do
			local proche = (workspace.CurrentCamera.CFrame.Position - centre).Magnitude
				< DISTANCE_ANIMATION
			if proche ~= tourne then
				tourne = proche
				for _, rotation in rotations do
					if proche then
						rotation:Play()
					else
						rotation:Pause()
					end
				end
			end
			local maintenant = estDedans()
			if maintenant ~= dedans then
				dedans = maintenant
				montrer(dedans)
				titre.Visible = not dedans
				tween(
					lumiere,
					0.3,
					Enum.EasingStyle.Quad,
					{ Brightness = if dedans then 1.6 else 0.8 }
				)
			end
			task.wait(0.1)
		end
	end)
end

function Recolte.demarrer(reperes: Instance, recolter: RemoteEvent)
	modele = reperes:WaitForChild("Kebab") :: BasePart
	remote = recolter
	local planche = reperes:WaitForChild("Cuisine"):WaitForChild("1") :: CFrameValue
	centre = Config.positionZone(planche.Value.Position)
end

return Recolte
