--!strict
-- Quand le kebab est cuisiné : il surgit au-dessus de la planche et tourne.
-- La suite (il saute du comptoir et suit le joueur) est dans Compagnon.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)

local KebabPret = {}

local AGRANDISSEMENT = 1.5
local DUREE_POP = 0.6
local DUREE_VITRINE = 2.1 -- finit quand l'écran est noir

local function etincelles(parent: BasePart): ParticleEmitter
	local emetteur = Instance.new("ParticleEmitter")
	emetteur.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emetteur.Color = ColorSequence.new(Color3.fromRGB(255, 205, 90))
	emetteur.LightEmission = 0.6
	emetteur.Lifetime = NumberRange.new(0.6, 1.2)
	emetteur.Speed = NumberRange.new(6, 14)
	emetteur.SpreadAngle = Vector2.new(180, 180)
	emetteur.Drag = 3
	emetteur.Size = NumberSequence.new(0.7, 0)
	emetteur.Rate = 8
	emetteur.Parent = parent
	return emetteur
end

local function jouer(modele: BasePart, depart: Vector3)
	local kebab = modele:Clone()
	kebab.Name = "Kebab_Pret"
	kebab.CastShadow = false
	kebab.Size = modele.Size * 0.01
	kebab.CFrame = CFrame.new(depart)
	kebab.Parent = workspace
	local emetteur = etincelles(kebab)
	emetteur:Emit(45)

	local debut = os.clock()
	local haut = depart + Vector3.new(0, 1.4, 0)
	while true do
		local t = os.clock() - debut
		if t > DUREE_POP + DUREE_VITRINE then
			break
		end
		local position, taille
		if t < DUREE_POP then
			-- "pop" : dépasse un peu sa taille finale puis se stabilise
			local a = t / DUREE_POP
			local rebond = TweenService:GetValue(a, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			position = depart:Lerp(haut, rebond)
			taille = AGRANDISSEMENT * rebond
		else
			position = haut + Vector3.new(0, math.sin((t - DUREE_POP) * 3) * 0.25, 0)
			taille = AGRANDISSEMENT
		end
		kebab.Size = modele.Size * math.max(taille, 0.01)
		kebab.CFrame = CFrame.new(position) * CFrame.Angles(0, t * 2.5, 0)
		RunService.RenderStepped:Wait()
	end
	kebab:Destroy()
end

function KebabPret.demarrer(reperes: Instance)
	local player = Players.LocalPlayer
	local modele = reperes:WaitForChild("Kebab") :: BasePart
	local derniereEtape = tostring(#Config.EtapesCuisine)
	local repere = reperes:WaitForChild("Cuisine"):WaitForChild(derniereEtape) :: CFrameValue

	player:GetAttributeChangedSignal("EtapesCuisine"):Connect(function()
		if Config.kebabPret(player:GetAttribute("EtapesCuisine") :: number) then
			jouer(modele, repere.Value.Position)
		end
	end)
end

return KebabPret
