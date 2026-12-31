--!strict
-- Bencao (ModuleScript) — ServerScriptService > Combat > Bencao
-- Fortalecimentos por tempo que uma habilidade dá a quem usa (campo `Bencao` no PowerConfig): mais dano, menos dano recebido e, se tiver, um efeito de estado em cada golpe.
-- Só no SERVIDOR. Usar de novo renova o tempo; não soma. Acaba na derrota, na troca de poder e na saída do jogo.

local Players = game:GetService("Players")
local Bencao = {}
export type Regra = { Em: number, Tempo: number, Dano: number?, Guarda: number?, Status: string? } -- Dano 1.3 = +30%; Guarda 0.75 = leva 25% a menos
type Ativa = { till: number, rule: Regra }
local on: { [Player]: { [string]: Ativa } } = {}

function Bencao.give(player: Player, id: string, rule: Regra)
	local list = on[player] or {}
	on[player] = list
	list[id] = { till = os.clock() + rule.Tempo, rule = rule }
	player:SetAttribute("BencaoAte", math.max((player:GetAttribute("BencaoAte") or 0) :: number, workspace:GetServerTimeNow() + rule.Tempo))
end
function Bencao.clear(player: Player)
	if on[player] then
		on[player] = nil
		player:SetAttribute("BencaoAte", nil)
	end
end
local function each(player: Player, fn: (Regra) -> ())
	local list = on[player]
	if not list then
		return
	end
	local now = os.clock()
	for id, one in pairs(list) do
		if now < one.till then
			fn(one.rule)
		else
			list[id] = nil
		end
	end
end
function Bencao.power(player: Player): number
	local k = 1
	each(player, function(r)
		k *= r.Dano or 1
	end)
	return k
end
function Bencao.guard(player: Player): number
	local k = 1
	each(player, function(r)
		k *= r.Guarda or 1
	end)
	return k
end
function Bencao.status(player: Player): string?
	local found: string? = nil
	each(player, function(r)
		found = r.Status or found
	end)
	return found
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("EquippedPower"):Connect(function()
		Bencao.clear(player)
	end)
	player.CharacterAdded:Connect(function()
		Bencao.clear(player)
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do
	watch(player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	on[player] = nil
end)

return Bencao
