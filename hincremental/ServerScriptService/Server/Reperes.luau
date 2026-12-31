--!strict
-- Lit le décor (escalier et cuisine) et publie les positions utiles pour les clients.
-- Le décor n'est jamais modifié : si la tour est déplacée, tout suit au prochain lancement.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

export type Zone = { cadre: CFrame, taille: Vector3 }

local Reperes = {}

local PROFONDEUR_MARCHE = 6.65 / 28.6 -- profondeur d'une marche par rapport à sa largeur

local function publier(dossier: Folder, numero: number, cadre: CFrame, taille: Vector3)
	local valeur = Instance.new("CFrameValue")
	valeur.Name = tostring(numero)
	valeur.Value = cadre
	valeur:SetAttribute("Taille", taille)
	valeur.Parent = dossier
end

-- Un escalier par étage, dans l'ordre. Ils ont les mêmes noms de pièces.
local ESCALIERS = { "tour", "escalier_2" }

-- Une zone par marche, posée dessus : c'est elle que remplit le brouillard.
local function lireMarches(nom: string): { Zone }
	local escalier = workspace:WaitForChild(nom)
	local zones: { Zone } = {}
	for numero = 1, Config.MarchesParEtage do
		local pente = escalier:FindFirstChild(string.format("Escalier_Pente_%02d", numero))
		if not (pente and pente:IsA("BasePart")) then
			error(`[Reperes] Marche {numero} introuvable dans workspace.{nom}`)
		end
		local hauteur = Config.HauteurBrouillard
		local profondeur = pente.Size.X * PROFONDEUR_MARCHE
		-- la pente invisible finit au bord de la marche ; +Z va vers le haut de l'escalier
		local decalage =
			CFrame.new(0, (pente.Size.Y + hauteur) / 2, (pente.Size.Z + profondeur) / 2)
		table.insert(zones, {
			cadre = pente.CFrame * decalage,
			taille = Vector3.new(pente.Size.X + 2, hauteur, profondeur),
		})
	end
	return zones
end

local function trouverPiece(cuisine: Instance, debut: string): BasePart?
	local exacte = cuisine:FindFirstChild(debut, true)
	if exacte and exacte:IsA("BasePart") then
		return exacte
	end
	for _, piece in cuisine:GetDescendants() do
		if piece:IsA("BasePart") and string.sub(piece.Name, 1, #debut) == debut then
			return piece
		end
	end
	return nil
end

local function lireCuisine(): { Vector3 }
	local cuisine = workspace:WaitForChild("cuisine_kebab")
	local positions: { Vector3 } = {}
	for numero, etape in Config.EtapesCuisine do
		local piece = trouverPiece(cuisine, etape.piece)
		if not piece then
			error(`[Reperes] Pièce introuvable dans cuisine_kebab : {etape.piece}`)
		end
		positions[numero] = piece.Position
	end
	return positions
end

function Reperes.preparer(): ({ Zone }, { Vector3 })
	local zones: { Zone } = {}
	for _, nom in ESCALIERS do
		for _, zone in lireMarches(nom) do
			table.insert(zones, zone)
		end
	end
	local positions = lireCuisine()

	local racine = Instance.new("Folder")
	racine.Name = "Reperes"
	racine:SetAttribute("NombreMarches", #zones)

	local marches = Instance.new("Folder")
	marches.Name = "Marches"
	for numero, zone in zones do
		publier(marches, numero, zone.cadre, zone.taille)
	end
	marches.Parent = racine

	local cuisine = Instance.new("Folder")
	cuisine.Name = "Cuisine"
	for numero, position in positions do
		publier(cuisine, numero, CFrame.new(position), Vector3.one)
	end
	cuisine.Parent = racine

	-- modèle du kebab, pour l'icône et l'apparition chez les joueurs
	local modele = trouverPiece(workspace:WaitForChild("cuisine_kebab"), "Cuisine_Kebab")
	if not modele then
		error("[Reperes] Pièce introuvable dans cuisine_kebab : Cuisine_Kebab")
	end
	local kebab = modele:Clone()
	kebab.Name = "Kebab"
	kebab.Anchored = true
	kebab.CanCollide = false
	kebab.CanQuery = false
	kebab.CanTouch = false
	kebab.Parent = racine

	racine.Parent = ReplicatedStorage
	return zones, positions
end

return Reperes
