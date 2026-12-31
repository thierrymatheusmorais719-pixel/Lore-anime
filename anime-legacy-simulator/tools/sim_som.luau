-- Testes do som em camadas, da música por ilha/boss e das opções: cliente REAL no simulador.
SIM.tough = false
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
local GameConfig, SeaConfig, AudioConfig = require(RS.Modules.GameConfig), require(RS.Modules.SeaConfig), require(RS.Modules.AudioConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local p = SIM.addPlayer("Ouvinte", 802)
SIM.run(2)
SIM.setupClient(p)
local camera = workspace.CurrentCamera
for _, s in ipairs(GAME.client) do
	if s.Name == "MusicClient" then
		SIM.runScript(s)
	end
end
local music = game:GetService("SoundService").Mestre.Musica
local function playing(at)
	camera.CFrame = CFrame.new(at)
	SIM.frames(260, 1 / 30)
	local list = {}
	for _, s in ipairs(music:GetChildren()) do
		if s:IsA("Sound") and s.Volume > 0.01 then
			table.insert(list, s.SoundId)
		end
	end
	return if #list == 1 then list[1] else "tocando " .. #list
end
for _, list in ipairs({ GameConfig.Islands, SeaConfig.Isles }) do
	for _, island in ipairs(list) do
		check(AudioConfig.Music[island.Id] ~= nil, "tem música: " .. island.Name)
	end
end
local far = Vector3.new(0, 20, 9000)
check(playing(far) == AudioConfig.Music.Mar, "no mar toca só a música do mar")
local forest = GameConfig.getIsland("Floresta")
check(playing(forest.Center + Vector3.new(0, 20, forest.Radius * 0.6)) == AudioConfig.Music.Floresta, "na floresta troca para a dela")
local boss
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then
		boss = m
	end
end
local spot = boss.PrimaryPart.Position + Vector3.new(0, 10, 30)
check(playing(spot) == AudioConfig.Boss.Calm, "perto do boss toca a música de luta")
boss:SetAttribute("Life", 0.4)
check(playing(spot) == AudioConfig.Boss.Rage, "com menos da metade da vida, a música muda")
game:GetService("ReplicatedStorage").Remotes.SetOption.OnServerEvent:Fire(p, "Music", "Muda")
check(playing(spot) == "tocando 0", "Música: Muda cala tudo", playing(spot))

local Audio = require(RS.Modules.Audio)
camera.CFrame = CFrame.new(far)
local function count()
	local n = 0
	for _, a in ipairs(workspace.AudioHost:GetChildren()) do
		n += if a:FindFirstChildOfClass("Sound").IsPlaying then 1 else 0
	end
	return n
end
Audio.play("Ultimate", 0.8)
SIM.run(0.3)
check(count() == 3, "golpe final: conjuração, impacto e grave = 3 camadas", count())
local before = count()
Audio.play("Blast", 1, 1, far + Vector3.new(0, 0, 900))
check(count() == before, "explosão longe demais não toca")
do -- um som para cada jutsu do Sasuke, com reserva se o arquivo não vier
	local PowerConfig = require(RS.Modules.PowerConfig)
	local seen, twice, orphan = {}, 0, 0
	for name, j in pairs(AudioConfig.Jutsus) do
		local wind = string.sub(name, 1, 8) == "Vendaval" -- golpes irmãos do Naruto dividem o som de propósito
		twice += if seen[j.Id] and not wind then 1 else 0
		orphan += if AudioConfig.Sounds[j.Reserva] then 0 else 1
		seen[j.Id] = true
	end
	check(twice == 0 and orphan == 0, "jutsus do Sasuke: nenhum som repetido e todos com reserva", twice .. " / " .. orphan)
	local at = { ArcoVoltaicoBaseZ = "ChidoriGolpe", ArcoVoltaicoBaseF = "RetornoCorte", ArcoVoltaicoAltaC = "SusanooCorte", ArcoVoltaicoAltaV = "KirinDesce" }
	local lost = {}
	for _, list in ipairs({ PowerConfig.kit("ArcoVoltaico").Abilities, PowerConfig.kit("ArcoVoltaico").Awake }) do
		for _, a in ipairs(list) do
			if not AudioConfig.Jutsus[at[a.Id] or a.Id] then
				table.insert(lost, a.Id)
			end
		end
	end
	check(#lost == 0, "todo golpe do Sasuke tem o som dele", table.concat(lost, ","))
	local function heard(id)
		for _, a in ipairs(workspace.AudioHost:GetChildren()) do
			local s = a:FindFirstChildOfClass("Sound")
			if s.SoundId == id and s.IsPlaying then
				return true
			end
		end
		return false
	end
	local j = AudioConfig.Jutsus.KirinDesce
	Audio.play("KirinDesce", 1)
	SIM.run(0.1)
	check(heard(j.Id), "o Kirin toca o som dele")
	SIM.run(8)
	Audio.missing(j.Id, Enum.AssetFetchStatus.Failure)
	for _, a in ipairs(workspace.AudioHost:GetChildren()) do
		a:FindFirstChildOfClass("Sound"):Stop()
	end
	Audio.play("KirinDesce", 1)
	SIM.run(0.1)
	check(not heard(j.Id) and heard(AudioConfig.Sounds.Roar[1].Id), "se o arquivo não carregar, toca a reserva")
	-- todo golpe de todo lutador: som próprio, no Jutsus ou dentro do efeito (Saber, Guts, Aizen e o Ichigo tocam os deles no tempo da animação)
	local inside = { Umbral = true, Berserque = true, Cavaleira = true, Hipnose = true, Algoz = true }
	local special = { ZeniteBaseV = "Kamehameha", ZeniteAltaZ = "Kamehameha", ParalaxeAltaV = "domínio", RupturaAltaV = "domínio", VendavalBaseZ = "RasenganGolpe" }
	local mute, many = {}, 0
	for _, who in ipairs({ "Vendaval", "ArcoVoltaico", "Umbral", "Moncao", "MolaRubra", "RastroSolar", "Fornalha", "Zenite", "Estuario", "Paralaxe", "Ruptura", "Penumbra", "Trovoada", "Miragem", "Corvos" }) do
		for _, list in ipairs({ PowerConfig.kit(who).Abilities, PowerConfig.kit(who).Awake }) do
			for _, a in ipairs(list) do
				many += 1
				if not inside[who] and not special[a.Id] and not AudioConfig.Jutsus[at[a.Id] or a.Id] then
					table.insert(mute, a.Id)
				end
			end
		end
	end
	check(#mute == 0, "todo golpe dos " .. many .. " tem som próprio", table.concat(mute, ","))
	local stray = {}
	for key in pairs(AudioConfig.Falas) do
		if not PowerConfig.ability(string.match(key, "^(.-)Base") or string.match(key, "^(.-)Alta") or "", key) and not AudioConfig.Dono[key] then
			table.insert(stray, key)
		end
	end
	check(#stray == 0, "toda fala é de um golpe que existe", table.concat(stray, ","))
	local function hush()
		for _, a in ipairs(workspace.AudioHost:GetChildren()) do
			a:FindFirstChildOfClass("Sound"):Stop()
		end
	end
	-- áudio que ainda está baixando: a fala não pode sumir (era o defeito do Sasuke)
	local stock = game:GetService("SoundService").SonsProntos
	local function slow(id, state)
		stock:FindFirstChild(string.match(id, "%d+$")).IsLoaded = state
	end
	local fire = AudioConfig.Jutsus.ArcoVoltaicoBaseX.Id
	hush()
	Audio.play("ArcoVoltaicoBaseX", 1)
	SIM.run(0.1)
	check(heard(fire) and heard(AudioConfig.Falas.ArcoVoltaicoBaseX), "Bola de Fogo do Sasuke: o fogo e a fala juntos")
	hush()
	SIM.run(1)
	slow(fire, false)
	Audio.play("ArcoVoltaicoBaseX", 1)
	SIM.run(0.15)
	check(heard(fire) and heard(AudioConfig.Falas.ArcoVoltaicoBaseX), "som atrasado: começa mesmo assim, e a fala sai")
	SIM.run(0.4)
	check(not heard(fire) and heard(AudioConfig.Sounds.Fogo[1].Id) or heard(AudioConfig.Sounds.Fogo[1].Alt[1]), "não chegou em 0,35 s: entra a reserva")
	slow(fire, true)
	hush()
	Audio.play("IchigoGetsuga", 1)
	SIM.run(0.1)
	check(heard(AudioConfig.Falas.IchigoGetsuga), "sem o áudio do dono, a fala do Getsuga sai")
	hush()
	SIM.run(1)
	-- os áudios do dono para o Ichigo
	local shelf = Instance.new("Folder")
	shelf.Name, shelf.Parent = "SonsDoIchigo", RS
	local n = 0
	for key, name in pairs(AudioConfig.Dono) do
		if not AudioConfig.Jutsus[key] then continue end -- a voz do Shinra não tem som público no lugar: vazia, fica sem voz (sim_shinra)
		local own = Instance.new("Sound")
		own.Name, own.SoundId, own.Volume, own.Parent = name, "", 1.3, shelf
		Audio.play(key, 1)
		SIM.run(0.1)
		check(heard(AudioConfig.Jutsus[key].Id), name .. " vazio: toca o som público do Ichigo")
		n += 1
		local number = "55500" .. n
		hush() -- a fala do teste de cima ainda estaria tocando
		own.SoundId = number
		SIM.run(0.1)
		Audio.play(key, 1)
		SIM.run(0.1)
		local loud, tone
		for _, a in ipairs(workspace.AudioHost:GetChildren()) do
			local s = a:FindFirstChildOfClass("Sound")
			if s.SoundId == "rbxassetid://" .. number then
				loud, tone = s.Volume, s.PlaybackSpeed
			end
		end
		if AudioConfig.Falas[key] then
			check(not heard(AudioConfig.Falas[key]), name .. ": com o do dono, a voz não sai dobrada")
		end
		check(loud == 1.3 and tone == 1, name .. " com número: toca o do dono, no volume dele e sem mudar o tom", tostring(loud) .. "/" .. tostring(tone))
		Audio.missing("rbxassetid://" .. number, Enum.AssetFetchStatus.Failure)
		for _, a in ipairs(workspace.AudioHost:GetChildren()) do
			a:FindFirstChildOfClass("Sound"):Stop()
		end
		Audio.play(key, 1)
		SIM.run(0.1)
		check(not heard("rbxassetid://" .. number) and heard(AudioConfig.Jutsus[key].Id), name .. " bloqueado: volta o público")
	end
end
for _ = 1, 200 do
	Audio.play("Impact", 1, 1, far + Vector3.new(0, 0, 40))
	Audio.play("Slam", 1, 1, far + Vector3.new(0, 0, 40))
	SIM.run(0.05)
end
check(#workspace.AudioHost:GetChildren() <= AudioConfig.MaxVoices, "nunca passa do limite de vozes", #workspace.AudioHost:GetChildren())
print(string.format("RESULTADO SOM: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO " .. tostring(e))
end
