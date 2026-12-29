-- Testes das Pousadas: uma em cada ilha, em lugar livre, com porta aberta, dono de pé e descanso conferido no servidor.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_pousadas.luau
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
workspace:SetAttribute("SeaTerrainBuilt", true)
for _, s in ipairs(GAME.server) do
	if s.Name == "MapBuilder" or s.Name == "SeaService" or s.Name == "Pousadas" or s.Name == "QuestService" then
		SIM.runScript(s)
	end
end
SIM.run(6)
local M = RS.Modules
local GameConfig, SeaConfig, Config, QuestConfig = require(M.GameConfig), require(M.SeaConfig), require(M.PousadaConfig), require(M.QuestConfig)
local SeaTerrain, DM = require(M.SeaTerrain), require(SSS.Core.DataManager)
local V = Vector3.new
local folder = workspace.Pousadas

local places, looks, twins, names = {}, {}, {}, {}
for _, npc in ipairs(QuestConfig.Npcs) do
	names[npc.Name] = true
end
for _, inn in ipairs(Config.Inns) do
	places[inn.Place] = inn
	local i = inn.Skin.Items
	local key = i.Head .. "/" .. i.Hair
	if looks[key] or names[inn.Host] or names[inn.Name] then
		table.insert(twins, inn.Host)
	end
	looks[key], names[inn.Host], names[inn.Name] = true, true, true
end
check(#twins == 0, "cada dono tem nome e visual só dele", table.concat(twins, " "))
local missing = {}
for _, list in ipairs({ GameConfig.Islands, SeaConfig.Isles }) do
	for _, place in ipairs(list) do
		if not places[place.Id] or not folder:FindFirstChild(place.Id) then
			table.insert(missing, place.Id)
		end
	end
end
check(#missing == 0, "toda ilha tem uma pousada", #missing == 0 and #Config.Inns or table.concat(missing, " "))

-- caixa de cada peça nos eixos da casa: metade do tamanho em cada direção
local function reach(p, axis)
	local c, s = p.CFrame, p.Size
	return (math.abs(c.RightVector:Dot(axis)) * s.X + math.abs(c.UpVector:Dot(axis)) * s.Y + math.abs(c.LookVector:Dot(axis)) * s.Z) / 2
end
local parts, kinds = 0, {}
local scenery = {}
for _, root in ipairs({ workspace.Islands, workspace.Sea, workspace.QuestNpcs }) do
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") and math.max(p.Size.X, p.Size.Z) < 120 and p.Size.X * p.Size.Y * p.Size.Z > 0.3 and not string.find(p.Name, "Grass") and not string.find(p.Name, "Tuft") then
			table.insert(scenery, p)
		end
	end
end
for _, inn in ipairs(Config.Inns) do
	local m, host = folder[inn.Place], folder[inn.Host]
	local floor, base = m.Floor, m.Foundation
	local f, top = floor.CFrame, floor.Position.Y + floor.Size.Y / 2
	local r, l = f.RightVector, f.LookVector
	local isle = SeaConfig.get(inn.Place)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			parts += 1
			kinds[d.Name] = (kinds[d.Name] or 0) + 1
		end
	end
	-- chão: o alicerce cobre o desnível e o piso fica acima do terreno
	local buried, floating = false, false
	if isle then
		for x = -1, 1 do
			for z = -1, 1 do
				local p = f * V(x * floor.Size.X / 2, 0, z * floor.Size.Z / 2)
				local g = SeaTerrain.ground(isle, p.X - isle.Center.X, p.Z - isle.Center.Z)
				buried = buried or g > top
				floating = floating or g < base.Position.Y - base.Size.Y / 2
			end
		end
	end
	local inside, seen = {}, {}
	for _, p in ipairs(scenery) do
		local d = p.Position - f.Position
		if math.abs(d.X) < 90 and math.abs(d.Z) < 90 and p.Position.Y + reach(p, V(0, 1, 0)) > top + 0.1 and p.Position.Y - reach(p, V(0, 1, 0)) < top + 14 then
			if math.abs(d:Dot(r)) < floor.Size.X / 2 + reach(p, r) and math.abs(d:Dot(l)) < floor.Size.Z / 2 + reach(p, l) and not seen[p.Name] then
				seen[p.Name] = true
				table.insert(inside, p.Name)
			end
		end
	end
	-- passagem livre da varanda até o balcão, da largura e altura de um personagem
	local blocked = {}
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide and p ~= floor then
			local at = f:PointToObjectSpace(p.Position)
			local low = at.Y - reach(p, V(0, 1, 0))
			if math.abs(at.X) - reach(p, r) < 2 and low < 6.5 and at.Y + reach(p, V(0, 1, 0)) > 0.4 and at.Z + reach(p, l) > -20 and at.Z - reach(p, l) < 5 then
				table.insert(blocked, p.Name)
			end
		end
	end
	local root = host.HumanoidRootPart
	local feet = root.Position.Y - top
	check(not buried and not floating and #inside == 0 and #blocked == 0 and root.Anchored and feet > 2 and feet < 4.2, "Pousada " .. inn.Name .. " em " .. inn.Place,
		string.format("dentro=[%s] porta=[%s] pés=%.1f%s%s", table.concat(inside, " "), table.concat(blocked, " "), feet, buried and " ENTERRADA" or "", floating and " FLUTUANDO" or ""))
end
local tops = {}
for name, n in pairs(kinds) do
	table.insert(tops, { name, n })
end
table.sort(tops, function(a, b)
	return a[2] > b[2]
end)
for i = 1, 5 do
	tops[i] = tops[i][1] .. "=" .. tops[i][2]
end
print("  mais comuns: " .. table.concat(tops, " ", 1, 5))
check(parts < 175 * #Config.Inns, "peças das pousadas dentro do limite", parts) -- até 175 por pousada

print("DESCANSO")
local texts = {}
local p = SIM.addPlayer("Cansado", 71)
SIM.run(1)
DM.remote("Notify", "RemoteEvent").OnClientEvent:Connect(function(text)
	table.insert(texts, text)
end)
local hum, root = p.Character.Humanoid, p.Character.HumanoidRootPart
local mika = folder.Mika.HumanoidRootPart
local function ask()
	mika.Rest.Triggered:Fire(p)
	SIM.run(0.1)
end
hum.MaxHealth, hum.Health = 200, 50
root.CFrame = mika.CFrame + V(60, 0, 0)
ask()
check(hum.Health == 50, "de longe não descansa", hum.Health)
root.CFrame = mika.CFrame + V(4, 0, 0)
ask()
check(hum.Health == 120, "perto recupera 35% da vida", hum.Health)
ask()
check(hum.Health == 120, "de novo na hora: precisa esperar", hum.Health)
SIM.run(Config.Cooldown + 1)
hum.Health = 190
ask()
check(hum.Health == 200, "não passa do máximo", hum.Health)
SIM.run(Config.Cooldown + 1)
hum.Health = 0
ask()
check(hum.Health == 0, "derrotado não descansa", hum.Health)
print(string.format("RESULTADO POUSADAS: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
if bad > 0 or #SIM.errors > 0 then
	error("há falhas")
end
