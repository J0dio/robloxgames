--!strict
-- Mode cinématique commun à toutes les scènes : l'interface disparaît, deux bandes noires
-- arrivent, et la caméra peut zoomer. Les appels s'emboîtent : l'interface ne revient
-- qu'au dernier Cinema.fin(), même quand une scène en enchaîne une autre.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Cinema = {}

local HAUTEUR_BANDE = 0.11
local MENUS = {
	Enum.CoreGuiType.PlayerList,
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.Chat,
	Enum.CoreGuiType.EmotesMenu,
	Enum.CoreGuiType.Health,
}

local enCours = 0
local remettre: { () -> () } = {}
local bandes: { Frame } = {}

local function creerBandes()
	local ecran = Instance.new("ScreenGui")
	ecran.Name = "Cinema"
	ecran.ScreenInsets = Enum.ScreenInsets.None
	ecran.ResetOnSpawn = false
	ecran.DisplayOrder = 15
	for _, y in { 0, 1 } do
		local bande = Instance.new("Frame")
		bande.AnchorPoint = Vector2.new(0, y)
		bande.Position = UDim2.fromScale(0, y)
		bande.Size = UDim2.fromScale(1, 0)
		bande.BackgroundColor3 = Color3.new()
		bande.BorderSizePixel = 0
		bande.Parent = ecran
		table.insert(bandes, bande)
	end
	ecran.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function bouger(hauteur: number, duree: number)
	for _, bande in bandes do
		TweenService:Create(
			bande,
			TweenInfo.new(duree, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(1, hauteur) }
		):Play()
	end
end

-- Zoom : plus le nombre est petit, plus on est près (70 est la vue normale).
function Cinema.zoom(champ: number, duree: number)
	TweenService:Create(
		workspace.CurrentCamera,
		TweenInfo.new(duree, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ FieldOfView = champ }
	):Play()
end

-- Appelle etape à chaque image, avec un nombre qui va de 0 à 1. Attend la fin.
function Cinema.animer(duree: number, etape: (number) -> ())
	local debut = os.clock()
	while true do
		local a = math.min((os.clock() - debut) / duree, 1)
		etape(a)
		if a >= 1 then
			return
		end
		RunService.RenderStepped:Wait()
	end
end

-- Départ et arrivée en douceur, pour les mouvements de caméra.
function Cinema.doux(a: number): number
	return TweenService:GetValue(a, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

function Cinema.enCours(): boolean
	return enCours > 0
end

function Cinema.debut()
	enCours += 1
	if enCours > 1 then
		return
	end
	if #bandes == 0 then
		creerBandes()
	end
	bouger(HAUTEUR_BANDE, 0.6)

	-- compteurs, objectifs et prix flottants
	for _, gui in Players.LocalPlayer:WaitForChild("PlayerGui"):GetChildren() do
		local cachable = gui.Name == "Hud" or gui:IsA("BillboardGui")
		if cachable and gui:IsA("LayerCollector") and gui.Enabled then
			gui.Enabled = false
			table.insert(remettre, function()
				gui.Enabled = true
			end)
		end
	end
	-- menus de Roblox
	for _, menu in MENUS do
		if StarterGui:GetCoreGuiEnabled(menu) then
			StarterGui:SetCoreGuiEnabled(menu, false)
			table.insert(remettre, function()
				StarterGui:SetCoreGuiEnabled(menu, true)
			end)
		end
	end
	local tactile = GuiService.TouchControlsEnabled
	GuiService.TouchControlsEnabled = false
	ProximityPromptService.Enabled = false
	local champ = workspace.CurrentCamera.FieldOfView
	table.insert(remettre, function()
		GuiService.TouchControlsEnabled = tactile
		ProximityPromptService.Enabled = true
		Cinema.zoom(champ, 0.5)
	end)
end

function Cinema.fin()
	enCours -= 1
	if enCours > 0 then
		return
	end
	bouger(0, 0.5)
	for _, action in remettre do
		action()
	end
	table.clear(remettre)
end

-- Cache un personnage ou un objet pour qu'il ne passe pas devant la caméra.
function Cinema.cacher(objet: Instance, oui: boolean)
	for _, element in objet:GetDescendants() do
		if element:IsA("BasePart") or element:IsA("Decal") then
			element.LocalTransparencyModifier = if oui then 1 else 0
		end
	end
end

return Cinema
