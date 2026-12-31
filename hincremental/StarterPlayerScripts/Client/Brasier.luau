--!strict
-- Le Grand Feu de l'étage 2 : on y brûle ses pièces contre des Braises, sans attendre,
-- et on dépense les Braises sur le cadre bleu à côté. Le serveur calcule tout.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ameliorations = require(script.Parent.Ameliorations)
local CadreModele = require(script.Parent.CadreModele)
local Cinema = require(script.Parent.Cinema)
local Compagnon = require(script.Parent.Compagnon)
local Config = require(ReplicatedStorage.Shared.Config)
local Feu = require(script.Parent.Feu)
local Magie = require(script.Parent.Magie)
local Nombres = require(ReplicatedStorage.Shared.Nombres)
local Panneau = require(script.Parent.Panneau)
local Piece = require(script.Parent.Piece)
local SceneFeu = require(script.Parent.SceneFeu)

local Brasier = {}

local BLEU = Color3.fromRGB(45, 140, 255)
local RAYON_MARCHES = 13.5 -- bord des marches en pierre
-- place du cadre par rapport au feu, à droite en venant de la porte
local CADRE = Vector3.new(14, 0, -27)
local PIECES_JETEES = 14

local player = Players.LocalPlayer
local cadre: CadreModele.Cadre?

local function lire(nom: string): number
	return player:GetAttribute(nom) :: number
end

local function lireRacine(): BasePart?
	local personnage = player.Character
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	return if racine and racine:IsA("BasePart") then racine else nil
end

-- LE CADRE BLEU --------------------------------------------------------------
-- Renvoie la caméra qui le montre de face.
local function montrerCadre(): CFrame
	local pied = Feu.sol * CADRE
	local porte = (workspace:WaitForChild("porte_sombre") :: Model):GetPivot().Position
	-- tourné vers l'espace entre le feu et la porte
	local regard = Feu.sol.Position:Lerp(porte, 0.45)
	local centre = CFrame.lookAt(pied, Vector3.new(regard.X, pied.Y, regard.Z))
		* CFrame.new(0, CadreModele.HAUTEUR / 2 + CadreModele.SOUS_LE_CADRE, 0)
	if not cadre then
		local nouveau = CadreModele.creer(centre, BLEU)
		cadre = nouveau
		nouveau.modele.Parent = workspace
		Ameliorations.remplir(nouveau, {
			titre = "BRAISES",
			liste = Config.AmeliorationsBraises,
			attribut = "Braises",
			icone = Piece.braise,
			couleur = BLEU,
			fond = {
				Color3.fromRGB(16, 26, 52),
				Color3.fromRGB(6, 8, 20),
				Color3.fromRGB(24, 58, 130),
				Color3.fromRGB(8, 14, 40),
			},
		})
		nouveau.braises:Emit(60)
		Panneau.son("swordslash.wav", 0.35, 0.6)
	end
	return CFrame.lookAt(centre * Vector3.new(4, 1, -24), centre.Position)
end

-- L'ÉCHANGE ------------------------------------------------------------------
-- des pièces s'envolent du joueur jusque dans les flammes
local function jeter()
	local racine = lireRacine()
	if not racine then
		return
	end
	for numero = 1, PIECES_JETEES do
		task.delay(numero * 0.025, function()
			local piece = Panneau.ancre("Piece_Brulee", racine.Position)
			piece.Shape = Enum.PartType.Cylinder
			piece.Size = Vector3.new(0.12, 0.85, 0.85)
			piece.Material = Enum.Material.Neon
			piece.Color = Color3.fromRGB(150, 160, 180)
			piece.Transparency = 0
			piece.Parent = workspace
			local depart = racine.Position + Vector3.new(0, 1, 0)
			local ecart = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
			local arrivee = Feu.coeur + ecart * 7
			local bosse = 4 + math.random() * 5
			Cinema.animer(0.45, function(a)
				piece.CFrame = CFrame.new(
					depart:Lerp(arrivee, a)
						+ ecart * math.sin(a * math.pi) * 3
						+ Vector3.new(0, math.sin(a * math.pi) * bosse, 0)
				) * CFrame.Angles(a * 13, a * 9, 0)
			end)
			piece:Destroy()
			if numero % 3 == 0 then
				Panneau.son("electronicpingshort.wav", 0.14, 0.7 + numero * 0.04)
			end
		end)
	end
end

local function recevoir(gain: number)
	jeter()
	task.wait(0.5)
	Feu.sursaut(1.55)
	Panneau.son("impact_explosion_03.mp3", 0.3, 1.3)
	local racine = lireRacine()
	if racine then
		local message = `+{Nombres.court(gain)} Braises`
		Magie.nombre(racine.Position + Vector3.new(0, 3, 0), message, Magie.BLEU)
	end
	local etat = Compagnon.mien()
	if etat then
		etat.magie.eclat = 1
	end
end

local function preparerEchange(bruler: RemoteEvent)
	local ancre = Panneau.ancre("Bouton_Feu", Feu.sol * Vector3.new(0, 4, RAYON_MARCHES))
	ancre.Parent = workspace
	local bouton = Panneau.bouton(ancre, "Brûler", 0.35, 9)
	bouton.Triggered:Connect(function()
		bruler:FireServer()
	end)
	local dernieres = lire("Braises")
	player:GetAttributeChangedSignal("Braises"):Connect(function()
		local gain = lire("Braises") - dernieres
		dernieres = lire("Braises")
		if gain > 0 then
			recevoir(gain)
		end
	end)

	-- le bouton glisse autour du feu, du côté du joueur
	task.spawn(function()
		while true do
			task.wait(0.1)
			local racine = lireRacine()
			if not racine then
				continue
			end
			local vers = (racine.Position - Feu.sol.Position) * Vector3.new(1, 0, 1)
			local proche = vers.Magnitude < Config.DistanceBrasier + 4
				and math.abs(racine.Position.Y - Feu.sol.Position.Y) < 14
			bouton.Enabled = proche
			if not proche or vers.Magnitude < 0.5 then
				continue
			end
			ancre.Position = Feu.sol.Position + vers.Unit * 10 + Vector3.new(0, 5, 0)
			local pieces = lire("Essence")
			local gain = Config.braisesPour(pieces, lire("Brule"), lire("Niveau_Etincelles"))
			if gain >= 1 then
				bouton.ActionText = `Brûler {Nombres.court(math.floor(pieces))} pièces`
				bouton.ObjectText = `+{Nombres.court(gain)} Braises`
			else
				bouton.ActionText = "Brûler"
				local minimum = Config.minimumBrasier(lire("Brule"), lire("Niveau_Etincelles"))
				bouton.ObjectText = `Il faut {Nombres.court(minimum)} pièces`
			end
		end
	end)
end

function Brasier.demarrer(bruler: RemoteEvent, annoncer: (string) -> ())
	Feu.demarrer()
	if player:GetAttribute("Brasier") then
		montrerCadre() -- déjà découvert lors d'une partie précédente
		preparerEchange(bruler)
		return
	end
	player:GetAttributeChangedSignal("Brasier"):Once(function()
		SceneFeu.jouer(annoncer, montrerCadre)
		preparerEchange(bruler)
	end)
end

return Brasier
