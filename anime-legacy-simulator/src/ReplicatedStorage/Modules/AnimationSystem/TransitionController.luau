--!strict
-- TransitionController (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > TransitionController
-- Passa de uma animação para outra sem salto: cada uma tem um peso, o da atual sobe até 1 e o das outras desce, sempre somando 1.

local Config = require(script.Parent:WaitForChild("AnimationConfig"))
local Transition = {}
export type Track = { weight: number, t: number }
export type Mixer = { tracks: { [string]: Track }, current: string }

function Transition.new(first: string): Mixer
	return { tracks = { [first] = { weight = 1, t = 0 } }, current = first }
end

function Transition.step(mixer: Mixer, node: string, dt: number)
	local tracks = mixer.tracks
	if mixer.current ~= node then
		mixer.current = node
		local again = tracks[node]
		if again then
			again.t = 0
		else
			tracks[node] = { weight = 0, t = 0 }
		end
	end
	local mine = tracks[node]
	local step = dt / (Config.Transicao[node] or 0.15)
	local before = 1 - mine.weight
	mine.weight = math.min(1, mine.weight + step)
	local left = 1 - mine.weight
	for name, track in pairs(tracks) do
		track.t += dt
		if track ~= mine then
			track.weight = if before > 1e-4 then track.weight * left / before else 0
			if track.weight < 0.002 then
				tracks[name] = nil
			end
		end
	end
end

return Transition
