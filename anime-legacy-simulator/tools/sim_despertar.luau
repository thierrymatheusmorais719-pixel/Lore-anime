-- Testes do Despertar (habilidades especiais), do quebra-guarda, das paredes e da espada: servidor e módulos REAIS no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then
		ok += 1
		print("  OK    " .. name)
	else
		bad += 1
		print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or ""))
	end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig, PowerConfig, MoveConfig = require(RS.Modules.GameConfig), require(RS.Modules.PowerConfig), require(RS.Modules.MoveConfig)
check(#GameConfig.validate() == 0, "configuração válida (chances somam 100)", GameConfig.validate()[1])
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM, Guarda = require(SSS.Core.DataManager), require(SSS.Combat.Guarda)
local Remotes = RS.Remotes
local function fire(name, who, ...)
	Remotes[name].OnServerEvent:Fire(who, ...)
end
local p = SIM.addPlayer("Elemental", 701)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do
	DM.unlockIsland(p, island.Id)
end
local function count(name, kind)
	local n, last = 0, nil
	for _, m in ipairs(SIM.messages(p, name)) do
		if not kind or m[3] == kind then
			n += 1
			last = m
		end
	end
	return n, last
end
local boss
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then
		boss = m
	end
end
check(boss ~= nil, "alvo de teste encontrado")
local got = {}
for kind in pairs(MoveConfig.Status) do
	boss:GetAttributeChangedSignal("FX_" .. kind):Connect(function()
		got[kind] = true
	end)
end
local EAST = V(1, 0, 0)
local function near(d)
	SIM.teleport(p, boss.HumanoidRootPart.Position - EAST * d)
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position, p.Character.HumanoidRootPart.Position + EAST)
end

-- `awake`: ligado no instante do uso, porque o servidor apaga o Despertar de quem não encheu a energia
local function use(a, awake)
	local d = if a.Range > 0 and a.Shape == "Burst" or a.Shape == "Strikes" then a.Range else 14
	near(d)
	SIM.run(3.4)
	near(d)
	SIM.clearMessages(p)
	p:SetAttribute("Awakened", awake)
	p:SetAttribute("Olho", true) -- o gigante do ArcoVoltaico pede os olhos acesos
	fire("TechniqueRequest", p, a.Id, EAST)
	if a.Gigante then -- a chegada é comprida: o Despertar da prova é mantido e o chefe não sai andando dali
		local spot = p.Character.HumanoidRootPart.CFrame + EAST * 14
		for _ = 1, 12 do SIM.run(GameConfig.Vigia.Arrive / 13) p:SetAttribute("Awakened", awake) boss.HumanoidRootPart.CFrame = spot end
	end
	SIM.run((if a.Gigante then GameConfig.Vigia.Arrive else a.CastTime) + a.Hits * a.Interval + 1.3)
	return count("PowerEffect", a.Id), count("DamageIndicator")
