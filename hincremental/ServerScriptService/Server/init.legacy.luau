--!strict
-- Serveur : lui seul donne l'essence, valide la cuisine et vend les marches.
-- Les clients ne font que demander ; ils n'envoient jamais de prix ni de montant.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Boutique = require(script.Boutique)
local Donnees = require(script.Donnees)
local Reperes = require(script.Reperes)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local cuisiner = Remotes:WaitForChild("Cuisiner") :: RemoteEvent
local ameliorer = Remotes:WaitForChild("Ameliorer") :: RemoteEvent

local ouvrir = Remotes:WaitForChild("OuvrirPorte") :: RemoteEvent
local recolter = Remotes:WaitForChild("Recolter") :: RemoteEvent
local bruler = Remotes:WaitForChild("Bruler") :: RemoteEvent
local solde = Remotes:WaitForChild("Solde") :: RemoteEvent

local INTERVALLE = 0.1
local DISTANCE_CUISINE = 20
local DISTANCE_CADRE = 60
local DISTANCE_PORTE = 25
local DISTANCE_MARCHE = 2.5 -- studs devant la marche
local MARCHES_D_AVANCE = 3 -- un joueur rapide peut franchir plusieurs marches entre deux contrôles
local CONTROLES_AVANT_RENVOI = 5 -- dans le brouillard sans avoir payé

type Profil = {
	progression: Donnees.Progression,
	sauvegardable: boolean,
	debutEtape: number,
	attente: number, -- secondes écoulées depuis le dernier gain
	recolte: number, -- tout ce que le kebab a rapporté depuis l'arrivée
	derniereSauvegarde: number,
	dernierCoup: number, -- dans la zone de récolte
	aEnvoyer: boolean, -- le solde a changé depuis le dernier envoi
	intrusions: number, -- contrôles de suite passés sur une marche non payée
}

-- De l'extérieur, on ne voit que les murs et les vitraux des étages fermés.
for _, etage in workspace:WaitForChild("etages"):GetChildren() do
	local numero = etage:GetAttribute("Etage")
	local interieur = etage:FindFirstChild("Interieur")
	if interieur and type(numero) == "number" and numero > Config.EtagesOuverts then
		interieur.Name = `Interieur_{numero}`
		interieur.Parent = ServerStorage
	end
end

local zones, positionsCuisine = Reperes.preparer()
local nombreMarches = #zones

local profils: { [Player]: Profil } = {}
local sauvegardesEnCours = 0

-- pièces à chaque gain et secondes entre deux gains, gamepass compris
local function gains(player: Player, profil: Profil): (number, number)
	local p = profil.progression
	local pieces, cadence = Config.avantages(player)
	return Config.montant(p.etapes, p.marches, p.niveaux.Gain, p.niveaux.Flammes) * pieces,
		Config.intervalle(p.niveaux.Cadence) / cadence
end

-- Le solde change jusqu'à 10 fois par seconde : il part seulement chez son joueur, qui l'écrit dans
-- ses attributs. Un attribut écrit ici serait envoyé à tous les joueurs du serveur.
local function envoyerSolde(player: Player, profil: Profil)
	profil.aEnvoyer = false
	solde:FireClient(player, profil.recolte, profil.progression.essence)
end

local function publier(player: Player, profil: Profil)
	local p = profil.progression
	local montant, intervalle = gains(player, profil)
	envoyerSolde(player, profil)
	player:SetAttribute("ParSeconde", montant / intervalle)
	for cle, niveau in p.niveaux do
		player:SetAttribute("Niveau_" .. cle, niveau)
	end
	player:SetAttribute("Marches", p.marches)
	player:SetAttribute("EtapesCuisine", p.etapes)
	player:SetAttribute("PorteOuverte", p.porte)
	player:SetAttribute("Brule", p.brule)
	player:SetAttribute("Braises", p.braises)
	player:SetAttribute("Brasier", p.brasier)
end

local function positionDe(player: Player): Vector3?
	local personnage = player.Character
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	if racine and racine:IsA("BasePart") then
		return racine.Position
	end
	return nil
end

local function reglerVitesse(player: Player, profil: Profil)
	local personnage = player.Character
	local humain = personnage and personnage:FindFirstChildOfClass("Humanoid")
	if humain then
		local _, _, vitesse = Config.avantages(player)
		humain.WalkSpeed = Config.vitesse(profil.progression.niveaux.Vitesse) + vitesse
	end
end

local function sauver(player: Player, profil: Profil)
	profil.derniereSauvegarde = os.clock()
	if not profil.sauvegardable then
		return
	end
	sauvegardesEnCours += 1
	Donnees.sauver(player.UserId, profil.progression)
	sauvegardesEnCours -= 1
end

