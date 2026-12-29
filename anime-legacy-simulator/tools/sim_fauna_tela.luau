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
make("RemoteEvent", "MountRequest", remotes)
make("RemoteEvent", "CrewRequest", remotes)
make("RemoteEvent", "CrewEffect", remotes)
local p = SIM.addPlayer("Capitao", 11)
p.Character = SIM.makeCharacter(p)
SIM.setupClient(p, 1600, 900)
require(RS.Modules.Vfx).start(make("Folder", "LocalFx", workspace)) -- no jogo quem liga os efeitos é o ClientController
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
		if s.Name == "SeaLifeClient" or s.Name == "ReefClient" or s.Name == "KrakenClient" or s.Name == "BoatMenu" or s.Name == "MountMenu" then
			SIM.runScript(s)
		end
	end
	local camera = workspace.CurrentCamera
	camera.CFrame = CFrame.new(K.Lair + V(60, 30, 100))
	root(p).CFrame = CFrame.new(K.Lair + V(60, 6, 60))
	local top, hits = -999, 0
	local wheel = 0
	local jawLow, jawHigh, lidLow, lidHigh = 9, -9, 9, -9
	for i = 1, 430 do
		if i == 90 then
			fire("KrakenSlam", K.Lair + V(60, 0, 60), V(1, K.Slam.Radius, K.Slam.Warning))
		elseif i == 130 then
			fire("KrakenInk", K.Lair + V(60, 0, 60), V(1, K.Ink.Radius, K.Ink.Warning))
		elseif i == 180 then
			fire("KrakenRoar", K.Lair, V(K.Roar.Radius, K.Roar.Push, K.Roar.Warning))
		elseif i == 230 then
			fire("KrakenSweep", K.Lair, V(math.atan2(-60, -60), 1, K.Sweep.Warning))
		elseif i == 300 then
			fire("KrakenGulp", K.Lair, V(K.Gulp.Reach, K.Gulp.Radius, K.Gulp.Warning))
		end
		root(p).CFrame = CFrame.new(K.Lair + V(60, 6, 60))
		p.Character.Humanoid.Health = 1e6
		SIM.frames(1, 0.05)
		local now = 0
		for _, d in ipairs(workspace.KrakenFx:GetDescendants()) do
			if d.Name == "Foam" then
				now += 1
			elseif d.Name == "Head" then
				top = math.max(top, d.Position.Y)
			elseif d.Name == "Warning" or d.Name == "InkBall" then
				hits += 1
			elseif d.Name == "Jaw" then -- quanto a boca e a pálpebra giraram em relação à cabeça
				local tilt = math.asin(math.clamp(d.Parent.Head.CFrame:VectorToObjectSpace(d.CFrame.LookVector).Y, -1, 1))
				jawLow, jawHigh = math.min(jawLow, tilt), math.max(jawHigh, tilt)
			elseif d.Name == "LidL" then
				local tilt = d.Parent.Head.CFrame:VectorToObjectSpace(d.CFrame.LookVector).Y
				lidLow, lidHigh = math.min(lidLow, tilt), math.max(lidHigh, tilt)
			end
		end
		wheel = math.max(wheel, now)
	end
	check(top > WATER + 8, "o Kraken sobe na tela", string.format("cabeça a %.0f studs da água", top - WATER))
	check(jawHigh - jawLow > math.rad(24), "a boca abre e fecha", string.format("%.0f graus", math.deg(jawHigh - jawLow)))
	check(lidHigh - lidLow > 0.15, "ele pisca", string.format("a pálpebra girou %.2f", lidHigh - lidLow))
	check(wheel >= 24, "o redemoinho gira na água", wheel)
	check(p:GetAttribute("Current") == nil, "depois do redemoinho nada mais puxa")
	SIM.frames(140, 0.05)
	check(#workspace.LocalFx:GetChildren() == 0, "as formas de água dos golpes somem", #workspace.LocalFx:GetChildren())
	check(hits > 20, "avisos vermelhos e bolas de tinta aparecem")
	check(p:GetAttribute("Shove") == nil and root(p).AssemblyLinearVelocity.Magnitude > 20, "o golpe empurra quem está perto")
	check(#workspace.KrakenFx:GetDescendants() < 250, "as peças dos golpes são recolhidas", #workspace.KrakenFx:GetDescendants())
	local spot = V(2900, WATER + 20, 3900)
	camera.CFrame = CFrame.new(spot)
	root(p).CFrame = CFrame.new(FAR)
	SIM.frames(260, 0.1)
	local seen, count = {}, 0
	for _, d in ipairs(workspace.SeaLife:GetDescendants()) do
		count += 1
		seen[d.Name] = true
	end
	check(seen.Shell or count > 40, "cardumes, tartaruga, polvo e baleia em volta da câmera", count .. " peças")
	-- peixes e polvos moram embaixo da água
	local wet, dry, lowest, octopus = 0, 0, 1e9, nil
	for _ = 1, 40 do
		SIM.frames(5, 0.1)
		for _, home in ipairs(workspace.SeaLife:GetChildren()) do
			local body = home:FindFirstChild("Body")
			if body and (home.Name == "Palhaco" or home.Name == "Cirurgiao") then
				if body.Position.Y < WATER - 3 and body.Position.Y > SeaConfig.Bed + 2 then
					wet += 1
				else
					dry += 1
				end
			elseif home.Name == "Polvo" then
				octopus = body.Position.Y + body.Size.Y / 2
				for _, piece in ipairs(home:GetChildren()) do
					lowest = math.min(lowest, piece.Position.Y)
				end
			end
		end
	end
	check(wet > 100 and dry == 0, "os peixes nadam sempre entre a areia e a superfície", wet .. " medidas")
	check(octopus and octopus < WATER - 8 and lowest > SeaConfig.Bed - 0.5, "o polvo anda na areia, sem afundar nela", octopus and string.format("topo %.0f studs abaixo da água, braço mais baixo a %.1f da areia", WATER - octopus, lowest - SeaConfig.Bed))
	-- cada peixe nada por conta própria, e a onda corre do corpo até a cauda
	local swim, tail = {}, {}
	local function follow() -- a câmera olha para os peixes: fora da tela eles esperam parados
		local sum, count = V(0, 0, 0), 0
		for _, home in ipairs(workspace.SeaLife:GetChildren()) do
			if home.Name == "Palhaco" and home:FindFirstChild("Body") then
				sum += home.Body.Position
				count += 1
			end
		end
		if count > 0 then
			camera.CFrame = CFrame.lookAt(spot, sum / count)
		end
	end
	follow()
	SIM.frames(2)
	for _ = 1, 60 do
		follow()
		SIM.frames(1, 0.05)
		for _, home in ipairs(workspace.SeaLife:GetChildren()) do
			if home.Name == "Palhaco" then
				local list = swim[home] or {}
				swim[home] = list
				table.insert(list, home.Body.Position)
				local last = home:FindFirstChild("S6")
				if last then
					local turn = home.Body.CFrame:ToObjectSpace(last.CFrame).LookVector.X
					tail[home] = { math.min(turn, (tail[home] or { 9 })[1]), math.max(turn, (tail[home] or { 0, -9 })[2]) }
				end
			end
		end
	end
	local speeds, swings, n = {}, 0, 0
	for home, list in pairs(swim) do
		if #list == 60 then
			table.insert(speeds, (list[60] - list[1]).Magnitude)
			n += 1
			swings += if tail[home] and tail[home][2] - tail[home][1] > 0.12 then 1 else 0
		end
	end
	table.sort(speeds)
	check(n >= 8 and speeds[#speeds] - speeds[1] > 3, "cada peixe nada por conta própria", string.format("em 3 s um andou %.0f studs e outro %.0f", speeds[1] or 0, speeds[#speeds] or 0))
	check(swings == n, "a cauda de cada peixe bate de um lado para o outro", swings .. " de " .. n)
	-- atrás da câmera ninguém gasta conta, e ao virar cada bicho já está no lugar certo, sem fantasma no lugar antigo
	local function places()
		local at = {}
		for _, home in ipairs(workspace.SeaLife:GetChildren()) do
			local body = home:FindFirstChild("Body")
			if body then
				at[home] = body.Position
			end
		end
		return at
	end
	local Visao = require(RS.Modules.Visao)
	local toward = camera.CFrame
	camera.CFrame = toward * CFrame.Angles(0, math.pi, 0)
	SIM.frames(20)
	local before = places()
	SIM.frames(120)
	local after, still, ghosts = places(), 0, 0
	Visao.look(camera, 0)
	for home, at in pairs(after) do
		still += if before[home] and (at - before[home]).Magnitude < 1e-4 then 1 else 0
	end
	camera.CFrame = toward
	SIM.frames(1)
	Visao.look(camera, 0)
	local back, moved = places(), 0
	SIM.frames(1)
	local next = places()
	for home, at in pairs(back) do
		if next[home] and Visao.sees(at, 0) then
			moved += if after[home] and (at - after[home]).Magnitude > 0.5 then 1 else 0
			ghosts += if (next[home] - at).Magnitude > 3 then 1 else 0 -- um quadro depois não pode dar pulo
		end
	end
	check(still > 0 and moved > 0 and ghosts == 0, "bicho atrás da câmera espera e volta no lugar certo", string.format("%d esperando, %d de volta à tela no lugar novo, %d com pulo", still, moved, ghosts))
	-- orcas e arraias-manta
	camera.CFrame = CFrame.new(V(2900, WATER + 20, 3900))
	local high, blow, rays, deep, shallow, flap, loop = -99, 0, 0, 99, -99, { 9, -9 }, false
	local pod = 0
	for _ = 1, 900 do
		SIM.frames(1, 0.07)
		local near, orcas = nil, 0
		for _, home in ipairs(workspace.SeaLife:GetChildren()) do
			local body = home:FindFirstChild("Body")
			if body and home.Name == "Orca" then
				orcas += 1
				near = near or body.Position
				local mid = home.S3.Position -- meio do corpo, medido a partir da onda
				high = math.max(high, mid.Y - WATER - require(RS.Modules.SeaWaves).height(mid.X, mid.Z, workspace:GetServerTimeNow()))
				blow = math.min(blow, body.Position.Y - WATER)
			elseif body and home.Name == "ArraiaManta" then
				rays += 1
				deep, shallow = math.min(deep, body.Position.Y - WATER), math.max(shallow, body.Position.Y - WATER)
				local up = body.CFrame:ToObjectSpace(home.FinL4.CFrame).UpVector.X
				flap = { math.min(flap[1], up), math.max(flap[2], up) }
				loop = loop or body.CFrame.UpVector.Y < -0.8
			end
		end
		pod = math.max(pod, orcas)
		if near then
			camera.CFrame = CFrame.new(near.X, WATER + 20, near.Z)
		end
	end
	check(pod == 3 and high > 12 and blow > -20, "três orcas viajam juntas, saltam e não vão para o fundo", string.format("%d orcas, de %.0f a %.0f studs da superfície", pod, blow, high))
	check(rays > 100 and shallow < -2 and deep > SeaConfig.Bed - WATER + 8, "as arraias-manta voam no meio da água", string.format("de %.0f a %.0f studs", deep, shallow))
	local held = camera.CFrame
	for _ = 1, 480 do -- agora a câmera segue a arraia: fora da tela o corpo dela não é refeito e a cambalhota passaria sem ser vista
		if loop then break end
		SIM.frames(1, 0.07)
		for _, home in ipairs(workspace.SeaLife:GetChildren()) do
			local body = home.Name == "ArraiaManta" and home:FindFirstChild("Body")
			if body then
				loop = loop or body.CFrame.UpVector.Y < -0.8
				camera.CFrame = CFrame.lookAt(V(body.Position.X + 30, WATER + 20, body.Position.Z), body.Position)
			end
		end
	end
	camera.CFrame = held
	check(flap[2] - flap[1] > 0.4 and loop, "as asas batem e a arraia dá a cambalhota", string.format("ponta da asa varia %.2f", flap[2] - flap[1]))
	camera.CFrame = CFrame.new(spot)
	-- recifes
	local clear = workspace.Terrain.WaterTransparency
	check(workspace:FindFirstChild("Reef") == nil, "de cima os corais não são desenhados")
	camera.CFrame = CFrame.new(V(2700, WATER - 14, 3900))
	SIM.frames(60, 0.1)
	local kinds, corals, low = {}, 0, true
	for _, d in ipairs(workspace.Reef:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "Bolhas" then
			corals += 1
			kinds[d.Name] = true
			low = low and d.Position.Y < SeaConfig.Bed + (if d.Name == "AlgaGigante" then 45 else 14) and d.Position.Y > SeaConfig.Bed - 3
		end
	end
	local variety = 0
	for _ in pairs(kinds) do
		variety += 1
	end
	check(corals > 2500 and corals < 5500 and variety == 17 and low, "mergulhando aparecem os recifes no fundo", corals .. " peças de " .. variety .. " tipos")
	do -- nadando e de barco: nada pode surgir de repente nem faltar embaixo de quem passa
		local function modifiers()
			local seen = {}
			for _, d in ipairs(workspace.Reef:GetDescendants()) do
				if d:IsA("BasePart") and d.Name ~= "Bolhas" then
					seen[d] = { d.LocalTransparencyModifier, d.Position * V(1, 0, 1) }
				end
			end
			return seen
		end
		local worst, holes, before = 0, 0, modifiers()
		for i = 1, 150 do -- 60 studs por segundo, por 10 segundos
			local eye = V(2700 + i * 4, WATER - 14, 3900)
			camera.CFrame = CFrame.new(eye)
			SIM.frames(4)
			local now, near = modifiers(), 0
			for part, look in pairs(now) do
				local old = before[part]
				local shown = if old and (old[2] - look[2]).Magnitude < 5 then old[1] else 1
				worst = math.max(worst, shown - look[1])
				if look[1] < 0.02 and (look[2] - eye * V(1, 0, 1)).Magnitude < 60 then
					near += 1
				end
			end
			holes += if near < 25 then 1 else 0
			before = now
		end
		check(worst < 0.2, "nenhum coral surge de repente: aparecem aos poucos", string.format("maior salto %.2f", worst))
		local isle, off, count = SeaConfig.get("Naufragio"), 0, 0
		local SeaTerrain = require(RS.Modules.SeaTerrain)
		camera.CFrame = CFrame.new(isle.Center * V(1, 0, 1) + V(isle.Radius + 60, WATER - 30, 0))
		SIM.frames(60, 0.1)
		for _, d in ipairs(workspace.Reef:GetDescendants()) do
			if d:IsA("BasePart") and (d.Name == "Cerebro" or d.Name == "Pedra" or d.Name == "Mesa") then
				local g = math.max(SeaConfig.Bed, SeaTerrain.height(isle, d.Position.X - isle.Center.X, d.Position.Z - isle.Center.Z))
				if g > SeaConfig.Bed + 1 then
					count += 1
					off = math.max(off, math.abs(d.Position.Y - g))
				end
			end
		end
		check(count > 5 and off < 4, "na encosta das ilhas os corais ficam presos no chão", string.format("%d corais, no máximo %.1f studs entre o centro e o chão", count, off))
		check(holes == 0, "sempre há corais inteiros em volta de quem nada", holes .. " momentos vazios")
	end
	camera.CFrame = CFrame.new(V(2700, WATER - 14, 3900))
	SIM.frames(20, 0.1)
	check(workspace.Terrain.WaterTransparency > 0.9, "perto da superfície dá para enxergar embaixo")
	local up = workspace.Terrain.WaterColor
	camera.CFrame = CFrame.new(V(3900, SeaConfig.Bed + 8, 4200))
	SIM.frames(5, 0.1)
	local down = workspace.Terrain.WaterColor
	check(down.B < up.B * 0.5 and SeaConfig.Water - SeaConfig.Bed > 90, "o mar é fundo e escurece até a areia", string.format("azul %.2f em cima, %.2f embaixo", up.B, down.B))
	camera.CFrame = CFrame.new(spot)
	SIM.frames(3, 0.1)
	check(workspace.Terrain.WaterTransparency == clear and workspace:FindFirstChild("Reef") == nil, "e volta ao normal ao subir")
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
	shark:SetAttribute("Skin", "TubaraoBranco")
	SIM.frames(60, 0.05)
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
	do -- a faixa vermelha do bote acompanha a onda e some sozinha
		local goal = at + V(-60, 0, 0)
		fire("SharkCharge", goal, V(at.X, 15, at.Z))
		SIM.frames(8, 0.05)
		local n, under = 0, 0
		for _, d in ipairs(workspace.SeaLife:GetChildren()) do
			if d.Name == "Warning" then
				n += 1
				local h = WATER + require(RS.Modules.SeaWaves).height(d.Position.X, d.Position.Z, workspace:GetServerTimeNow())
				under += d.Position.Y < h - 0.6 and 1 or 0
			end
		end
		check(n >= 30 and under == 0, "a faixa do bote fica sempre por cima da onda", n .. " pedaços, " .. under .. " embaixo da água")
		SIM.frames(60, 0.05)
		check(workspace.SeaLife:FindFirstChild("Warning") == nil, "a faixa some depois do bote")
	end
	SIM.frames(20, 0.05)
	check((jaw() or 99) < 12, "e fecha depois", string.format("%.0f graus", jaw() or 99))
	-- menu de barcos
	local pg = p.PlayerGui
	local menu = pg.BoatMenuHUD.BoatMenu
	check(menu.Visible == false, "o menu começa fechado")
	require(RS.Modules.HudWindows).toggle("Barcos")
	check(menu.Visible and menu.Veleiro.Call.Text and menu.Navio.View ~= nil, "o menu Barcos abre com os dois barcos")
	local sent
	local conn = RS.Remotes.BoatRequest.OnServerEvent:Connect(function(_, ...)
		sent = { ... }
	end)
	menu.Color2.Activated:Fire()
	menu.Navio.Call.Activated:Fire()
	SIM.frames(12)
	conn:Disconnect()
	check(sent and sent[1] == "Summon" and sent[2] == "Navio" and sent[3] == 2 and not menu.Visible, "Chamar manda o barco e a cor escolhidos")
end

do -- janela Montarias
	local menu = p.PlayerGui.MountMenuHUD.MountMenu
	require(RS.Modules.HudWindows).toggle("Montarias")
	SIM.frames(200)
	local view = menu.MontariaBaleia.View
	check(menu.Visible and view:FindFirstChild("Baleia") and view.Baleia:FindFirstChild("Sela"), "a janela Montarias mostra a baleia com sela")
	local before = view.Baleia.S13.CFrame
	SIM.frames(20)
	check((view.Baleia.S13.Position - before.p).Magnitude > 0.05, "a miniatura se mexe")
	local sent
	local conn = RS.Remotes.BoatRequest.OnServerEvent:Connect(function(_, ...)
		sent = { ... }
	end)
	menu.MontariaBaleia.Call.Activated:Fire()
	SIM.frames(12)
	conn:Disconnect()
	check(sent and sent[1] == "Summon" and sent[2] == "MontariaBaleia" and not menu.Visible, "Chamar pede a baleia ao servidor")
end

print(string.format("RESULTADO FAUNA NA TELA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
