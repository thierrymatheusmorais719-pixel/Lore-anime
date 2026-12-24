--!strict
-- Blink (ModuleScript) — ReplicatedStorage > Modules > Blink
-- Piscar dos bichos. Cada um tem o seu ritmo: pisca em intervalos irregulares, às vezes duas vezes seguidas, fecha depressa e abre
-- devagar. Aperta os olhos quando faz força, arregala no susto e o tubarão fecha tudo na hora da mordida, para proteger o olho.
-- As pálpebras são peças da malha (LidL, LidR, LowL, LowR); `turn` da peça diz em volta de que eixo e quanto ela gira para fechar.

local Blink = {}

export type Eyes = {
	Next: number, -- segundos até a próxima piscada
	Clock: number, -- tempo dentro da piscada (-1 = de olho aberto)
	Again: boolean, -- pisca de novo logo em seguida
	Shut: number, -- 0 = aberto, 1 = fechado
	Mood: number, -- pálpebra de repouso: negativo = arregalado, positivo = apertado
	Slow: number, -- bicho grande pisca mais devagar e menos vezes
	Rng: Random,
}

local CLOSE, HOLD, OPEN = 0.075, 0.045, 0.19 -- segundos de cada parte da piscada num bicho pequeno
local TWICE = 0.18 -- chance de piscar duas vezes

local function wait(eyes: Eyes): number
	return eyes.Rng:NextNumber(2.2, 6.5) * (0.6 + 0.4 * eyes.Slow)
end

function Blink.new(slow: number): Eyes
	local rng = Random.new()
	local eyes: Eyes = { Next = 0, Clock = -1, Again = false, Shut = 0, Mood = 0, Slow = slow, Rng = rng }
	eyes.Next = rng:NextNumber(0.4, 4) -- num cardume ninguém pisca junto
	return eyes
end

-- mood: o quanto aperta (até 1) ou arregala (até -0.3); lock: fecha à força (mordida, morto)
function Blink.step(eyes: Eyes, dt: number, mood: number, lock: number)
	local close, hold, open = CLOSE * eyes.Slow, HOLD * eyes.Slow, OPEN * eyes.Slow
	if eyes.Clock < 0 then
		eyes.Next -= dt
		if eyes.Next <= 0 then
			eyes.Clock = 0
			eyes.Again = eyes.Rng:NextNumber() < TWICE
		end
	else
		eyes.Clock += dt
		if eyes.Clock >= close + hold + open then
			eyes.Clock = -1
			eyes.Next = if eyes.Again then 0.07 * eyes.Slow else wait(eyes)
		end
	end
	local t, lid = eyes.Clock, 0
	if t >= 0 then
		if t < close then
			local k = t / close
			lid = k * k * (3 - 2 * k)
		elseif t < close + hold then
			lid = 1
		else -- abre depressa no começo e assenta devagar
			local k = 1 - (t - close - hold) / open
			lid = k * k
		end
	end
	eyes.Mood += (math.clamp(mood, -0.3, 1) - eyes.Mood) * (1 - math.exp(-dt * 7))
	eyes.Shut = math.clamp(math.max(eyes.Mood + (1 - eyes.Mood) * lid, lock), -0.3, 1)
end

-- o giro da pálpebra neste instante. A de cima faz quase todo o caminho; a de baixo só encosta
function Blink.lid(eyes: Eyes, turn: Vector3): CFrame
	return CFrame.fromAxisAngle(turn.Unit, turn.Magnitude * eyes.Shut)
end

return Blink