end
print("== Fichas")
for id, kit in pairs(PowerConfig.AwakeKits) do
	local missing = {}
	for _, slot in ipairs({ "Z", "X", "C", "V" }) do
		local a = kit[slot]
		if not a or a.Slot ~= slot or a.Cooldown <= 0 or a.Cost <= 0 or (a.Status and not MoveConfig.Status[a.Status]) or PowerConfig.describe(a) == "" then
			table.insert(missing, slot)
		end
	end
	check(#missing == 0 and GameConfig.getPower(id) ~= nil, id .. ": quatro especiais completas", table.concat(missing, " "))
end

print("== Troca no Despertar")
for id, kit in pairs(PowerConfig.AwakeKits) do
	DM.givePower(p, id)
	DM.equipPower(p, id)
	local early = use(kit.Z, false)
	local list = {}
	for _, slot in ipairs({ "Z", "X", "C", "V" }) do
		local sent, hits = use(kit[slot], true)
		if sent < 1 or hits < 1 then
			table.insert(list, kit[slot].Id .. " " .. sent .. "/" .. hits)
		end
	end
	local plain = PowerConfig.slot(id, "X")
	local late = if plain then use(plain, true) else 0
	check(early == 0 and late == 0 and #list == 0, id .. ": especiais só com o poder desperto, todas saem e acertam", early .. " " .. late .. " " .. table.concat(list, ", "))
	p:SetAttribute("Awakened", false)
end

print("== Quebra-guarda")
local root = p.Character.HumanoidRootPart
SIM.run(5)
near(60)
Guarda.lift(p)
SIM.run(0.6)
local _, normal = Guarda.resolve(p, {})
local _, broken = Guarda.resolve(p, { breaks = true })
check(normal == "bloqueio" and broken == "quebra", "bloqueio comum segura; o golpe marcado quebra na hora", normal .. " / " .. broken)

print("== Parede")
SIM.run(6)
DM.equipPower(p, "CoracaoSombrio")
SIM.run(1)
near(14)
SIM.run(6)
local wall = Instance.new("Part")
wall.Anchored, wall.Size = true, V(2, 40, 60)
wall.CFrame = CFrame.new(boss.HumanoidRootPart.Position - EAST * 9)
wall.Parent = workspace.Islands
-- o simulador só conhece o chão: esta conta plana acrescenta a parede (no Roblox é o Raycast de verdade)
local ground = workspace.Raycast
workspace.Raycast = function(self, from, dir, params)
	local x = wall.Position.X
	if wall.Parent and (from.X - x) * (from.X + dir.X - x) < 0 then
		return { Position = from + dir * ((x - from.X) / dir.X), Normal = -EAST, Instance = wall, Material = Enum.Material.Plastic }
	end
	return ground(self, from, dir, params)
end
near(14)
SIM.run(6)
near(14)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "CorteSombrio", EAST)
SIM.run(1.5)
check(count("PowerEffect", "CorteSombrio") == 1 and count("DamageIndicator") == 0, "o golpe sai mas não atravessa a parede", count("DamageIndicator"))
wall:Destroy()
workspace.Raycast = ground
SIM.run(6)
near(14)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "CorteSombrio", EAST)
SIM.run(1.5)
check(count("DamageIndicator") >= 1, "sem a parede, acerta")

print("== Espada")
local Espada = require(RS.Modules.Espada)
local doll = SIM.makeR15(1)
doll.Parent = workspace
Espada.build(doll, Color3.new(0, 1, 1), Color3.new(1, 1, 1))
check(Espada.has(doll) and doll:FindFirstChild("Katana") ~= nil, "a katana vai para a mão")
local solid = 0
for _, d in ipairs(doll.Katana:GetDescendants()) do
	if d:IsA("BasePart") and (d.CanCollide or d.CanQuery or not d.Massless) then
		solid += 1
	end
end
check(solid == 0, "a katana não esbarra em nada nem pesa", solid)
local seen = {}
for step, move in ipairs(GameConfig.Chain) do
	local pose = Espada.golpe(move, step)(if move.Radius > 0 then move.Delay else 0.17)
	seen[tostring(pose.RightShoulder) .. tostring(pose.Waist)] = true
end
local kinds = 0
for _ in pairs(seen) do kinds += 1 end
check(kinds == #GameConfig.Chain, "cada golpe da sequência tem o seu corte", kinds)
Espada.swing(doll, 0.2)
SIM.run(0.6)
local lit = 0
for _, d in ipairs(doll.Katana:GetChildren()) do lit += if d:IsA("Trail") and d.Enabled then 1 else 0 end
check(lit == 0, "o rastro apaga depois do golpe", lit)
Espada.drop(doll)
check(doll:FindFirstChild("Katana") == nil and doll.RightHand:FindFirstChild("LaminaPonta") == nil, "trocar de poder tira a espada sem deixar resto")

print(string.format("RESULTADO DESPERTAR: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, x in ipairs(SIM.errors) do print("ERRO " .. tostring(x)) end