local function arrivee(player: Player)
	local progression, sauvegardable = Donnees.charger(player.UserId, nombreMarches)
	if player.Parent ~= Players then
		return -- parti pendant le chargement
	end
	local maintenant = os.clock()
	local profil: Profil = {
		progression = progression,
		sauvegardable = sauvegardable,
		debutEtape = maintenant,
		attente = 0,
		recolte = 0,
		derniereSauvegarde = maintenant,
		dernierCoup = maintenant,
		aEnvoyer = false,
		intrusions = 0,
	}
	profils[player] = profil
	-- écrits une seule fois : ensuite, c'est envoyerSolde
	player:SetAttribute("GainsKebab", 0)
	player:SetAttribute("Essence", progression.essence)
	publier(player, profil)
	player:SetAttribute("Pret", true)
	reglerVitesse(player, profil)
	player.CharacterAdded:Connect(function(personnage)
		personnage:WaitForChild("Humanoid", 10)
		reglerVitesse(player, profil)
	end)
end

local function depart(player: Player)
	local profil = profils[player]
	profils[player] = nil
	if profil then
		sauver(player, profil)
	end
end

cuisiner.OnServerEvent:Connect(function(player: Player)
	local profil = profils[player]
	local position = positionDe(player)
	if not profil or not position then
		return
	end
	local p = profil.progression
	local numero = p.etapes + 1
	local etape = Config.EtapesCuisine[numero]
	if not etape or (position - positionsCuisine[numero]).Magnitude > DISTANCE_CUISINE then
		return
	end
	local maintenant = os.clock()
	if maintenant - profil.debutEtape < etape.duree * 0.8 then
		return
	end
	profil.debutEtape = maintenant
	p.etapes = numero
	publier(player, profil)
end)

local positionCadre = positionsCuisine[1] + Config.CadreDecalage
local porte = workspace:WaitForChild("porte_sombre") :: Model
local positionFeu = (workspace:WaitForChild("brasier_bleu") :: Model):GetPivot().Position

-- maximum vrai : achète d'un coup tous les niveaux que le joueur peut payer.
ameliorer.OnServerEvent:Connect(function(player: Player, cle: unknown, maximum: unknown)
	local profil = profils[player]
	local position = positionDe(player)
	if not profil or not position or type(cle) ~= "string" then
		return
	end
	local p = profil.progression
	local amelioration, enBraises = Config.amelioration(cle)
	local vendeur = if enBraises then positionFeu else positionCadre
	if
		not amelioration
		or not Config.kebabPret(p.etapes)
		or (enBraises and not p.brasier)
		or (position - vendeur).Magnitude > DISTANCE_CADRE
	then
		return
	end
	local niveau = p.niveaux[cle]
	local bourse = if enBraises then p.braises else p.essence
	local nombre, prix = Config.achatMax(amelioration, niveau, bourse)
	if nombre == 0 then
		return
	end
	if maximum ~= true then
		nombre, prix = 1, Config.prixAmelioration(amelioration, niveau)
	end
	if enBraises then
		p.braises -= prix
	else
		p.essence -= prix
	end
	p.niveaux[cle] = niveau + nombre
	publier(player, profil)
	reglerVitesse(player, profil)
end)

-- Le joueur est-il sur cette marche, ou juste devant ?
local function arriveSur(numero: number, position: Vector3): boolean
	local zone = zones[numero]
	local ecart = zone.cadre:PointToObjectSpace(position)
	local moitie = zone.taille / 2
	return math.abs(ecart.X) <= moitie.X - 1.5
		and math.abs(ecart.Y) <= moitie.Y
		and ecart.Z >= -moitie.Z - DISTANCE_MARCHE
		and ecart.Z <= moitie.Z
end

-- Une marche se débloque toute seule quand le joueur arrive devant avec assez d'essence.
-- S'il court vite, les marches qu'il vient de franchir sont payées avec.
local function essayerAchat(player: Player, profil: Profil)
	local p = profil.progression
	local position = positionDe(player)
	if not position or not Config.kebabPret(p.etapes) then
		return
	end
	local fin = if p.porte then nombreMarches else math.min(nombreMarches, Config.MarchesParEtage)
	local atteinte = 0
	for numero = p.marches + 1, math.min(p.marches + MARCHES_D_AVANCE, fin) do
		if arriveSur(numero, position) then
			atteinte = numero
		end
	end
	local avant = p.marches
	while p.marches < atteinte do
		local prix = Config.prixMarche(p.marches + 1, p.niveaux.Rabais)
		if p.essence < prix then
			break
		end
		p.essence -= prix
		p.marches += 1
	end
	if p.marches > avant then
		publier(player, profil)
	end
end

