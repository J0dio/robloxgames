--!strict
-- Tutoriel de l'étage 1 : montre au joueur la prochaine étape de son unique kebab.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Compagnon = require(script.Parent.Compagnon)
local Panneau = require(script.Parent.Panneau)
local SceneCuisine = require(script.Parent.SceneCuisine)

local Cuisine = {}

local DISTANCE_BOUTON = 12

function Cuisine.demarrer(reperes: Instance, cuisiner: RemoteEvent)
	local player = Players.LocalPlayer
	local positions = reperes:WaitForChild("Cuisine")
	local ancre: Part? = nil
	local enScene = false

	local function afficherEtape()
		if ancre then
			ancre:Destroy()
			ancre = nil
		end
		local numero = (player:GetAttribute("EtapesCuisine") :: number) + 1
		local etape = Config.EtapesCuisine[numero]
		if not etape then
			return
		end
		local repere = positions:WaitForChild(tostring(numero)) :: CFrameValue
		local nouvelle = Panneau.ancre("Etape_Cuisine", repere.Value.Position)
		local texte = Panneau.texte(nouvelle, 3, 300)
		texte.Text = etape.objectif .. "\n▼"
		texte.TextColor3 = Panneau.OR

		local bouton = Panneau.bouton(nouvelle, etape.action, etape.duree, DISTANCE_BOUTON)
		bouton.ObjectText = "Kebab"
		bouton.Triggered:Connect(function()
			if enScene then
				return
			end
			enScene = true
			SceneCuisine.jouer(function()
				cuisiner:FireServer()
			end, Compagnon.decouvrir)
			enScene = false
		end)
		nouvelle.Parent = workspace
		ancre = nouvelle
	end

	player:GetAttributeChangedSignal("EtapesCuisine"):Connect(afficherEtape)
	afficherEtape()
end

return Cuisine
