--!strict
-- Linha (ModuleScript) — ServerScriptService > Combat > Linha
-- "Dá para acertar daqui?": nenhum golpe atravessa parede, casa ou morro. Usado pela luta, pelas habilidades e pelo PvP. Só o SERVIDOR usa.

local Linha = {}
local FOLDERS = { "Islands", "Sea", "Maps" }
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = true -- folhas e enfeites que deixam passar o corpo também deixam passar o golpe

local solid: { Instance } = {}
local readAt = -100
function Linha.params(): RaycastParams
	if os.clock() - readAt > 5 then -- as pastas do mapa quase não mudam
		readAt = os.clock()
		solid = { workspace.Terrain }
		for _, name in ipairs(FOLDERS) do
			local f = workspace:FindFirstChild(name)
			if f then
				table.insert(solid, f)
			end
		end
		params.FilterDescendantsInstances = solid
	end
	return params
end

-- só fecha se o caminho baixo E o alto estiverem tapados: um degrau ou uma cerca não protege ninguém
function Linha.clear(from: Vector3, to: Vector3): boolean
	if (to - from).Magnitude < 4 then
		return true
	end
	local list = Linha.params()
	for _, up in ipairs({ 1, 5 }) do
		local rise = Vector3.new(0, up, 0)
		if not workspace:Raycast(from + rise, to - from, list) then
			return true
		end
	end
	return false
end

return Linha
