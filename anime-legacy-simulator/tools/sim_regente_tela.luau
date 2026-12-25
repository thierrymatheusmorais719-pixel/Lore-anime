-- COM PODERES APOSENTADOS
-- Testes do poder Regente do Crepúsculo: TELA: corpos, golpes, transformação e domínio no cliente REAL. As regras estão em sim_regente.luau.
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
local RS = game:GetService("ReplicatedStorage")
local GameConfig = require(RS.Modules.GameConfig)
local LegiaoConfig = require(RS.Modules.LegiaoConfig)
local LegiaoPoses = require(RS.Modules.LegiaoPoses)
check(#GameConfig.validate() == 0, "configuração válida (chances somam 100)", GameConfig.validate()[1])
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
local Stamina = require(game:GetService("ServerScriptService").Combat.Stamina)
local Remotes = RS.Remotes
local ID = "RegenteCrepusculo"
local function cast(p, id, dir)
	Remotes.TechniqueRequest.OnServerEvent:Fire(p, id, dir or Vector3.new(1, 0, 0))
end
local function fx(p, kind)
	local n, last = 0, nil
	for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
		if m[3] == kind then
			n += 1
			last = m
		end
	end
	return n, last
end
local function enemies(id)
	local out = {}
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == id and m:GetAttribute("Alive") then
			table.insert(out, m)
		end
	end
	return out
end
local function pos(m)
	return m.HumanoidRootPart.Position
end
local function units(p, leaving)
	local n, kinds = 0, {}
	for _, u in ipairs(workspace.Legiao:GetChildren()) do
		if u:GetAttribute("Owner") == p.UserId and (leaving or not u:GetAttribute("Leaving")) then
			n += 1
			kinds[u.Name] = (kinds[u.Name] or 0) + 1
		end
	end
	return n, kinds
end
local function rest(p) -- recarrega fôlego e tempos de espera
	SIM.run(1)
	Stamina.spend(p, -300)
end
local function hits(p)
	return #SIM.messages(p, "DamageIndicator")
end

local p = SIM.addPlayer("Tester", 502)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do
	DM.unlockIsland(p, island.Id)
end
DM.givePower(p, ID)
-- TELA
DM.equipPower(p, ID)
SIM.run(1)
local pg = SIM.setupClient(p)
if p.Character then
	p.Character:Destroy()
end
local avatar = SIM.makeR15(1)
avatar.Name = p.Name
avatar.Parent = workspace
avatar:PivotTo(CFrame.new(0, 4, 60))
p.Character = avatar
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(500)
local bx, bc = pg.MainHUD:FindFirstChild("SlotX", true), pg.MainHUD:FindFirstChild("SlotC", true)
check(bx.Nome.Text == "Legião" and bc.Nome.Text == "Soberania", "botões: " .. bx.Nome.Text .. " | " .. bc.Nome.Text)
local folder = workspace.LocalFx
local corpo = require(RS.Modules.LegiaoCorpo)
local vfx = require(RS.Modules.VfxRegente)
local root = avatar.HumanoidRootPart
local function left()
	local o = {}
	for _, c in ipairs(folder:GetChildren()) do
		table.insert(o, c.Name)
	end
	return #o .. " " .. table.concat(o, " "):sub(1, 160)
end
local function show(kind, extra)
	Remotes.PowerEffect:FireClient(p, p, ID, kind, root.Position, extra or Vector3.new(1, 0, 0))
end
for _, kind in ipairs({ "CortePoente", "QuedaMeioDia", "Cerco", "Legiao", "ChamarVesper" }) do
	show(kind)
	local most = 0 -- o maior momento do golpe: no fim dele só sobra a rachadura, que é uma malha só
	for _ = 1, 15 do
		SIM.frames(5)
		most = math.max(most, #folder:GetDescendants())
	end
	check(most > 5, kind .. ": efeito na tela", most)
	SIM.frames(420)
	check(#folder:GetChildren() == 0, kind .. ": some sozinho", left())
end
local function spawnUnit(kind, i)
	local u = Instance.new("Part")
	u.Name = kind
	u.Anchored = true
	u.Size = Vector3.one
	u.CFrame = CFrame.new(i * 8, 1, 40)
	u:SetAttribute("Owner", p.UserId)
	u:SetAttribute("Born", workspace:GetServerTimeNow())
	u.Parent = workspace.Legiao
	return u
end
local all, i = {}, 0
for kind in pairs(LegiaoConfig.Units) do
	i += 1
	all[kind] = spawnUnit(kind, i)
end
SIM.frames(260)
check(corpo.count() == 5, "os cinco corpos montados na tela", corpo.count())
local bodies = {}
for _, c in ipairs(folder:GetChildren()) do
	if c:IsA("Model") and string.find(c.Name, "Legiao") then
		bodies[string.sub(c.Name, 7)] = c
	end
end
for kind, u in pairs(all) do
	local low, high = math.huge, -math.huge
	for _, part in ipairs(bodies[kind]:GetChildren()) do
		if part.Name == "LFoot" or part.Name == "RFoot" then
			low = math.min(low, part.Position.Y)
		end
		high = math.max(high, part.Position.Y)
	end
	check(low - u.Position.Y > -0.1 and low - u.Position.Y < 1.6 and high - u.Position.Y > 4.5, kind .. ": em pé sobre o chão", string.format("pé %.2f topo %.2f", low - u.Position.Y, high - u.Position.Y))
	for m, move in ipairs(LegiaoConfig.Units[kind].Moves) do
		local limb = bodies[kind].RFore
		local start, far = limb.Position, 0
		local jump, last = 0, bodies[kind].Torso.Position
		u:SetAttribute("Act", string.format("%d;%.3f;%.1f;%.1f;%.1f", m, workspace:GetServerTimeNow(), u.Position.X, 3, u.Position.Z - 6))
		for _ = 1, math.ceil(move.Time * 60) + 14 do
			SIM.frames(1)
			far = math.max(far, (limb.Position - start).Magnitude)
			jump = math.max(jump, (bodies[kind].Torso.Position - last).Magnitude)
			last = bodies[kind].Torso.Position
		end
		check(far > 1.2 and jump < 2 * LegiaoConfig.Units[kind].Scale, kind .. " / " .. move.Name .. ": anima sem salto", string.format("braço %.1f, maior passo do tronco %.2f", far, jump))
	end
end
print("  objetos com os cinco em campo: " .. #folder:GetDescendants())
for _, u in pairs(all) do
	u:SetAttribute("Leaving", workspace:GetServerTimeNow())
end
SIM.frames(90)
for _, u in pairs(all) do
	u:Destroy()
end
SIM.frames(300)
check(corpo.count() == 0 and #folder:GetChildren() == 0, "partiram: nada sobra na tela", left())

show("Soberania")
SIM.frames(138 + 60)
check(vfx.dressed(avatar) and folder:FindFirstChild("TrajeRegente") ~= nil, "transformação: traje no corpo")
check(folder:FindFirstChild("ArenaRegente") ~= nil and workspace.CurrentCamera:FindFirstChild("RegenteTons") ~= nil, "domínio aberto e a luz mudou")
show("SoberaniaHora", { root.Position + Vector3.new(10, 0, 0) } :: any)
SIM.frames(20)
print("  objetos com o domínio aberto: " .. #folder:GetDescendants())
show("SoberaniaFim")
SIM.frames(420)
check(not vfx.dressed(avatar) and workspace.CurrentCamera:FindFirstChild("RegenteTons") == nil, "fim: traje e luz voltam ao normal")
check(#folder:GetChildren() == 0, "fim: nada sobra na tela", left())
local extra = 0
for _, d in ipairs(avatar:GetDescendants()) do
	extra += if d:IsA("Trail") or d:IsA("ParticleEmitter") or d:IsA("PointLight") then 1 else 0
end
check(extra == 0, "fim: nada preso no avatar", extra)

print(string.format("RESULTADO REGENTE_TELA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
