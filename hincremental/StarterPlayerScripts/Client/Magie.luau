--!strict
-- La magie de la tour : des éclats volent jusqu'au kebab, qui les absorbe.
-- Ils sont rouges, puis bleus une fois que le kebab a sauté dans le Grand Feu.
-- Un éclat = un gain du serveur : le montant s'affiche au moment où il touche le kebab.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Panneau = require(script.Parent.Panneau)

local Magie = {}

export type Palette = {
	vif: Color3,
	clair: Color3,
	sombre: Color3,
	texte: Color3,
	voile: Color3, -- teinte de l'écran pendant une scène
}

Magie.ROUGE = {
	vif = Color3.fromRGB(255, 28, 18),
	clair = Color3.fromRGB(255, 96, 60),
	sombre = Color3.fromRGB(90, 0, 8),
	texte = Color3.fromRGB(255, 130, 100),
	voile = Color3.fromRGB(255, 150, 140),
} :: Palette
Magie.BLEU = {
	vif = Color3.fromRGB(25, 105, 255),
	clair = Color3.fromRGB(95, 195, 255),
	sombre = Color3.fromRGB(6, 18, 130),
	texte = Color3.fromRGB(130, 205, 255),
	voile = Color3.fromRGB(150, 190, 255),
} :: Palette

local NOM_VOILE = "Voile_Eveil"

type Eclat = {
	piece: Part,
	trainee: Trail,
	gain: number, -- pièces apportées, 0 pour un éclat de décor
	age: number,
	duree: number,
	rayon: number,
	angle: number,
	tour: number,
	hauteur: number,
}

export type Etat = {
	eclats: { Eclat },
	reserve: { Eclat },
	eclat: number, -- 1 juste après une absorption, puis retombe à 0
	lumiere: PointLight,
	flammes: ParticleEmitter,
	contour: Highlight?,
	palette: Palette,
}

local dossier = Instance.new("Folder")
dossier.Name = "Magie"
dossier.Parent = workspace

local function neon(taille: Vector3, couleur: Color3, forme: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Shape = forme or Enum.PartType.Block
	part.Size = taille
	part.Color = couleur
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function couleurTrainee(palette: Palette): ColorSequence
	return ColorSequence.new(palette.clair, palette.sombre)
end

local function nouvelEclat(palette: Palette): Eclat
	local piece = neon(Vector3.one * 0.34, palette.vif, Enum.PartType.Ball)
	local haut = Instance.new("Attachment")
	haut.Position = Vector3.new(0, 0.16, 0)
	haut.Parent = piece
	local bas = Instance.new("Attachment")
	bas.Position = Vector3.new(0, -0.16, 0)
	bas.Parent = piece
	local trainee = Instance.new("Trail")
	trainee.Attachment0 = haut
	trainee.Attachment1 = bas
	trainee.Color = couleurTrainee(palette)
	trainee.Transparency = NumberSequence.new(0.1, 1)
	trainee.WidthScale = NumberSequence.new(1, 0)
	trainee.LightEmission = 1
	trainee.FaceCamera = true
	trainee.Lifetime = 0.38
	trainee.Parent = piece
	return {
		piece = piece,
		trainee = trainee,
		gain = 0,
		age = 0,
		duree = 1,
		rayon = 0,
		angle = 0,
		tour = 0,
		hauteur = 0,
	}
end

function Magie.creer(kebab: BasePart, leMien: boolean): Etat
	local palette = Magie.ROUGE
	local flammes = Instance.new("ParticleEmitter")
	flammes.Name = "Aura"
	flammes.Texture = "rbxasset://textures/particles/fire_main.dds"
	flammes.Color = couleurTrainee(palette)
	flammes.LightEmission = 1
	flammes.Brightness = 3
	flammes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.6),
		NumberSequenceKeypoint.new(0.35, 3.2),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	flammes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	flammes.Lifetime = NumberRange.new(0.6, 1)
	flammes.Speed = NumberRange.new(1, 2.4)
	flammes.SpreadAngle = Vector2.new(30, 30)
	flammes.Rotation = NumberRange.new(0, 360)
	flammes.RotSpeed = NumberRange.new(-80, 80)
	flammes.EmissionDirection = Enum.NormalId.Top
	flammes.LockedToPart = true
	flammes.ZOffset = -1.2 -- derrière le kebab, pour ne pas le cacher
	flammes.Rate = 0
	flammes.Parent = kebab

	local lumiere = Instance.new("PointLight")
	lumiere.Color = palette.clair
	lumiere.Range = 9
	lumiere.Brightness = 0
	lumiere.Parent = kebab

	local contour: Highlight? = nil
	if leMien then
		local trait = Instance.new("Highlight")
		trait.FillColor = palette.vif
		trait.FillTransparency = 1
		trait.OutlineColor = palette.vif
		trait.OutlineTransparency = 1
		trait.DepthMode = Enum.HighlightDepthMode.Occluded
		trait.Adornee = kebab
		trait.Parent = kebab
		contour = trait
	end

	return {
		eclats = {},
		reserve = {},
		eclat = 0,
		lumiere = lumiere,
		flammes = flammes,
		contour = contour,
		palette = palette,
	}
