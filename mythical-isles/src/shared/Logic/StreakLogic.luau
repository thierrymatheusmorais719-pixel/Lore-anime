-- Regras puras da sequência de abates (servidor e testes). Estado: { count, last, best, bonusCoins }.
local Streak = require(script.Parent.Parent.Config.Streak)

local StreakLogic = {}

function StreakLogic.new()
	return { count = 0, last = -math.huge, best = 0, bonusCoins = 0 }
end

-- Índice e dados do patamar para `count` abates (0/nil antes do primeiro).
function StreakLogic.tier(count: number)
	local idx, info = 0, nil
	for i, t in ipairs(Streak.Tiers) do
		if count >= t.at then
			idx, info = i, t
		end
	end
	return idx, info
end

-- Janela (s) para o próximo abate com `count` abates.
function StreakLogic.window(count: number): number
	local _, info = StreakLogic.tier(count)
	return math.max(Streak.windowMin, info and info.window or Streak.window)
end

function StreakLogic.expired(st, now: number): boolean
	return st.count > 0 and now - st.last > StreakLogic.window(st.count)
end

-- Registra um abate em `now`. Devolve (multiplicador de moedas, multiplicador de XP, subiu de patamar?, sequência
-- anterior encerrada ou nil). O bônus vale para o abate que ATINGE o patamar.
function StreakLogic.kill(st, now: number)
	local ended = nil
	if StreakLogic.expired(st, now) then
		ended = { count = st.count, bonusCoins = st.bonusCoins }
		st.count, st.bonusCoins = 0, 0
	end
	local before = StreakLogic.tier(st.count)
	st.count += 1
	st.last = now
	st.best = math.max(st.best, st.count)
	local after, info = StreakLogic.tier(st.count)
	return info and info.coins or 1, info and info.xp or 1, after > before, ended
end

-- Encerra (por tempo) e devolve o resumo, ou nil se não havia sequência.
function StreakLogic.finish(st)
	if st.count <= 0 then
		return nil
	end
	local out = { count = st.count, bonusCoins = st.bonusCoins }
	st.count, st.bonusCoins, st.last = 0, 0, -math.huge
	return out
end

return StreakLogic
