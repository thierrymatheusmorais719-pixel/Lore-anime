--!strict
-- Sombra (ModuleScript) — ServerScriptService > World > Sombra
-- Tira a sombra das peças em que ninguém a vê: frisos e janelas coladas na parede, fileiras de telha, varetas finas e miudezas.
-- Cada peça com sombra é desenhada mais de uma vez pela placa de vídeo; casas, muros, troncos, copas e telhados continuam com a sombra deles.

local Sombra = {}
local SMALL, THIN = 4, 0.7 -- studs
-- peças encostadas em outra maior: a sombra delas cai dentro da sombra da parede, do telhado ou do chão
local FLUSH: { [string]: boolean } = {
	WindowLit = true, WindowBar = true, WindowFrame = true, WindowPaper = true, ShopFrame = true, ShopWindow = true, TileRow = true, RoadCurb = true,
	Crosswalk = true, LaneDash = true, PathStone = true, CliffVine = true, SignGlow = true, PierPlank = true,
}

function Sombra.keeps(p: BasePart): boolean
	if FLUSH[p.Name] or p.Transparency >= 1 then
		return false
	end
	local s = p.Size
	local long, short = math.max(s.X, s.Y, s.Z), math.min(s.X, s.Y, s.Z)
	local middle = s.X + s.Y + s.Z - long - short
	return long >= SMALL and middle >= THIN
end

-- devolve quantas peças perderam a sombra
function Sombra.trim(root: Instance): number
	local n = 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") and p.CastShadow and not Sombra.keeps(p) then
			p.CastShadow = false
			n += 1
		end
	end
	return n
end

return Sombra
