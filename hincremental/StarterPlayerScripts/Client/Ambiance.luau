--!strict
-- Une petite lumière neutre sur chaque joueur : il reste lisible dans l'ombre de la tour.
-- Le décor « Dark Fantasy » est directement dans la map (workspace.Decor_Sombre).

local Players = game:GetService("Players")

local Ambiance = {}

local function eclairer(personnage: Model)
	local racine = personnage:WaitForChild("HumanoidRootPart", 10)
	if not racine or racine:FindFirstChild("Lisibilite") then
		return
	end
	local lampe = Instance.new("PointLight")
	lampe.Name = "Lisibilite"
	lampe.Color = Color3.fromRGB(255, 226, 205)
	lampe.Brightness = 0.7
	lampe.Range = 9
	lampe.Parent = racine
end

function Ambiance.demarrer()
	local function suivre(player: Player)
		player.CharacterAdded:Connect(eclairer)
		if player.Character then
			task.spawn(eclairer, player.Character)
		end
	end
	Players.PlayerAdded:Connect(suivre)
	for _, player in Players:GetPlayers() do
		suivre(player)
	end
end

return Ambiance
