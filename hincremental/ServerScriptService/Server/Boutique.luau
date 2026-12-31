--!strict
-- Gamepass : vérifie auprès de Roblox lesquels le joueur possède.
-- Le résultat est l'attribut « Pass_<clé> » du joueur ; les effets sont dans Config.avantages.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Boutique = {}

local ESSAIS = 3
local ignorer = RunService:IsStudio() and not Config.PassDansStudio

local function possede(player: Player, id: number): boolean
	for essai = 1, ESSAIS do
		local ok, resultat = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		end)
		if ok then
			return resultat
		end
		warn("[Boutique] Vérification ratée :", resultat)
		if essai < ESSAIS then
			task.wait(2 ^ essai)
		end
	end
	return false
end

-- quandChange est appelée chaque fois qu'un joueur obtient un gamepass.
function Boutique.demarrer(quandChange: (Player) -> ())
	local function donner(player: Player, pass: Config.Pass)
		player:SetAttribute("Pass_" .. pass.cle, true)
		quandChange(player)
	end

	local function verifier(player: Player)
		if ignorer then
			return
		end
		for _, pass in Config.Passes do
			if pass.id ~= 0 and possede(player, pass.id) then
				donner(player, pass)
			end
		end
	end

	-- acheté pendant la partie : l'effet est immédiat
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, id: number, achete: boolean)
			if not achete then
				return
			end
			for _, pass in Config.Passes do
				if pass.id ~= 0 and pass.id == id then
					donner(player, pass)
				end
			end
		end
	)
	Players.PlayerAdded:Connect(verifier)
	for _, player in Players:GetPlayers() do
		task.spawn(verifier, player)
	end
end

return Boutique
