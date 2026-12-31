--!strict
-- Le cadre des améliorations en 3D : fer forgé, braises et brochettes croisées.
-- L'avant est du côté -Z, le centre du modèle est le centre du panneau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local CadreModele = {}

CadreModele.LARGEUR = 22
CadreModele.HAUTEUR = 12
CadreModele.SOUS_LE_CADRE = 1.7 -- vide entre le sol et le panneau
CadreModele.BRAISE = Color3.fromRGB(255, 120, 25)
CadreModele.ETEINT = Color3.fromRGB(35, 20, 14)

local FER = Color3.fromRGB(52, 48, 50)
local FER_SOMBRE = Color3.fromRGB(27, 25, 28)
local FER_CLAIR = Color3.fromRGB(92, 88, 92)
local ARGENT = Color3.fromRGB(196, 203, 214)
local FOND = Color3.fromRGB(20, 13, 12)
local BOIS = Color3.fromRGB(74, 44, 26)

export type Cadre = {
	modele: Model,
	lueurs: { BasePart }, -- tout ce qui s'allume
	lumieres: { Light },
	ecran: Part, -- porte les trois améliorations
	titre: Part,
	medaille: Part,
	braises: ParticleEmitter,
}

-- style : couleur des braises, et une médaille lisse au lieu de la pièce du jeu.
function CadreModele.creer(centre: CFrame, style: Color3?): Cadre
	local braise = style or CadreModele.BRAISE
	local L, H = CadreModele.LARGEUR, CadreModele.HAUTEUR
	local modele = Instance.new("Model")
	modele.Name = "cadre_ameliorations"
	local lueurs: { BasePart } = {}
	local hasard = Random.new(7)

	local function piece(
		taille: Vector3,
		place: CFrame,
		couleur: Color3,
		matiere: Enum.Material,
		forme: Enum.PartType?
	): Part
		local part = Instance.new("Part")
		part.Shape = forme or Enum.PartType.Block
		part.Size = taille
		part.CFrame = centre * place
		part.Color = couleur
		part.Material = matiere
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if matiere == Enum.Material.Neon then
			table.insert(lueurs, part)
		end
		part.Parent = modele
		return part
	end

	-- plaque pleine aux coins coupés
	local function plaque(
		l: number,
		h: number,
		coin: number,
		y: number,
		z: number,
		e: number,
		couleur: Color3,
		matiere: Enum.Material
	)
		piece(Vector3.new(l - 2 * coin, h, e), CFrame.new(0, y, z), couleur, matiere)
		for _, cote in { -1, 1 } do
			piece(
				Vector3.new(coin, h - 2 * coin, e),
				CFrame.new(cote * (l - coin) / 2, y, z),
				couleur,
				matiere
			)
			for _, sens in { -1, 1 } do
				piece(
					Vector3.new(coin * math.sqrt(2), coin * math.sqrt(2), e * 0.98),
					CFrame.new(cote * (l / 2 - coin), y + sens * (h / 2 - coin), z)
						* CFrame.Angles(0, 0, math.pi / 4),
					couleur,
					matiere
				)
			end
		end
	end

	-- baguette qui fait le tour, coins coupés compris
	local function contour(
		l: number,
		h: number,
		coin: number,
		y: number,
		z: number,
		epaisseur: number,
		e: number,
		couleur: Color3,
		matiere: Enum.Material
	)
		local x, v = l / 2, h / 2
		local points = {
			Vector2.new(-x + coin, v),
			Vector2.new(x - coin, v),
			Vector2.new(x, v - coin),
			Vector2.new(x, -v + coin),
			Vector2.new(x - coin, -v),
			Vector2.new(-x + coin, -v),
			Vector2.new(-x, -v + coin),
			Vector2.new(-x, v - coin),
		}
		for numero, a in points do
			local b = points[numero % #points + 1]
			local ecart = b - a
			local milieu = (a + b) / 2
			piece(
				Vector3.new(ecart.Magnitude + epaisseur * 0.414, epaisseur, e),
				CFrame.new(milieu.X, milieu.Y + y, z)
					* CFrame.Angles(0, 0, math.atan2(ecart.Y, ecart.X)),
				couleur,
				matiere
			)
		end
	end

	local function rivet(x: number, y: number, z: number, taille: number)
		piece(
			Vector3.new(0.12, taille * 1.5, taille * 1.5),
			CFrame.new(x, y, z) * CFrame.Angles(0, math.pi / 2, 0),
			FER_SOMBRE,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		piece(
			Vector3.one * taille,
			CFrame.new(x, y, z - 0.04),
			ARGENT,
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
	end

	-- FOND ET BORDURES, de l'arrière vers l'avant
	plaque(L, H, 1.6, 0, 0.25, 0.7, FER_SOMBRE, Enum.Material.Slate)
	plaque(L - 1.6, H - 1.6, 1.2, 0, -0.16, 0.2, FOND, Enum.Material.Slate)
	contour(L + 0.5, H + 0.5, 1.75, 0, 0.3, 0.45, 1.1, FER_CLAIR, Enum.Material.Metal)
	contour(L - 0.5, H - 0.5, 1.5, 0, -0.1, 0.75, 1.2, FER, Enum.Material.CorrodedMetal)
	contour(L - 0.5, H - 0.5, 1.5, 0, -0.72, 0.16, 0.1, braise, Enum.Material.Neon)
	contour(L - 1.5, H - 1.5, 1.2, 0, -0.32, 0.3, 0.45, braise, Enum.Material.Neon)
	contour(L - 2.05, H - 2.05, 1.05, 0, -0.32, 0.14, 0.4, ARGENT, Enum.Material.Metal)

	-- RIVETS le long des montants
	for _, cote in { -1, 1 } do
		for y = -3, 3, 3 do
			rivet(cote * (L / 2 + 0.25), y, -0.28, 0.32)
		end
		for x = 7.2, 9, 1.8 do
			rivet(cote * x, H / 2 + 0.25, -0.28, 0.28)
			rivet(cote * x, -H / 2 - 0.25, -0.28, 0.28)
		end
	end

	-- ÉQUERRES : une pointe de fer et une braise sertie à chaque coin
	for _, cote in { -1, 1 } do
		for _, sens in { -1, 1 } do
			local coin = CFrame.new(cote * (L / 2 - 0.95), sens * (H / 2 - 0.95), -0.55)
				* CFrame.Angles(0, 0, math.pi / 4)
			piece(Vector3.new(1.7, 1.7, 0.5), coin, FER_SOMBRE, Enum.Material.Metal)
			piece(Vector3.new(1.35, 1.35, 0.6), coin, FER_CLAIR, Enum.Material.DiamondPlate)
			piece(Vector3.new(0.8, 0.8, 0.7), coin, FER_SOMBRE, Enum.Material.Metal)
			piece(
				Vector3.one * 0.62,
				coin * CFrame.new(0, 0, -0.32),
				braise,
				Enum.Material.Neon,
				Enum.PartType.Ball
			)
			-- volute vers l'extérieur
			piece(
				Vector3.new(0.35, 1.5, 0.35),
				CFrame.new(cote * (L / 2 + 0.2), sens * (H / 2 + 0.2), 0.1)
					* CFrame.Angles(0, 0, -cote * sens * math.pi / 4),
				FER,
				Enum.Material.Metal
			)
			piece(
				Vector3.one * 0.5,
				CFrame.new(cote * (L / 2 + 0.72), sens * (H / 2 + 0.72), 0.1),
				ARGENT,
				Enum.Material.Metal,
				Enum.PartType.Ball
			)
		end
	end

	-- FISSURES incandescentes dans la pierre du fond
	for _, cote in { -1, 1 } do
		local x, y = cote * 9.3, 4.2
		for _ = 1, 4 do
			local longueur = hasard:NextNumber(0.5, 0.9)
			local angle = hasard:NextNumber(-1.1, 1.1) - math.pi / 2
			local dx, dy = math.cos(angle) * longueur, math.sin(angle) * longueur
			piece(
				Vector3.new(longueur, 0.07, 0.05),
				CFrame.new(x + dx / 2, y + dy / 2, -0.27) * CFrame.Angles(0, 0, angle),
				braise,
				Enum.Material.Neon
			)
			x += dx
			y += dy
		end
	end

	-- BROCHETTES croisées derrière le titre
	for _, cote in { -1, 1 } do
		local axe = CFrame.new(0, H / 2 + 1.5, 0.15) * CFrame.Angles(0, 0, cote * math.rad(68))
		piece(Vector3.new(0.2, 17, 0.2), axe, ARGENT, Enum.Material.Metal)
		piece(Vector3.new(0.42, 1.7, 0.42), axe * CFrame.new(0, -8, 0), BOIS, Enum.Material.Wood)
		piece(
			Vector3.new(0.5, 0.18, 0.5),
			axe * CFrame.new(0, -7.1, 0),
			FER_CLAIR,
			Enum.Material.Metal
		)
		piece(
			Vector3.new(0.12, 0.9, 0.12),
			axe * CFrame.new(0, 8.8, 0),
			ARGENT,
			Enum.Material.Metal
		)
		for numero, morceau in
			{
				{ 1, Color3.fromRGB(150, 82, 40) },
				{ 0.7, Color3.fromRGB(200, 50, 35) },
				{ 1, Color3.fromRGB(168, 96, 48) },
				{ 0.65, Color3.fromRGB(150, 90, 150) },
			}
		do
			local taille = morceau[1] :: number
			piece(
				Vector3.new(taille, taille * 0.85, taille),
				axe * CFrame.new(0, 4.6 + numero * 0.8, 0) * CFrame.Angles(0, numero, 0),
				morceau[2] :: Color3,
				Enum.Material.Pebble
			)
		end
	end

	-- PLAQUE DU TITRE
	local haut = H / 2 + 0.35
	plaque(11.4, 2.2, 1.05, haut, -0.55, 0.7, FER_SOMBRE, Enum.Material.Metal)
	contour(11.4, 2.2, 1.05, haut, -0.8, 0.26, 0.5, ARGENT, Enum.Material.Metal)
	contour(10.7, 1.6, 0.76, haut, -0.94, 0.1, 0.12, braise, Enum.Material.Neon)
	for _, cote in { -1, 1 } do
		piece(
			Vector3.new(0.75, 0.75, 0.5),
			CFrame.new(cote * 5.75, haut, -0.8) * CFrame.Angles(0, 0, math.pi / 4),
			ARGENT,
			Enum.Material.Metal
		)
		piece(
			Vector3.one * 0.42,
			CFrame.new(cote * 5.75, haut, -1.05),
			braise,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
	end

	-- MÉDAILLE : la pièce du jeu au sommet
	local sommet = CFrame.new(0, haut + 2.25, -0.35) * CFrame.Angles(0, math.pi / 2, 0)
	piece(Vector3.new(0.45, 2.9, 2.9), sommet, FER, Enum.Material.Metal, Enum.PartType.Cylinder)
	piece(Vector3.new(0.5, 2.65, 2.65), sommet, braise, Enum.Material.Neon, Enum.PartType.Cylinder)
	piece(Vector3.new(0.6, 2.4, 2.4), sommet, ARGENT, Enum.Material.Metal, Enum.PartType.Cylinder)

	-- BAC À BRAISES en bas, comme un petit grill
	local bas = -H / 2 + 0.05
	piece(Vector3.new(13, 0.75, 1.1), CFrame.new(0, bas, -1), FER_SOMBRE, Enum.Material.Metal)
	piece(
		Vector3.new(13.3, 0.16, 1.3),
		CFrame.new(0, bas + 0.36, -1),
		FER_CLAIR,
		Enum.Material.Metal
	)
	piece(Vector3.new(12.6, 0.1, 0.8), CFrame.new(0, bas + 0.42, -1), braise, Enum.Material.Neon)
	for x = -6, 6, 0.5 do
		local chaud = hasard:NextNumber() < 0.4
		piece(
			Vector3.new(
				hasard:NextNumber(0.4, 0.6),
				hasard:NextNumber(0.25, 0.4),
				hasard:NextNumber(0.4, 0.65)
			),
			CFrame.new(x, bas + 0.5, -1 + hasard:NextNumber(-0.18, 0.18))
				* CFrame.Angles(
					hasard:NextNumber(-0.5, 0.5),
					hasard:NextNumber(0, 3),
					hasard:NextNumber(-0.5, 0.5)
				),
			if chaud then braise else FER_SOMBRE,
			if chaud then Enum.Material.Neon else Enum.Material.Basalt
		)
	end
	for x = -6, 6, 2 do
		rivet(x, bas - 0.02, -1.58, 0.22)
	end

	-- PIEDS
	local pied = CadreModele.SOUS_LE_CADRE
	for _, cote in { -1, 1 } do
		local x = cote * 8.6
		piece(
			Vector3.new(0.9, pied + 0.8, 0.9),
			CFrame.new(x, -H / 2 - pied / 2 + 0.2, 0.2),
			FER,
			Enum.Material.CorrodedMetal
		)
		piece(
			Vector3.new(1.2, 0.25, 1.2),
			CFrame.new(x, -H / 2 - pied / 2, 0.2),
			ARGENT,
			Enum.Material.Metal
		)
		piece(
			Vector3.new(2, 0.35, 2.6),
			CFrame.new(x, -H / 2 - pied + 0.17, 0.2),
			FER_SOMBRE,
			Enum.Material.Metal
		)
		piece(
			Vector3.new(1.5, 0.3, 2),
			CFrame.new(x, -H / 2 - pied + 0.45, 0.2),
			FER_CLAIR,
			Enum.Material.Metal
		)
	end

	-- le seul bloc solide : on ne traverse pas le cadre
	local bloc = piece(
		Vector3.new(L, H + pied, 1.4),
		CFrame.new(0, -pied / 2, 0.1),
		FER,
		Enum.Material.Metal
	)
	bloc.Name = "Bloc"
	bloc.Transparency = 1
	bloc.CanCollide = true

	local function support(nom: string, taille: Vector3, place: CFrame): Part
		local part = piece(taille, place, FER, Enum.Material.SmoothPlastic)
		part.Name = nom
		part.Transparency = 1
		return part
	end
	local ecran = support("Ecran", Vector3.new(19, 8.9, 0.05), CFrame.new(0, -0.05, -0.62))
	ecran.CanQuery = true
	local titre = support("Titre", Vector3.new(10, 1.6, 0.05), CFrame.new(0, haut, -1.05))
	local medaille =
		support("Medaille", Vector3.new(2.35, 2.35, 0.05), CFrame.new(0, haut + 2.25, -0.7))

	-- LUMIÈRE ET ÉTINCELLES
	local lumieres: { Light } = {}
	for _, x in { -6, 6 } do
		local source = support("Source", Vector3.one * 0.2, CFrame.new(x, 0, -4))
		local lumiere = Instance.new("PointLight")
		lumiere.Color = braise:Lerp(Color3.new(1, 1, 1), 0.15)
		lumiere.Range = 20
		lumiere.Brightness = 1.1
		lumiere.Parent = source
		table.insert(lumieres, lumiere)
	end
	local foyer = support("Foyer", Vector3.new(12, 0.1, 0.6), CFrame.new(0, bas + 0.7, -1))
	local braises = Instance.new("ParticleEmitter")
	braises.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	braises.Color = ColorSequence.new(braise:Lerp(Color3.new(1, 1, 1), 0.4), braise)
	braises.LightEmission = 1
	braises.Size = NumberSequence.new(0.22, 0)
	braises.Lifetime = NumberRange.new(1.2, 2.4)
	braises.Speed = NumberRange.new(0.8, 2)
	braises.SpreadAngle = Vector2.new(20, 20)
	braises.EmissionDirection = Enum.NormalId.Top
	braises.Rate = 7
	braises.Parent = foyer

	-- la pièce gravée sur la médaille
	if Config.ImagePiece ~= 0 and not style then
		local image = Instance.new("Decal")
		image.Texture = `rbxassetid://{Config.ImagePiece}`
		image.Face = Enum.NormalId.Front
		image.Parent = medaille
	end

	modele.PrimaryPart = bloc
	return {
		modele = modele,
		lueurs = lueurs,
		lumieres = lumieres,
		ecran = ecran,
		titre = titre,
		medaille = medaille,
		braises = braises,
	}
end

return CadreModele
