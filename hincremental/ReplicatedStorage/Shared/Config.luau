--!strict
-- Tous les réglages du jeu sont ici : change un nombre, relance le jeu, c'est tout.

local Config = {}

-- ESSENCE ------------------------------------------------------------------
Config.NomMonnaie = "Essence"
-- Numéro de l'image de la pièce sur Roblox (Images/piece_argent.png). 0 : pièce gravée en 3D.
Config.ImagePiece = 79237350839796
-- Essence gagnée par seconde une fois le kebab cuisiné.
Config.ProductionDeBase = 5
-- Chaque marche achetée augmente la production (0.1 = +10 %). Mets 0 pour désactiver.
Config.BonusParMarche = 0.1

-- MARCHES ------------------------------------------------------------------
-- Ces prix, ceux des améliorations et des Flammes sont réglés ensemble pour que l'étage 1 dure
-- environ 5 minutes et reste sous les 800K, et que l'étage 2 se compte en millions.
-- En changer un seul casse ce rythme.
Config.PrixPremiereMarche = 100
-- Chaque marche coûte 1.57 fois le prix de la précédente.
Config.MultiplicateurPrix = 1.57
Config.HauteurBrouillard = 14
-- La porte tout en haut, une fois toutes les marches payées.
Config.PrixPorte = 800_000

-- ÉTAGE 2 ------------------------------------------------------------------
Config.MarchesParEtage = 20
-- étages où l'on joue ; l'intérieur des suivants est rangé côté serveur, il ne coûte rien aux joueurs
Config.EtagesOuverts = 2
-- L'escalier est le même, seuls les prix changent : première marche, puis tant de fois plus cher.
Config.PrixPremiereMarche2 = 1_200_000
Config.MultiplicateurPrix2 = 1.4

-- GRAND FEU ----------------------------------------------------------------
-- Brûler ses pièces donne des Braises. 20K brûlés donnent 10 Braises, 2M en donnent 100.
-- Le calcul porte sur tout ce qui a été brûlé : en une fois ou en dix, ça rapporte pareil.
Config.PiecesParPalier = 20_000
Config.BraisesParPalier = 10
Config.DistanceBrasier = 18 -- studs depuis le centre du feu

-- ZONE DE RÉCOLTE ------------------------------------------------------------
-- Dans le cercle devant le cadre, on clique sur la pièce ou on la tranche avec la souris.
-- Un coup paie le temps écoulé depuis le coup précédent, au rythme du kebab : aller plus vite
-- que 2 coups par seconde donne des gains plus petits, mais le même total.
Config.SecondesParCoup = 0.5 -- temps payé au maximum par un coup
Config.GainClic = 1 -- autant que le kebab
Config.GainCoupe = 1.1 -- 10 % de plus que le kebab
Config.ZoneRayon = 5
Config.ZoneDistance = 10 -- studs entre le cadre et le centre du cercle

-- AMÉLIORATIONS -------------------------------------------------------------
-- Vendues sur le cadre au pied de l'escalier, une fois le kebab cuisiné.
export type Amelioration = {
	cle: string, -- ne pas changer : sert à la sauvegarde
	nom: string,
	maximum: number,
	prix: number, -- prix du premier niveau
	multiplicateur: number, -- chaque niveau coûte tant de fois le précédent
	parNiveau: number,
}

Config.Ameliorations = {
	-- +1 au multiplicateur par niveau : x2, x3, x4...
	{
		cle = "Gain",
		nom = "Pièces",
		maximum = 100,
		prix = 10,
		multiplicateur = 1.4,
		parNiveau = 1,
	},
	-- le temps entre deux gains est multiplié par 0.7 à chaque niveau (0.04 s au maximum)
	{
		cle = "Cadence",
		nom = "Cadence",
		maximum = 9,
		prix = 300,
		multiplicateur = 2,
		parNiveau = 0.7,
	},
	-- +1.5 en vitesse de marche
	{
		cle = "Vitesse",
		nom = "Vitesse",
		maximum = 10,
		prix = 50,
		multiplicateur = 2,
		parNiveau = 1.5,
	},
} :: { Amelioration }

-- Vendues en Braises devant le Grand Feu, à l'étage 2.
Config.AmeliorationsBraises = {
	-- pièces x1.4 par niveau : x1.4, x1.96, x2.74...
	{
		cle = "Flammes",
		nom = "Flammes",
		maximum = 25,
		prix = 10,
		multiplicateur = 1.65,
		parNiveau = 1.4,
	},
	-- +50 % de Braises par niveau
	{
		cle = "Etincelles",
		nom = "Étincelles",
		maximum = 20,
		prix = 15,
		multiplicateur = 2,
		parNiveau = 0.5,
	},
	-- le prix des marches de l'étage 2 est multiplié par 0.9 à chaque niveau
	{
		cle = "Rabais",
		nom = "Rabais",
		maximum = 5,
		prix = 20,
		multiplicateur = 2.5,
		parNiveau = 0.9,
	},
} :: { Amelioration }

