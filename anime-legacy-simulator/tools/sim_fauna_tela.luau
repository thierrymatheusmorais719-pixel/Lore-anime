-- Testes do que o cliente desenha: Kraken, bichos mansos e menu de barcos (o servidor é trocado por avisos iguais aos dele).
-- Uso: python3 tools/run_sim.py <luau> tools/sim_fauna_tela.luau
local RS = game:GetService("ReplicatedStorage")
local SeaConfig, Life = require(RS.Modules.SeaConfig), require(RS.Modules.SeaLifeConfig)
local WATER, V, K = SeaConfig.Water, Vector3.new, Life.Kraken
local FAR = V(-4200, 60, 4300)
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
local function make(class, name, parent)
	local i = Instance.new(class)
	i.Name = name
	i.Parent = parent
	return i
end
local enemies = make("Folder", "Enemies", workspace)
local remotes = RS:FindFirstChild("Remotes") or make("Folder", "Remotes", RS)
local effect = make("RemoteEvent", "PowerEffect", remotes)
make("RemoteEvent", "BoatRequest", remotes)
local p = SIM.addPlayer("Capitao", 11)
p.Character = SIM.makeCharacter(p)
SIM.setupClient(p, 1600, 900)
local function root(who)
	return who.Character.HumanoidRootPart
end
local function fire(kind, pos, extra)
	effect:FireAllClients(nil, "", kind, pos, extra)
end
local kraken = make("Model", "BossKraken", enemies)
kraken.PrimaryPart = make("Part", "HumanoidRootPart", kraken)
kraken:SetAttribute("EnemyId", "BossKraken")
kraken:SetAttribute("Alive", true)
kraken:SetAttribute("Risen", workspace:GetServerTimeNow())

print("DESENHO NO CLIENTE")
do
	for _, s in ipairs(GAME.client) do
		if s.Name == "SeaLifeClient" or s.Name == "KrakenClient" or s.Name == "BoatMenu" then
			SIM.runScript(s)
		end
	end
	local camera = workspace.CurrentCamera
	camera.CFrame = CFrame.new(K.Lair + V(60, 30, 100))
	root(p).CFrame = CFrame.new(K.Lair + V(60, 6, 60))
	local top, hits = -999, 0
	for i = 1, 260 do
		if i == 90 then
			fire("KrakenSlam", K.Lair + V(60, 0, 60), V(1, K.Slam.Radius, K.Slam.Warning))
		elseif i == 130 then
			fire("KrakenInk", K.Lair + V(60, 0, 60), V(1, K.Ink.Radius, K.Ink.Warning))
		elseif i == 180 then
			fire("KrakenRoar", K.Lair, V(K.Roar.Radius, K.Roar.Push, K.Roar.Warning))
		end
		root(p).CFrame = CFrame.new(K.Lair + V(60, 6, 60))
		p.Character.Humanoid.Health = 1e6
		SIM.frames(1, 0.05)
		for _, d in ipairs(workspace.KrakenFx:GetDescendants()) do
			if d.Name == "Head" then
				top = math.max(top, d.Position.Y)
			elseif d.Name == "Warning" or d.Name == "InkBall" then
				hits += 1
			end
		end
	end
	check(top > WATER + 8, "o Kraken sobe na tela", string.format("cabeça a %.0f studs da água", top - WATER))
	check(hits > 20, "avisos vermelhos e bolas de tinta aparecem")
	check(p:GetAttribute("Shove") == nil and root(p).AssemblyLinearVelocity.Magnitude > 20, "o golpe empurra quem está perto")
	check(#workspace.KrakenFx:GetDescendants() < 170, "as peças dos golpes são recolhidas", #workspace.KrakenFx:GetDescendants())
	local spot = V(1700, WATER + 20, 900)
	camera.CFrame = CFrame.new(spot)
	root(p).CFrame = CFrame.new(FAR)
	SIM.frames(260, 0.1)
	local seen, count = {}, 0
	for _, d in ipairs(workspace.SeaLife:GetDescendants()) do
		count += 1
		seen[d.Name] = true
	end
	check(seen.Shell or count > 40, "cardumes, tartaruga, polvo e baleia em volta da câmera", count .. " peças")
	camera.CFrame = CFrame.new(V(-3900, WATER + 20, -3900))
	SIM.frames(12, 0.1)
	check(#workspace.SeaLife:GetDescendants() < count + 40, "bichos que ficaram longe somem", #workspace.SeaLife:GetDescendants())
	-- mandíbula do tubarão: peça própria, abre no bote e fecha depois
	local at = V(-3900, WATER, -3960)
	local shark = make("Model", "Tubarao", enemies)
	local body = make("Part", "HumanoidRootPart", shark)
	body.CFrame = CFrame.new(at)
	shark.PrimaryPart = body
	shark:SetAttribute("EnemyId", "Tubarao")
	shark:SetAttribute("Alive", true)
	shark:SetAttribute("Bites", 0)
	SIM.frames(20, 0.05)
	local function jaw()
		for _, d in ipairs(workspace.SeaLife:GetDescendants()) do
			if d.Name == "Jaw" then
				local head = d.Parent:FindFirstChild("Body")
				return math.deg(math.asin(math.clamp(-head.CFrame:VectorToObjectSpace(d.CFrame.LookVector).Y, -1, 1)))
			end
		end
		return nil
	end
	local rest = jaw()
	check(rest and rest > 2 and rest < 12, "o tubarão tem a parte de baixo da boca, entreaberta", rest and string.format("%.0f graus", rest))
	shark:SetAttribute("Bites", 1)
	local widest = 0
	for _ = 1, 16 do
		SIM.frames(1, 0.05)
		widest = math.max(widest, jaw() or 0)
	end
	check(widest > 25, "a boca escancara na mordida", string.format("%.0f graus", widest))
	SIM.frames(20, 0.05)
	check((jaw() or 99) < 12, "e fecha depois", string.format("%.0f graus", jaw() or 99))
	-- menu de barcos
	local pg = p.PlayerGui
	local menu = pg.BoatMenuHUD.BoatMenu
	check(menu.Visible == false, "o menu começa fechado")
	pg.BoatMenuHUD.BoatButton.Activated:Fire()
	check(menu.Visible and menu.Veleiro.Call.Text and menu.Navio.View ~= nil, "o botão abre o menu com os dois barcos")
	local sent
	local conn = RS.Remotes.BoatRequest.OnServerEvent:Connect(function(_, ...)
		sent = { ... }
	end)
	menu.Color2.Activated:Fire()
	menu.Navio.Call.Activated:Fire()
	conn:Disconnect()
	check(sent and sent[1] == "Summon" and sent[2] == "Navio" and sent[3] == 2 and not menu.Visible, "Chamar manda o barco e a cor escolhidos")
end

print(string.format("RESULTADO FAUNA NA TELA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