end

-- Change la couleur de l'aura, des éclats et des montants.
function Magie.teinter(etat: Etat, palette: Palette)
	etat.palette = palette
	etat.flammes.Color = couleurTrainee(palette)
	etat.lumiere.Color = palette.clair
	local contour = etat.contour
	if contour then
		contour.FillColor = palette.vif
		contour.OutlineColor = palette.vif
	end
	for _, liste in { etat.eclats, etat.reserve } do
		for _, eclat in liste do
			eclat.piece.Color = palette.vif
			eclat.trainee.Color = couleurTrainee(palette)
		end
	end
end

function Magie.vider(etat: Etat)
	for _, eclat in etat.eclats do
		eclat.piece.Parent = nil
		table.insert(etat.reserve, eclat)
	end
	table.clear(etat.eclats)
end

function Magie.detruire(etat: Etat)
	Magie.vider(etat)
	for _, eclat in etat.reserve do
		eclat.piece:Destroy()
	end
end

-- duree : secondes de vol jusqu'au kebab.
function Magie.lancer(etat: Etat, centre: Vector3, duree: number, gain: number)
	local eclat = table.remove(etat.reserve) or nouvelEclat(etat.palette)
	eclat.age = 0
	eclat.duree = duree
	eclat.gain = gain
	eclat.rayon = 6 + math.random() * 7
	eclat.angle = math.random() * 2 * math.pi
	eclat.tour = (1.4 + math.random() * 1.6) * (if math.random() < 0.5 then -1 else 1)
	eclat.hauteur = -1 + math.random() * 7
	eclat.piece.Color = if math.random() < 0.3 then etat.palette.clair else etat.palette.vif
	eclat.piece.Position = centre
		+ Vector3.new(
			math.cos(eclat.angle) * eclat.rayon,
			eclat.hauteur,
			math.sin(eclat.angle) * eclat.rayon
		)
	eclat.trainee:Clear()
	eclat.piece.Parent = dossier
	table.insert(etat.eclats, eclat)
end

-- Avance d'une image. puissance : force de l'aura, de 0 à 1.
-- Renvoie les pièces apportées par les éclats qui viennent de toucher le kebab.
function Magie.actualiser(etat: Etat, centre: Vector3, puissance: number, dt: number): number
	local gain = 0
	local absorbe = false
	for numero = #etat.eclats, 1, -1 do
		local eclat = etat.eclats[numero]
		eclat.age += dt
		local a = eclat.age / eclat.duree
		if a >= 1 then
			absorbe = true
			gain += eclat.gain
			eclat.piece.Parent = nil
			table.remove(etat.eclats, numero)
			table.insert(etat.reserve, eclat)
		else
			-- spirale qui accélère vers le kebab
			local reste = 1 - a * a
			local angle = eclat.angle + eclat.tour * a
			eclat.piece.Position = centre
				+ Vector3.new(
					math.cos(angle) * eclat.rayon * reste,
					eclat.hauteur * reste,
					math.sin(angle) * eclat.rayon * reste
				)
		end
	end
	if absorbe then
		etat.eclat = 1
	end
	etat.eclat *= math.exp(-7 * dt)

	etat.flammes.Rate = 12 + 18 * puissance
	etat.lumiere.Brightness = 0.5 + 0.9 * puissance + etat.eclat * 1.2
	local contour = etat.contour
	if contour then
		contour.OutlineTransparency = 0.75 - 0.35 * puissance - 0.35 * etat.eclat
		contour.FillTransparency = 1 - 0.25 * etat.eclat
	end
	return gain
end

-- Les textes resservent : il en part jusqu'à 10 par seconde, les recréer ferait des à-coups.
type Nombre = { ancre: Part, texte: TextLabel, bord: UIStroke, affiche: BillboardGui }
local nombresLibres: { Nombre } = {}

local function nouveauNombre(): Nombre
	local ancre = Panneau.ancre("Gain", Vector3.zero)
	local texte = Panneau.texte(ancre, 0.6, 45)
	texte.TextSize = 24
	ancre.Parent = dossier
	return {
		ancre = ancre,
		texte = texte,
		bord = texte:FindFirstChildOfClass("UIStroke") :: UIStroke,
		affiche = texte.Parent :: BillboardGui,
	}