-- Le brouillard ne bloque que chez le joueur. Si un tricheur le retire,
-- le serveur le voit sur une marche non payée et le renvoie au départ.
local function surveillerMarches(player: Player, profil: Profil)
	local position = positionDe(player)
	if not position then
		return
	end
	for numero = profil.progression.marches + 1, nombreMarches do
		local zone = zones[numero]
		local ecart = zone.cadre:PointToObjectSpace(position)
		local moitie = zone.taille / 2
		if
			math.abs(ecart.X) < moitie.X - 2
			and math.abs(ecart.Y) < moitie.Y
			and math.abs(ecart.Z) < moitie.Z - 2
		then
			profil.intrusions += 1
			if profil.intrusions < CONTROLES_AVANT_RENVOI then
				return
			end
			profil.intrusions = 0
			local pointDepart = workspace:FindFirstChildWhichIsA("SpawnLocation")
			local personnage = player.Character
			if pointDepart and personnage then
				personnage:PivotTo(pointDepart.CFrame + Vector3.new(0, 4, 0))
			end
			return
		end
	end
	profil.intrusions = 0
end

-- La porte s'achète à la main. Comme le brouillard, chaque joueur a la sienne :
-- elle s'ouvre chez celui qui a payé, et reste ouverte à ses prochaines visites.
ouvrir.OnServerEvent:Connect(function(player: Player)
	local profil = profils[player]
	local position = positionDe(player)
	if not profil or not position then
		return
	end
	local p = profil.progression
	if
		p.porte
		or p.marches < Config.MarchesParEtage
		or p.essence < Config.PrixPorte
		or (position - porte:GetPivot().Position).Magnitude > DISTANCE_PORTE
	then
		return
	end
	p.essence -= Config.PrixPorte
	p.porte = true
	publier(player, profil)
end)

-- Le Grand Feu se découvre en passant la porte : la scène ne se joue qu'une fois.
local function decouvrirFeu(player: Player, profil: Profil)
	local p = profil.progression
	local position = positionDe(player)
	if p.brasier or not p.porte or not position then
		return
	end
	local base = porte:GetPivot()
	local passe = base:PointToObjectSpace(position)
	-- la salle est du côté -Z de la porte
	if passe.Z < -7 and passe.Y > -2 and passe.Y < 20 then
		p.brasier = true
		publier(player, profil)
	end
end

-- Toutes les pièces partent au feu, et rien d'autre : marches et améliorations restent.
bruler.OnServerEvent:Connect(function(player: Player)
	local profil = profils[player]
	local position = positionDe(player)
	if not profil or not position then
		return
	end
	local p = profil.progression
	if not p.brasier or (position - positionFeu).Magnitude > Config.DistanceBrasier + 8 then
		return
	end
	local gain = Config.braisesPour(p.essence, p.brule, p.niveaux.Etincelles)
	if gain < 1 then
		return
	end
	p.brule += p.essence
	p.essence = 0
	p.braises += gain
	publier(player, profil)
end)

-- Un clic sur la pièce, ou une découpe, dans le cercle. Chaque coup paie le temps écoulé
-- depuis le précédent : aller très vite, ou tricher, ne rapporte pas plus.
local positionZone = Config.positionZone(positionsCuisine[1])
recolter.OnServerEvent:Connect(function(player: Player, tranche: unknown)
	local profil = profils[player]
	local position = positionDe(player)
	if not profil or not position then
		return
	end
	if (position - positionZone).Magnitude > Config.ZoneRayon + 6 then
		return
	end
	local maintenant = os.clock()
	local ecoule = maintenant - profil.dernierCoup
	profil.dernierCoup = maintenant
	local montant, intervalle = gains(player, profil)
	profil.progression.essence += Config.gainRecolte(montant / intervalle, ecoule, tranche == true)
	profil.aEnvoyer = true
end)

Boutique.demarrer(function(player: Player)
	local profil = profils[player]
	if profil then
		publier(player, profil)
		reglerVitesse(player, profil)
	end
end)

Players.PlayerAdded:Connect(arrivee)
Players.PlayerRemoving:Connect(depart)
for _, player in Players:GetPlayers() do
	task.spawn(arrivee, player)
end

game:BindToClose(function()
	for player in table.clone(profils) do
		task.spawn(depart, player)
	end
	while sauvegardesEnCours > 0 do
		task.wait()
	end
end)

local dernier = os.clock()
while true do
	task.wait(INTERVALLE)
	local maintenant = os.clock()
	local ecoule = maintenant - dernier
	dernier = maintenant
	for player, profil in profils do
		local p = profil.progression
		local montant, intervalle = gains(player, profil)
		if montant > 0 then
			profil.attente += ecoule
			local coups = math.floor(profil.attente / intervalle)
			if coups > 0 then
				profil.attente -= coups * intervalle
				p.essence += montant * coups
				profil.recolte += montant * coups
				profil.aEnvoyer = true
			end
		end
		essayerAchat(player, profil)
		if profil.aEnvoyer then
			envoyerSolde(player, profil)
		end
		surveillerMarches(player, profil)
		decouvrirFeu(player, profil)
		if maintenant - profil.derniereSauvegarde > Config.SecondesEntreSauvegardes then
			task.spawn(sauver, player, profil)
		end
	end
end
