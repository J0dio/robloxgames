--!strict
-- Les flammes du Grand Feu (workspace.brasier_bleu) : elles dansent, montent et s'éteignent.
-- Tout est joué chez le joueur, le modèle de la map n'est jamais modifié pour les autres.

local RunService = game:GetService("RunService")

local Panneau = require(script.Parent.Panneau)

local Feu = {}

local DISTANCE = 170 -- plus loin, les flammes ne bougent plus
local SOUS_LE_SOL = 6 -- depuis l'étage du dessous non plus, le plancher les cache
local HAUTEUR_VASQUE = 10.9 -- base des flammes, depuis le sol
local ETEINT = Color3.fromRGB(18, 22, 40)

type Flamme = { piece: BasePart, taille: Vector3, base: CFrame, opaque: number }

Feu.sol = CFrame.new() -- au sol, au centre
Feu.coeur = Vector3.zero -- au milieu des braises

local flammes: { Flamme } = {}
local lueurs: { { piece: BasePart, couleur: Color3 } } = {}
local lumieres: { { lumiere: Light, force: number } } = {}
local emetteurs: { { emetteur: ParticleEmitter, debit: number } } = {}
local force, cible, vitesse = 1, 1, 3
local derniereLueur = -1

local function dessiner(dt: number)
	force += (cible - force) * (1 - math.exp(-vitesse * dt))
	local oeil = workspace.CurrentCamera.CFrame.Position
	if oeil.Y < Feu.sol.Y - SOUS_LE_SOL or (oeil - Feu.coeur).Magnitude > DISTANCE then
		return
	end
	local t = os.clock()
	for numero, flamme in flammes do
		-- chaque couche ondule à son rythme
		local vague = math.sin(t * (4.1 + numero * 1.7)) * 0.06
			+ math.sin(t * (9.3 - numero * 1.3)) * 0.035
		local largeur = math.clamp(0.3 + 0.7 * force, 0.05, 1.25) * (1 - vague * 0.4)
		local hauteur = math.clamp(force, 0.02, 2.2) * (1 + vague)
		local taille = flamme.taille * Vector3.new(largeur, hauteur, largeur)
		flamme.piece.Size = taille
		flamme.piece.CFrame = flamme.base
			* CFrame.new(0, taille.Y / 2, 0)
			* CFrame.Angles(0, math.sin(t * 0.9 + numero * 2) * 0.25, 0)
		flamme.piece.Transparency = if force < 0.12 then 1 else flamme.opaque
	end
	for _, element in emetteurs do
		element.emetteur.Rate = element.debit * force
	end
	local scintille = 1 + math.sin(t * 11) * 0.05 + math.sin(t * 17.3) * 0.04
	for _, element in lumieres do
		element.lumiere.Brightness = element.force * math.min(force, 1.8) * scintille
	end
	local lueur = math.clamp(force * 1.5, 0.08, 1)
	if math.abs(lueur - derniereLueur) > 0.02 then
		derniereLueur = lueur
		for _, element in lueurs do
			element.piece.Color = ETEINT:Lerp(element.couleur, lueur)
		end
	end
end

-- 1 : normal, 0 : éteint, 2 : colonne de feu. rapidite : plus grand, plus vite.
function Feu.regler(valeur: number, rapidite: number)
	cible = valeur
	vitesse = rapidite
end

-- Les flammes bondissent, puis reviennent à la normale.
function Feu.sursaut(valeur: number)
	force = math.max(force, valeur)
	cible = 1
	vitesse = 2.2
	for _, element in emetteurs do
		element.emetteur:Emit(math.floor(element.debit * 0.8))
	end
end

function Feu.demarrer()
	local modele = workspace:WaitForChild("brasier_bleu") :: Model
	Feu.sol = modele:GetPivot()
	Feu.coeur = Feu.sol * Vector3.new(0, HAUTEUR_VASQUE + 1, 0)
	modele:WaitForChild("Flamme_3")
	for _, element in modele:GetDescendants() do
		if element:IsA("BasePart") then
			if string.sub(element.Name, 1, 7) == "Flamme_" then
				table.insert(flammes, {
					piece = element,
					taille = element.Size,
					base = CFrame.new(Feu.sol * Vector3.new(0, HAUTEUR_VASQUE, 0))
						* element.CFrame.Rotation,
					opaque = element.Transparency,
				})
			elseif element.Name == "Vasque_Lueur" or element.Name == "Braise_Chaude" then
				table.insert(lueurs, { piece = element, couleur = element.Color })
			end
		elseif element:IsA("PointLight") then
			table.insert(lumieres, { lumiere = element, force = element.Brightness })
		elseif element:IsA("ParticleEmitter") then
			table.insert(emetteurs, { emetteur = element, debit = element.Rate })
		end
	end
	RunService.RenderStepped:Connect(dessiner)
end

-- Une étincelle bleue qui monte seule au-dessus des braises.
function Feu.etincelle(hauteur: number, duree: number)
	local grain = Panneau.ancre("Etincelle", Feu.coeur)
	grain.Shape = Enum.PartType.Ball
	grain.Size = Vector3.one * 0.45
	grain.Material = Enum.Material.Neon
	grain.Color = Color3.fromRGB(150, 220, 255)
	grain.Transparency = 0
	local lumiere = Instance.new("PointLight")
	lumiere.Color = Color3.fromRGB(80, 150, 255)
	lumiere.Range = 18
	lumiere.Brightness = 2.5
	lumiere.Parent = grain
	grain.Parent = workspace
	local debut = os.clock()
	local lien: RBXScriptConnection
	lien = RunService.RenderStepped:Connect(function()
		local a = (os.clock() - debut) / duree
		if a >= 1 then
			lien:Disconnect()
			grain:Destroy()
			return
		end
		grain.Position = Feu.coeur
			+ Vector3.new(math.sin(a * 9) * 0.7, hauteur * a, math.cos(a * 7) * 0.7)
		grain.Transparency = math.max(a * 4 - 3, 0)
		lumiere.Brightness = 2.5 * (1 - a)
	end)
end

return Feu
