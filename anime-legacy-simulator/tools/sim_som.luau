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
