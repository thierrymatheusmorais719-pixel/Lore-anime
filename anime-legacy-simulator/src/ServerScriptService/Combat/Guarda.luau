--!strict
-- Guarda (ModuleScript) — ServerScriptService > Combat > Guarda
-- Quem está de guarda não leva o golpe: Espelho de Guerra (devolve uma onda) e Dreno de Ki (vira energia).
-- Todo dano e empurrão em jogador passa por Guarda.block antes: mar, boss e PvP. Só no SERVIDOR.

local Players = game:GetService("Players")
local Guarda = {}
export type Guard = { finish: number, struck: () -> () }
local guards: { [Player]: Guard } = {}

-- `struck` roda a cada golpe segurado
function Guarda.raise(player: Player, time: number, struck: () -> ()): Guard
	local guard = { finish = os.clock() + time, struck = struck }
	guards[player] = guard
	player:SetAttribute("ShieldUntil", workspace:GetServerTimeNow() + time) -- o cliente usa para não aplicar o empurrão do boss
	return guard
end

-- Um golpe chegou em `player`. Devolve true se a guarda segurou (quem chamou não aplica o dano).
function Guarda.block(player: Player): boolean
	local guard = guards[player]
	if not guard or os.clock() >= guard.finish then
		return false
	end
	guard.struck()
	return true
end

function Guarda.drop(player: Player)
	guards[player] = nil
	if player.Parent then
		player:SetAttribute("ShieldUntil", 0)
	end
end
Players.PlayerRemoving:Connect(Guarda.drop)

return Guarda
