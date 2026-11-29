-- Testes da sequência de abates (Frenesi).
local Shared = script.Parent.Parent
local Streak = require(Shared.Config.Streak)
local StreakLogic = require(Shared.Logic.StreakLogic)

return function(t)
	t.test("sequência: abates dentro da janela somam, patamar dá bônus", function()
		local st = StreakLogic.new()
		local now = 0
		local coins, xp, up
		for _ = 1, 4 do
			now += 1
			coins, xp, up = StreakLogic.kill(st, now)
			t.eq(coins, 1)
			t.ok(not up, "sem patamar antes de " .. Streak.Tiers[1].at)
		end
		now += 1
		coins, xp, up = StreakLogic.kill(st, now)
		t.eq(st.count, 5)
		t.eq(coins, Streak.Tiers[1].coins)
		t.eq(xp, Streak.Tiers[1].xp)
		t.ok(up, "subiu para o primeiro patamar")
		coins, xp, up = StreakLogic.kill(st, now + 1)
		t.ok(not up, "o 6º abate não repete a chamada")
		t.eq(coins, Streak.Tiers[1].coins)
	end)

	t.test("sequência: passar da janela encerra e devolve o resumo", function()
		local st = StreakLogic.new()
		for i = 1, 3 do
			StreakLogic.kill(st, i)
		end
		st.bonusCoins = 40
		t.ok(not StreakLogic.expired(st, 3 + Streak.window - 0.1), "ainda dentro da janela")
		t.ok(StreakLogic.expired(st, 3 + Streak.window + 0.1), "fora da janela")
		local _, _, _, ended = StreakLogic.kill(st, 3 + Streak.window + 1)
		t.ok(ended and ended.count == 3 and ended.bonusCoins == 40, "resumo da sequência anterior")
		t.eq(st.count, 1)
		t.eq(st.best, 3)
		local fin = StreakLogic.finish(st)
		t.ok(fin and fin.count == 1, "finish devolve a sequência atual")
		t.eq(StreakLogic.finish(st), nil)
	end)

	t.test("sequência: patamares em ordem, bônus crescem e a janela encurta até o mínimo", function()
		local prev = { at = 0, coins = 1, xp = 1, window = math.huge }
		for _, tier in ipairs(Streak.Tiers) do
			t.ok(tier.at > prev.at and tier.coins > prev.coins and tier.xp >= prev.xp, tier.label)
			t.ok(tier.window <= prev.window and tier.window >= Streak.windowMin, tier.label .. " janela")
			prev = tier
		end
		t.ok(StreakLogic.window(1000) >= Streak.windowMin, "janela mínima")
		t.ok(Streak.Tiers[#Streak.Tiers].coins <= 2, "bônus máximo de moedas limitado a 2x")
	end)
end
