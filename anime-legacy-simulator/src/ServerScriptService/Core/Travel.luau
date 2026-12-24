--!strict
-- Travel (ModuleScript) — ServerScriptService > Core > Travel
-- Leva um personagem de um lugar a outro com segurança: levanta do carro ou barco primeiro (senão ele iria junto).

local Players = game:GetService("Players")
local Travel = {}

-- com StreamingEnabled, pede o lugar de destino antes de chegar (no máximo 3 s, para ninguém cair num chão que ainda não chegou)
local function ask(char: Model, spot: Vector3)
	local player = Players:GetPlayerFromCharacter(char)
	if player and workspace.StreamingEnabled then
		pcall(function()
			player:RequestStreamAroundAsync(spot, 3)
		end)
	end
end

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
	ask(char, cf.Position)
	if not char.Parent or humanoid.Health <= 0 then
		return false
	end
	char:PivotTo(cf)
	return true
end

return Travel