end

-- Le « +12 » qui s'envole du kebab au moment de l'impact.
function Magie.nombre(centre: Vector3, message: string, palette: Palette)
	local nombre = table.remove(nombresLibres) or nouveauNombre()
	local ancre, texte, bord = nombre.ancre, nombre.texte, nombre.bord
	ancre.Position = centre + Vector3.new(math.random() - 0.5, 0.6, math.random() - 0.5)
	texte.Text = message
	texte.TextColor3 = palette.texte
	texte.TextTransparency = 0
	bord.Transparency = 0
	nombre.affiche.Enabled = true
	local duree = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ancre, duree, { Position = ancre.Position + Vector3.new(0, 1.8, 0) }):Play()
	local fondu =
		TweenInfo.new(0.45, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.45)
	TweenService:Create(texte, fondu, { TextTransparency = 1 }):Play()
	TweenService:Create(bord, fondu, { Transparency = 1 }):Play()
	task.delay(1, function()
		nombre.affiche.Enabled = false
		table.insert(nombresLibres, nombre)
	end)
end

-- POUR LA SCÈNE D'ÉVEIL ----------------------------------------------------
-- Assombrit et teinte l'écran. duree 0 ou plus ; force 0 retire le voile.
function Magie.voile(force: number, duree: number, eclair: number?, palette: Palette?)
	local existant = Lighting:FindFirstChild(NOM_VOILE)
	local voile = (existant or Instance.new("ColorCorrectionEffect")) :: ColorCorrectionEffect
	voile.Name = NOM_VOILE
	voile.Parent = Lighting
	if eclair then
		voile.Brightness = eclair
	end
	TweenService:Create(voile, TweenInfo.new(duree), {
		Brightness = -0.1 * force,
		Contrast = 0.15 * force,
		TintColor = Color3.new(1, 1, 1):Lerp((palette or Magie.ROUGE).voile, force),
	}):Play()
	if force == 0 then
		task.delay(duree, function()
			voile:Destroy()
		end)
	end
end

-- Cercle magique au sol. Renvoie une fonction qui le fait disparaître.
function Magie.cercle(sol: Vector3, palette: Palette): () -> ()
	local traits: { { part: Part, angle: number, rayon: number, sens: number } } = {}
	local function anneau(
		rayon: number,
		nombre: number,
		plein: number,
		epaisseur: number,
		sens: number
	)
		for numero = 0, nombre - 1 do
			local part = neon(
				Vector3.new(2 * math.pi * rayon / nombre * plein, 0.05, epaisseur),
				if sens > 0 then palette.vif else palette.clair
			)
			part.Parent = dossier
			table.insert(traits, {
				part = part,
				angle = numero * 2 * math.pi / nombre,
				rayon = rayon,
				sens = sens,
			})
		end
	end
	anneau(2.7, 24, 1.05, 0.09, 1)
	anneau(2.2, 8, 0.55, 0.22, -1)
	anneau(1.6, 16, 1.05, 0.06, 1)
	local debut = os.clock()
	local fin: number? = nil
	local lien: RBXScriptConnection
	lien = RunService.RenderStepped:Connect(function()
		local t = os.clock() - debut
		local taille = TweenService:GetValue(
			math.min(t / 0.5, 1),
			Enum.EasingStyle.Back,
			Enum.EasingDirection.Out
		)
		local transparence = 0
		if fin then
			transparence = math.min((os.clock() - fin) / 0.5, 1)
			taille += transparence * 0.8
		end
		for _, trait in traits do
			local angle = trait.angle + trait.sens * t * 1.1
			trait.part.Transparency = transparence
			trait.part.CFrame = CFrame.new(sol + Vector3.new(0, 0.16, 0))
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 0, trait.rayon * taille)
		end
		if transparence >= 1 then
			lien:Disconnect()
			for _, trait in traits do
				trait.part:Destroy()
			end
		end
	end)
	local function effacer()
		fin = fin or os.clock()
	end
	task.delay(6, effacer) -- même si la scène s'interrompt
	return effacer
end

-- Onde de choc quand le kebab s'éveille.
function Magie.onde(centre: Vector3, etat: Etat)
	local bulle = neon(Vector3.one, etat.palette.vif, Enum.PartType.Ball)
	bulle.Material = Enum.Material.ForceField
	bulle.Position = centre
	bulle.Parent = dossier
	TweenService:Create(
		bulle,
		TweenInfo.new(0.8, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Size = Vector3.one * 26, Transparency = 1 }
	):Play()
	task.delay(0.9, function()
		bulle:Destroy()
	end)
	etat.eclat = 1
	etat.flammes:Emit(25)
end

return Magie
