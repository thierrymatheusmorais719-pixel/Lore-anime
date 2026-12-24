--!strict
-- Travel (ModuleScript) — ServerScriptService > Core > Travel
-- Leva um personagem de um lugar a outro com segurança: levanta do carro ou barco primeiro (senão ele iria junto).

local Travel = {}

function Travel.move(char: Model?, cf: CFrame): boolean
	if not char or not char.Parent then
		return false
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	if humanoid.SeatPart then
		humanoid.Sit = false
		local limit = os.clock() + 1
		while humanoid.SeatPart and os.clock() < limit do
			task.wait()
		end
		if humanoid.SeatPart or not char.Parent then
			return false
		end
	end
	char:PivotTo(cf)
	return true
end

return Travel