Config.VitesseDeBase = 16
-- Place du cadre par rapport à la planche de la cuisine, et son orientation en degrés.
Config.CadreDecalage = Vector3.new(-7.3, -2.9, 42.9)
Config.CadreAngle = 45

-- BOUTIQUE -----------------------------------------------------------------
-- id : numéro du gamepass sur Roblox. 0 : affiché « Bientôt », pas encore en vente.
-- Le prix en Robux se règle sur Roblox ; la boutique l'affiche toute seule.
-- Roblox donne d'office ses gamepass au créateur du jeu. false : dans Studio, ils sont
-- ignorés pour tester comme un joueur normal. true : pour essayer leurs effets.
Config.PassDansStudio = false
export type Pass = {
	cle: string,
	nom: string,
	description: string,
	image: number, -- la même que sur Roblox (dossier Images/gamepass)
	id: number,
	pieces: number, -- multiplie les pièces gagnées
	cadence: number, -- multiplie le nombre de gains par seconde
	vitesse: number, -- s'ajoute à la vitesse de marche
}

Config.Passes = {
	{
		cle = "DoublePieces",
		nom = "Pièces x2",
		description = "Tous tes gains sont doublés, pour toujours.",
		image = 76553509077020,
		id = 2135333882,
		pieces = 2,
		cadence = 1,
		vitesse = 0,
	},
	{
		cle = "DoubleCadence",
		nom = "Cadence x2",
		description = "Ton kebab absorbe la magie deux fois plus vite.",
		image = 115405267626017,
		id = 2135232129,
		pieces = 1,
		cadence = 2,
		vitesse = 0,
	},
	{
		cle = "KebabDore",
		nom = "Kebab doré",
		description = "Ton compagnon devient en or et rapporte +50 %.",
		image = 93658787945487,
		id = 2135192232,
		pieces = 1.5,
		cadence = 1,
		vitesse = 0,
	},
	{
		cle = "Bottes",
		nom = "Bottes de feu",
		description = "Tu cours beaucoup plus vite : +10 en vitesse.",
		image = 95447310596408,
		id = 2135874289,
		pieces = 1,
		cadence = 1,
		vitesse = 10,
	},
} :: { Pass }

-- SAUVEGARDE ---------------------------------------------------------------
Config.SecondesEntreSauvegardes = 120
-- false : chaque test dans Studio repart de zéro. Le vrai jeu sauvegarde toujours.
Config.SauvegarderDansStudio = false

-- CUISINE ------------------------------------------------------------------
export type EtapeCuisine = {
	piece: string, -- début du nom de la pièce dans workspace.cuisine_kebab
	action: string,
	objectif: string,
	duree: number, -- secondes à maintenir la touche
}

-- Une seule étape : tout le reste se passe dans la scène en première personne.
Config.EtapesCuisine = {
	{
		piece = "Cuisine_Planche",
		action = "Cuisiner",
		objectif = "Cuisine ton kebab",
		duree = 0.5,
	},
} :: { EtapeCuisine }
-- CALCULS ------------------------------------------------------------------
-- Tous les prix et toutes les Braises sont arrondis à l'entier le plus proche.
-- rabais : niveau de l'amélioration « Rabais », il ne compte qu'à partir de l'étage 2.
function Config.prixMarche(numero: number, rabais: number): number
	if numero <= Config.MarchesParEtage then
		return math.round(Config.PrixPremiereMarche * Config.MultiplicateurPrix ^ (numero - 1))
	end
	local rang = numero - Config.MarchesParEtage - 1
	return math.round(
		Config.PrixPremiereMarche2
			* Config.MultiplicateurPrix2 ^ rang
			* Config.reductionMarches(rabais)
	)
end

function Config.kebabPret(etapesFaites: number): boolean
	return etapesFaites >= #Config.EtapesCuisine
end

-- Le second résultat est vrai si elle se paie en Braises.
function Config.amelioration(cle: string): (Amelioration?, boolean)
	for _, amelioration in Config.Ameliorations do
		if amelioration.cle == cle then
			return amelioration, false
		end
	end
	for _, amelioration in Config.AmeliorationsBraises do
		if amelioration.cle == cle then
			return amelioration, true
		end
	end
	return nil, false
