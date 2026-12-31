--!strict
-- La lame : une traînée brillante suit la souris (ou le doigt), et passer assez vite
-- sur la cible compte comme une découpe.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Cinema = require(script.Parent.Cinema)
local Panneau = require(script.Parent.Panneau)

local Lame = {}

local DUREE = 0.17 -- secondes avant que la traînée s'efface
local LARGEUR = 15
local SEGMENTS = 24
local ECART_MIN = 3 -- pixels entre deux points
local PART_COUPEE = 0.45 -- part de la cible à traverser pour que ça compte
local TEMPS_MAX = 0.3 -- secondes pour la traverser : poser la souris dessus ne coupe pas
local HALO = Color3.fromRGB(255, 92, 30)

type Point = { position: Vector2, instant: number }
type Segment = { halo: Frame, coeur: Frame }

local function creerSegments(ecran: ScreenGui): { Segment }
	local function trait(couleur: Color3, transparence: number, ordre: number): Frame
		local cadre = Instance.new("Frame")
		cadre.AnchorPoint = Vector2.new(0.5, 0.5)
		cadre.BackgroundColor3 = couleur
		cadre.BackgroundTransparency = transparence
		cadre.BorderSizePixel = 0
		cadre.ZIndex = ordre
		cadre.Visible = false
		Panneau.arrondi(cadre, UDim.new(0.5, 0))
		cadre.Parent = ecran
		return cadre
	end
	local segments = {}
	for _ = 1, SEGMENTS do
		table.insert(segments, {
			halo = trait(HALO, 0.5, 1),
			coeur = trait(Panneau.BLANC, 0, 2),
		})
	end
	return segments
end

-- Longueur du trajet a -> b qui passe dans le cercle.
local function longueurDedans(a: Vector2, b: Vector2, centre: Vector2, rayon: number): number
	local trajet = b - a
	local longueur = trajet.Magnitude
	if longueur < 0.01 then
		return 0
	end
	local direction = trajet / longueur
	local milieu = (centre - a):Dot(direction)
	local ecart = (a + direction * milieu - centre).Magnitude
	if ecart >= rayon then
		return 0
	end
	local moitie = math.sqrt(rayon * rayon - ecart * ecart)
	return math.max(
		0,
		math.clamp(milieu + moitie, 0, longueur) - math.clamp(milieu - moitie, 0, longueur)
	)
end

-- couper reçoit la direction du geste. Renvoie de quoi allumer ou éteindre la lame.
function Lame.creer(cible: GuiObject, couper: (Vector2) -> ()): (boolean) -> ()
	local ecran = Instance.new("ScreenGui")
	ecran.Name = "Lame"
	ecran.IgnoreGuiInset = true
	ecran.ResetOnSpawn = false
	ecran.DisplayOrder = 12
	ecran.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local segments = creerSegments(ecran)

	local points: { Point } = {}
	local doigt: InputObject? = nil -- le dernier doigt posé : l'autre tient souvent le joystick
	local parcouru, entree, coupe = 0, 0, false

	local function oublier()
		table.clear(points)
		parcouru, coupe = 0, false
	end

	local function avancer(position: Vector2)
		local maintenant = os.clock()
		local dernier = points[#points]
		if dernier and (position - dernier.position).Magnitude < ECART_MIN then
			return
		end
		table.insert(points, { position = position, instant = maintenant })
		if not dernier or maintenant - dernier.instant > DUREE then
			parcouru, coupe = 0, false
			return
		end
		local rayon = cible.AbsoluteSize.X / 2
		local centre = cible.AbsolutePosition + cible.AbsoluteSize / 2
		local dedans = longueurDedans(dernier.position, position, centre, rayon)
		if dedans > 0 and not coupe then
			if parcouru == 0 or maintenant - entree > TEMPS_MAX then
				parcouru, entree = 0, maintenant
			end
			parcouru += dedans
			if parcouru > rayon * 2 * PART_COUPEE then
				coupe = true
				-- le geste depuis quelques points, plus stable que le dernier petit bout
				local depart = points[math.max(1, #points - 3)].position
				couper((position - depart).Unit)
			end
		end
		if (position - centre).Magnitude > rayon then
			parcouru, coupe = 0, false -- sortie : la prochaine traversée recompte
		end
	end

	local function dessiner()
		local maintenant = os.clock()
		while points[1] and maintenant - points[1].instant > DUREE do
			table.remove(points, 1)
		end
		while #points > SEGMENTS + 1 do
			table.remove(points, 1)
		end
		for numero, segment in segments do
			local a, b = points[numero], points[numero + 1]
			local visible = a ~= nil and b ~= nil
			segment.halo.Visible = visible
			segment.coeur.Visible = visible
			if visible then
				-- fine au bout, large vers la main, et la pointe effilée
				local force = 1 - (maintenant - b.instant) / DUREE
				local rang = numero / (#points - 1)
				local pointe = math.min(1, (#points - numero) / 3)
				local largeur = LARGEUR * math.clamp(force, 0, 1) * math.min(1, rang * 1.6) * pointe
				local trajet = b.position - a.position
				local milieu = (a.position + b.position) / 2 - ecran.AbsolutePosition
				local angle = math.deg(math.atan2(trajet.Y, trajet.X))
				for _, cadre in { segment.halo, segment.coeur } do
					local epaisseur = if cadre == segment.halo then largeur * 2.3 else largeur
					cadre.Position = UDim2.fromOffset(milieu.X, milieu.Y)
					cadre.Rotation = angle
					cadre.Size = UDim2.fromOffset(trajet.Magnitude + epaisseur * 0.6, epaisseur)
				end
			end
		end
	end

	local liens: { RBXScriptConnection } = {}
	return function(oui: boolean)
		for _, lien in liens do
			lien:Disconnect()
		end
		table.clear(liens)
		oublier()
		doigt = nil
		dessiner()
		if not oui then
			return
		end
		liens = {
			UserInputService.InputBegan:Connect(function(entrant)
				if entrant.UserInputType == Enum.UserInputType.Touch then
					doigt = entrant
					oublier()
				end
			end),
			UserInputService.InputEnded:Connect(function(entrant)
				if entrant == doigt then
					doigt = nil
				end
			end),
			UserInputService.InputChanged:Connect(function(entrant)
				local souris = entrant.UserInputType == Enum.UserInputType.MouseMovement
				if Cinema.enCours() or not (souris or entrant == doigt) then
					return
				end
				-- clic droit maintenu : la souris est bloquée, elle tourne la caméra
				if souris and UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
					return
				end
				avancer(Vector2.new(entrant.Position.X, entrant.Position.Y))
			end),
			RunService.RenderStepped:Connect(dessiner),
		}
	end
end

return Lame
