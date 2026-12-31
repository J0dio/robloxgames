--!strict
-- Affichage court des grands nombres : 1530 -> "1.53k".

local Nombres = {}

local SUFFIXES = { "", "k", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

function Nombres.court(valeur: number, decimales: boolean?): string
	if valeur < 100 and not decimales then
		-- arrondi vers le bas : 3.5 -> "3.5", 3 -> "3"
		return string.format("%g", math.floor(valeur * 10 + 1e-6) / 10)
	end
	if valeur < 1000 then
		return if decimales then string.format("%.1f", valeur) else tostring(math.floor(valeur))
	end
	local rang = math.min(math.floor(math.log10(valeur) / 3 + 1e-9), #SUFFIXES - 1)
	-- arrondi vers le bas : on n'affiche jamais plus que ce que le joueur possède
	local reduit = math.floor(valeur / 1000 ^ rang * 100) / 100
	return string.format("%.2f%s", reduit, SUFFIXES[rang + 1])
end

-- Pour les prix ronds : 20000000 -> "20M" au lieu de "20.00M".
function Nombres.prix(valeur: number): string
	return (string.gsub(Nombres.court(valeur), "%.00", ""))
end

return Nombres
