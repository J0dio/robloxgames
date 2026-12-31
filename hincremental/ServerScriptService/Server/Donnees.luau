--!strict
-- Chargement et sauvegarde de la progression.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

export type Progression = {
	essence: number,
	marches: number,
	etapes: number,
	niveaux: { [string]: number }, -- améliorations achetées
	porte: boolean, -- porte de l'étage 2 achetée
	brasier: boolean, -- Grand Feu découvert, scène vue
	braises: number,
	brule: number, -- toutes les pièces brûlées depuis le début
}

local Donnees = {}

local ESSAIS = 3
local actif = Config.SauvegarderDansStudio or not RunService:IsStudio()
-- Les tests dans Studio n'écrivent jamais dans les données des vrais joueurs.
-- Changer le numéro fait repartir tout le monde de zéro. Les anciennes données restent chez Roblox :
-- "Progression" contient celles d'avant le nouvel équilibrage du 31/12/2026.
local NOM = if RunService:IsStudio() then "Progression_Test" else "Progression_2"

local magasin: DataStore? = nil
if actif then
	local ok, resultat = pcall(function()
		return DataStoreService:GetDataStore(NOM)
	end)
	if ok then
		magasin = resultat
	else
		warn("[Donnees] DataStore indisponible :", resultat)
	end
end

local function cle(userId: number): string
	return "User_" .. userId
end

local function reessayer(action: () -> any): (boolean, any)
	local ok, resultat = false, nil :: any
	for essai = 1, ESSAIS do
		ok, resultat = pcall(action)
		if ok then
			return true, resultat
		end
		if essai < ESSAIS then
			task.wait(2 ^ essai)
		end
	end
	return false, resultat
end

local function nombre(valeur: any, maximum: number): number
	if type(valeur) ~= "number" or valeur ~= valeur then
		return 0
	end
	return math.clamp(valeur, 0, maximum)
end

-- Une amélioration absente ou abîmée repart à 0.
local function lireNiveaux(brut: any): { [string]: number }
	local niveaux: { [string]: number } = {}
	for _, liste in { Config.Ameliorations, Config.AmeliorationsBraises } do
		for _, amelioration in liste do
			local valeur = if type(brut) == "table" then brut[amelioration.cle] else nil
			niveaux[amelioration.cle] = math.floor(nombre(valeur, amelioration.maximum))
		end
	end
	return niveaux
end

-- Le second résultat dit si on a le droit de sauvegarder ensuite : après un
-- chargement raté, sauvegarder effacerait la vraie progression du joueur.
function Donnees.charger(userId: number, marchesMax: number): (Progression, boolean)
	local vide: Progression = {
		essence = 0,
		marches = 0,
		etapes = 0,
		niveaux = lireNiveaux(nil),
		porte = false,
		brasier = false,
		braises = 0,
		brule = 0,
	}
	local store = magasin
	if not store then
		return vide, false
	end
	local ok, brut = reessayer(function()
		return (store:GetAsync(cle(userId)))
	end)
	if not ok then
		warn("[Donnees] Chargement raté :", brut)
		return vide, false
	end
	if type(brut) ~= "table" then
		return vide, true
	end
	return {
		essence = nombre(brut.essence, 1e300),
		marches = math.floor(nombre(brut.marches, marchesMax)),
		etapes = math.floor(nombre(brut.etapes, #Config.EtapesCuisine)),
		niveaux = lireNiveaux(brut.niveaux),
		porte = brut.porte == true,
		brasier = brut.brasier == true,
		braises = math.round(nombre(brut.braises, 1e300)), -- les anciennes avaient des virgules
		brule = nombre(brut.brule, 1e300),
	},
		true
end

function Donnees.sauver(userId: number, progression: Progression): boolean
	local store = magasin
	if not store then
		return false
	end
	local copie = {
		version = 1,
		essence = progression.essence,
		marches = progression.marches,
		etapes = progression.etapes,
		niveaux = table.clone(progression.niveaux),
		porte = progression.porte,
		brasier = progression.brasier,
		braises = progression.braises,
		brule = progression.brule,
	}
	local ok, erreur = reessayer(function()
		store:UpdateAsync(cle(userId), function()
			return copie, { userId }
		end)
		return nil
	end)
	if not ok then
		warn("[Donnees] Sauvegarde ratée :", erreur)
	end
	return ok
end

return Donnees
