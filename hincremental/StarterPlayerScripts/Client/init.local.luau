--!strict
-- Client : affichage et boutons. Toutes les décisions sont prises par le serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ambiance = require(script.Ambiance)
local Ameliorations = require(script.Ameliorations)
local Boutique = require(script.Boutique)
local Brasier = require(script.Brasier)
local Brouillard = require(script.Brouillard)
local Compagnon = require(script.Compagnon)
local Cuisine = require(script.Cuisine)
local Hud = require(script.Hud)
local KebabPret = require(script.KebabPret)
local Menu = require(script.Menu)
local Porte = require(script.Porte)
local Recolte = require(script.Recolte)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local reperes = ReplicatedStorage:WaitForChild("Reperes")

-- à part : un souci de décor ne doit jamais bloquer le jeu
task.spawn(Ambiance.demarrer)

-- le solde n'est envoyé qu'à son joueur ; GainsKebab d'abord, il lance les éclats de magie
local solde = remotes:WaitForChild("Solde") :: RemoteEvent
solde.OnClientEvent:Connect(function(recolte: number, essence: number)
	player:SetAttribute("GainsKebab", recolte)
	player:SetAttribute("Essence", essence)
end)

-- le menu attend la progression du serveur, le chargement, puis le clic sur Jouer
local menuOk, ouvrirLeJeu = pcall(Menu.demarrer)
if not menuOk then
	warn("[Menu]", ouvrirLeJeu)
	ouvrirLeJeu = Menu.secours()
end

local annoncer = Hud.demarrer(reperes)
Recolte.demarrer(reperes, remotes:WaitForChild("Recolter") :: RemoteEvent)
Ameliorations.demarrer(reperes, remotes:WaitForChild("Ameliorer") :: RemoteEvent, annoncer)
Compagnon.demarrer(reperes, annoncer)
KebabPret.demarrer(reperes)
Cuisine.demarrer(reperes, remotes:WaitForChild("Cuisiner") :: RemoteEvent)
Brouillard.demarrer(reperes)
Porte.demarrer(reperes, remotes:WaitForChild("OuvrirPorte") :: RemoteEvent, annoncer)
Boutique.demarrer(annoncer)
Brasier.demarrer(remotes:WaitForChild("Bruler") :: RemoteEvent, annoncer)
ouvrirLeJeu()