end

function Config.prixAmelioration(amelioration: Amelioration, niveau: number): number
	return math.round(amelioration.prix * amelioration.multiplicateur ^ niveau)
end

-- Combien de niveaux on peut acheter d'un coup avec cette somme, et leur prix total.
function Config.achatMax(
	amelioration: Amelioration,
	niveau: number,
	essence: number
): (number, number)
	local nombre, total = 0, 0
	while niveau + nombre < amelioration.maximum do
		local prix = Config.prixAmelioration(amelioration, niveau + nombre)
		if total + prix > essence then
			break
		end
		total += prix
		nombre += 1
	end
	return nombre, total
end

-- centre du cercle, au sol, à partir de la planche de la cuisine
function Config.positionZone(planche: Vector3): Vector3
	return planche
		+ Config.CadreDecalage
		+ CFrame.Angles(0, math.rad(Config.CadreAngle), 0)
			* Vector3.new(0, 0, -Config.ZoneDistance)
end

local function bonus(cle: string, niveau: number): number
	local amelioration = Config.amelioration(cle)
	return if amelioration then amelioration.parNiveau * niveau else 0
end

function Config.multiplicateurGain(niveau: number): number
	return 1 + bonus("Gain", niveau)
end

-- secondes entre deux gains
function Config.intervalle(niveau: number): number
	local amelioration = Config.amelioration("Cadence")
	return if amelioration then amelioration.parNiveau ^ niveau else 1
end

function Config.vitesse(niveau: number): number
	return Config.VitesseDeBase + bonus("Vitesse", niveau)
end

function Config.multiplicateurFlammes(niveau: number): number
	local amelioration = Config.amelioration("Flammes")
	return if amelioration then amelioration.parNiveau ^ niveau else 1
end

function Config.multiplicateurBraises(niveau: number): number
	return 1 + bonus("Etincelles", niveau)
end

function Config.reductionMarches(niveau: number): number
	local amelioration = Config.amelioration("Rabais")
	return if amelioration then amelioration.parNiveau ^ niveau else 1
end

-- Braises gagnées en brûlant ces pièces, quand on en a déjà brûlé « brule ».
-- On arrondit le total et non chaque gain : brûler en petits morceaux ne rapporte pas plus.
function Config.braisesPour(pieces: number, brule: number, etincelles: number): number
	local parPalier = Config.BraisesParPalier * Config.multiplicateurBraises(etincelles)
	local avant = math.sqrt(brule / Config.PiecesParPalier) * parPalier
	local apres = math.sqrt((brule + pieces) / Config.PiecesParPalier) * parPalier
	return math.round(apres) - math.round(avant)
end

-- pièces à brûler pour gagner au moins une Braise
function Config.minimumBrasier(brule: number, etincelles: number): number
	local parPalier = Config.BraisesParPalier * Config.multiplicateurBraises(etincelles)
	local avant = math.sqrt(brule / Config.PiecesParPalier) * parPalier
	local vise = (math.round(avant) + 0.5) / parPalier
	return math.ceil(vise ^ 2 * Config.PiecesParPalier - brule)
end

-- Effet des gamepass du joueur : pièces, cadence, vitesse.
-- Les attributs « Pass_... » sont écrits par le serveur, un client ne peut pas les lui changer.
function Config.avantages(player: Player): (number, number, number)
	local pieces, cadence, vitesse = 1, 1, 0
	for _, pass in Config.Passes do
		if player:GetAttribute("Pass_" .. pass.cle) == true then
			pieces *= pass.pieces
			cadence *= pass.cadence
			vitesse += pass.vitesse
		end
	end
	return pieces, cadence, vitesse
end

-- Pièces d'un coup dans la zone de récolte. ecoule : secondes depuis le coup précédent.
function Config.gainRecolte(parSeconde: number, ecoule: number, tranche: boolean): number
	return parSeconde
		* math.clamp(ecoule, 0, Config.SecondesParCoup)
		* (if tranche then Config.GainCoupe else Config.GainClic)
end

-- pièces reçues à chaque gain, sans les gamepass
function Config.montant(
	etapesFaites: number,
	marches: number,
	niveauGain: number,
	niveauFlammes: number
): number
	if not Config.kebabPret(etapesFaites) then
		return 0
	end
	return Config.ProductionDeBase
		* (1 + Config.BonusParMarche) ^ marches
		* Config.multiplicateurGain(niveauGain)
		* Config.multiplicateurFlammes(niveauFlammes)
end

return Config
