--!strict
-- NumberFormat (ModuleScript) — ReplicatedStorage > Modules > NumberFormat
-- Formata números grandes para a HUD e o leaderstats: 1.5K, 2.3M, 7B, 1.2T, 4Qa, ...
-- Usado pelo servidor (DataManager) e pelo cliente (HUD).

local NumberFormat = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

-- 1234 -> "1.23K"; 999 -> "999"; -2500 -> "-2.5K"
function NumberFormat.short(n: number): string
	if n ~= n then
		return "0" -- NaN
	end
	if n == math.huge or n == -math.huge then
		return n > 0 and "∞" or "-∞"
	end
	local sign = n < 0 and "-" or ""
	local v = math.abs(n)
	if v < 1000 then
		return sign .. tostring(math.floor(v))
	end
	local index = math.min(math.floor(math.log10(v) / 3), #SUFFIXES - 1)
	local scaled = v / (1000 ^ index)
	-- log10 pode errar por pouco (1e15 dando 14,9999...): corrige para não mostrar "1000T"
	if scaled >= 1000 and index < #SUFFIXES - 1 then
		index += 1
		scaled /= 1000
	end
	-- arredonda para baixo (nunca mostra mais do que o jogador tem)
	local text
	if scaled >= 100 then
		text = string.format("%d", math.floor(scaled))
	elseif scaled >= 10 then
		text = string.format("%.1f", math.floor(scaled * 10) / 10)
	else
		text = string.format("%.2f", math.floor(scaled * 100) / 100)
	end
	-- tira zeros finais só da parte decimal ("2.50" -> "2.5", "3.00" -> "3"; "100" fica "100")
	if string.find(text, ".", 1, true) then
		text = (string.gsub(text, "0+$", ""))
		text = (string.gsub(text, "%.$", ""))
	end
	return sign .. text .. SUFFIXES[index + 1]
end

-- 1234567 -> "1,234,567"
function NumberFormat.commas(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	out = out:gsub("^,", "")
	return (n < 0 and "-" or "") .. out
end

return NumberFormat
