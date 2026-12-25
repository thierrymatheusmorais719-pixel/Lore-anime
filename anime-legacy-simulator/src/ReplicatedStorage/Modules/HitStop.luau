--!strict
-- HitStop (ModuleScript) — ReplicatedStorage > Modules > HitStop
-- Pausa de impacto: por uma fração de segundo quem bate e quem apanha param no ar, o corpo atingido vibra e os efeitos desenhados
-- param junto. É só visual, em cada tela: o dano e o tempo do golpe continuam sendo do servidor.

local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local VfxFlip = require(script.Parent:WaitForChild("VfxFlip"))

local HitStop = {}
type Hold = { from: number, till: number, tremble: number }
local holds: { [Model]: Hold } = setmetatable({}, { __mode = "k" }) :: any
HitStop.Longest = 0.16

local function stopTracks(model: Model, time: number)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local held: { [AnimationTrack]: number } = {}
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		if track.Speed > 0.01 then
			held[track] = track.Speed
			track:AdjustSpeed(0)
		end
	end
	task.delay(time, function()
		for track, speed in pairs(held) do
			if track.Speed == 0 then
				track:AdjustSpeed(speed)
			end
		end
	end)
end

-- `tremble` = quanto o corpo vibra parado, em studs (só para quem apanha)
function HitStop.freeze(model: Model?, time: number, tremble: number?)
	if not model or not model.Parent or time <= 0 then
		return
	end
	local now = os.clock()
	local old = holds[model]
	local till = now + math.min(time, HitStop.Longest)
	if old and now < old.till then -- já está parado: só completa o que falta, senão uma chuva de golpes prenderia o corpo para sempre
		old.tremble = math.max(old.tremble, tremble or 0)
		if till - old.from > HitStop.Longest or till <= old.till then
			return
		end
		local more = till - old.till
		old.till = till
		HeroMoves.freeze(model, more, till)
		return
	end
	holds[model] = { from = now, till = till, tremble = tremble or 0 }
	HeroMoves.freeze(model, till - now, till)
	stopTracks(model, till - now)
end

-- pausa os dois e os efeitos desenhados
function HitStop.clash(attacker: Model?, victim: Model?, time: number)
	HitStop.freeze(attacker, time)
	HitStop.freeze(victim, time, 0.06 + time * 1.4)
	VfxFlip.hold(math.min(time, HitStop.Longest) * 0.6)
end

-- o instante em que o corpo parou, ou nil se ele está solto
function HitStop.since(model: Model): number?
	local h = holds[model]
	return if h and os.clock() < h.till then h.from else nil
end

-- vibração de quem está parado levando o golpe
function HitStop.tremble(model: Model): CFrame?
	local h = holds[model]
	local now = os.clock()
	if not h or now >= h.till or h.tremble <= 0 then
		return nil
	end
	local side = if math.floor((now - h.from) * 60) % 2 == 0 then 1 else -1
	return CFrame.new(side * h.tremble * (h.till - now) / math.max(0.01, h.till - h.from), 0, 0)
end

return HitStop
