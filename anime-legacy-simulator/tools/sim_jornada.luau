-- Testes da Jornada (presente diário, desafios, conquistas, títulos), da queda do alto, da finalização e da música de combate.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name)
	else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig, Config, AudioConfig = require(RS.Modules.GameConfig), require(RS.Modules.JornadaConfig), require(RS.Modules.AudioConfig)
print("CONFIGURAÇÃO")
local seen, same = {}, true
for day = 1, 400 do
	local a, b, keys = Config.today(day), Config.today(day), {}
	for i, c in ipairs(a) do
		same = same and b[i] == c and not keys[c.Key]
		keys[c.Key] = true
		seen[c.Id] = true
	end
	same = same and #a == Config.PerDay
end
local all = true
for _, c in ipairs(Config.Challenges) do all = all and seen[c.Id] end
check(same and all, "três desafios por dia, iguais para todos, sem repetir o assunto, e todos aparecem um dia")
local titles, twice = {}, false
for _, f in ipairs(Config.Feats) do
	if f.Title then twice = twice or titles[f.Title] == true titles[f.Title] = true end
end
check(not twice, "nenhum título se repete")

for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local Remotes = RS.Remotes
local function fire(name, who, ...) Remotes[name].OnServerEvent:Fire(who, ...) end
local p = SIM.addPlayer("Viajante", 701)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.run(1)
local d = DM.get(p)
local function yen(fn) local before = d.Yen fn() SIM.run(1) return d.Yen - before end

print("PRESENTE DIÁRIO")
check((p:GetAttribute("JourneyReady") or 0) >= 1, "o aviso conta o presente de hoje", p:GetAttribute("JourneyReady"))
local first = yen(function() for _ = 1, 5 do fire("JourneyRequest", p, "Gift") end end)
check(first == Config.yen(Config.Gifts[1], d.Level), "pedir cinco vezes paga uma só", first)
d.Journey.GiftDay -= 1 -- como se tivesse sido ontem
local second = yen(function() fire("JourneyRequest", p, "Gift") end)
check(second == Config.yen(Config.Gifts[2], d.Level), "dia seguinte paga o segundo presente", second)
d.Journey.GiftDay -= 3
local late = yen(function() fire("JourneyRequest", p, "Gift") end)
check(late == Config.yen(Config.Gifts[1], d.Level) and d.Journey.Streak == 1, "faltou um dia: recomeça", late)

print("DESAFIOS E CONQUISTAS")
local c = Config.today(Config.day(os.time()))[1]
check(yen(function() fire("JourneyRequest", p, "Challenge", c.Id) end) == 0, "desafio incompleto não paga")
DM.record(p, c.Key, c.Goal)
SIM.run(1)
local paid = yen(function() for _ = 1, 4 do fire("JourneyRequest", p, "Challenge", c.Id) end end)
check(paid == Config.yen(c.Yen, d.Level), "desafio completo paga uma vez: " .. c.Name, paid)
check(yen(function() fire("JourneyRequest", p, "Challenge", "Inventado") fire("JourneyRequest", p, "Feat", 7) fire("JourneyRequest", p, "Gift", 0 / 0) fire("JourneyRequest", p, {}) fire("JourneyRequest", p, "editJourney") end) == 0, "pedidos inventados não valem nada")
SIM.run(3)
check(yen(function() fire("JourneyRequest", p, "Feat", "Kills1") end) == 0, "conquista incompleta não paga")
fire("JourneyRequest", p, "Title", "Kills1")
SIM.run(3)
check(d.Journey.Title == "", "título de conquista não recebida é recusado")
DM.record(p, "Kills", 100)
SIM.run(3)
local feat = Config.feat("Kills1")
local prize = yen(function() fire("JourneyRequest", p, "Feat", "Kills1") fire("JourneyRequest", p, "Feat", "Kills1") end)
check(prize == Config.yen(feat.Yen, d.Level), "conquista completa paga uma vez", prize)
if not p.Character:FindFirstChild("Head") then -- o corpo simples do simulador não tem cabeça
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Parent = p.Character
end
fire("JourneyRequest", p, "Title", "Kills1")
SIM.run(3)
local tag = p.Character.Head:FindFirstChild("TituloTag")
check(p:GetAttribute("Title") == feat.Title and tag and tag.Text.Text == feat.Title, "o título aparece em cima da cabeça", p:GetAttribute("Title"))
DM.record(p, "Combo", 30) DM.record(p, "Combo", 12)
check(d.Journey.Records.Combo == 30, "o maior combo guarda o maior, não a soma", d.Journey.Records.Combo)
d.Journey.Day -= 1
DM.record(p, "Bosses", 1)
check(d.Journey.Today.Bosses == 1 and (d.Journey.Today.Combo or 0) == 0 and next(d.Journey.Done) == nil and d.Journey.Records.Combo == 30, "virou o dia: os desafios zeram e os recordes ficam")

print("SALVAR E VOLTAR")
check(DM.save(p), "salva")
SIM.removePlayer(p)
SIM.run(1)
p = SIM.addPlayer("Viajante", 701)
SIM.run(2)
d = DM.get(p)
check(d.Journey.Title == feat.Title and d.Journey.Feats.Kills1 and d.Journey.Records.Combo == 30 and d.Journey.Streak == 1, "título, conquistas, recordes e sequência voltam ao entrar de novo")
check(yen(function() fire("JourneyRequest", p, "Gift") end) == 0, "sair e entrar não dá outro presente")

print("QUEDA E FINALIZAÇÃO")
local function enemy(id)
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == id and m:GetAttribute("Alive") then return m end
	end
end
local function count(name, kind)
	local n, last = 0, nil
	for _, m in ipairs(SIM.messages(p, name)) do if not kind or m[3] == kind then n, last = n + 1, m end end
	return n, last
end
local ray = workspace.Raycast
local boss = enemy("BossImperador")
local floor = boss.HumanoidRootPart.Position.Y - 3
local hum = p.Character:FindFirstChildOfClass("Humanoid")
workspace.Raycast = function(self, from, dir, params) -- chão liso, para medir a altura
	if dir.Y < -8 and from.Y > floor and from.Y + dir.Y < floor then return { Position = V(from.X, floor, from.Z), Instance = workspace.Terrain, Normal = V(0, 1, 0), Material = Enum.Material.Grass } end
	return ray(self, from, dir, params)
end
local function above(h) SIM.teleport(p, boss.HumanoidRootPart.Position + V(6, h, 0)) hum.FloorMaterial = if h > 1 then Enum.Material.Air else Enum.Material.Grass end
above(25)
SIM.clearMessages(p)
fire("AttackRequest", p, nil)
local n, msg = count("PowerEffect", "Aerial")
check(n == 1 and msg[6] > 0.1, "clicar no ar começa a queda", n)
check(count("DamageIndicator") == 0, "sem dano antes de pousar")
above(0)
SIM.run(0.8)
check(count("DamageIndicator") >= 1 and d.Journey.Records.Aerials == 1, "dano ao pousar, e conta na Jornada", count("DamageIndicator"))
SIM.run(1)
above(25)
fire("AttackRequest", p, nil)
check(count("PowerEffect", "Aerial") == 1, "recarga da queda no servidor")
SIM.run(3)
above(2.5)
hum.FloorMaterial = Enum.Material.Air
SIM.clearMessages(p)
fire("AttackRequest", p, boss)
check(count("PowerEffect", "Aerial") == 0 and count("PowerEffect", "Hit") == 1, "pulinho baixo continua a sequência normal")
SIM.run(3)
hum.FloorMaterial = Enum.Material.Grass
local weak = enemy("Bandido")
local function by(m) SIM.teleport(p, m.HumanoidRootPart.Position + V(5, 0, 0)) end
local bandit = GameConfig.getEnemy("Bandido")
local strength = bandit.MaxHealth
bandit.MaxHealth = strength * 1000 -- agora qualquer vida que sobrar é "quase sem vida" para a regra
SIM.clearMessages(p)
by(weak) fire("AttackRequest", p, weak)
check(count("PowerEffect", "Finish") == 0, "não finaliza no primeiro golpe")
bandit.MaxHealth = strength
SIM.run(3)
for _ = 1, 40 do -- luta normal até cair
	if count("PowerEffect", "Finish") > 0 or not weak:GetAttribute("Alive") then break end
	by(weak) fire("AttackRequest", p, weak) SIM.run(0.36)
end
SIM.run(1)
-- um inimigo com muita vida, levado de propósito a pouco
local cap = enemy("CapitaoEspiritual")
local config = GameConfig.getEnemy("CapitaoEspiritual")
SIM.clearMessages(p)
local full = config.MaxHealth
config.MaxHealth = full * 1e6
SIM.run(5)
for _ = 1, 3 do by(cap) fire("AttackRequest", p, cap) SIM.run(0.36) end
local fin = count("PowerEffect", "Finish")
SIM.run(0.6)
config.MaxHealth = full
check(fin == 1 and not cap:GetAttribute("Alive") and (d.Journey.Records.Finishers or 0) >= 1, "terceiro golpe em inimigo fraco finaliza", fin)
local bossConfig = GameConfig.getEnemy("BossImperador")
local bossFull = bossConfig.MaxHealth
bossConfig.MaxHealth = bossFull * 1e6
SIM.run(5) SIM.clearMessages(p)
for _ = 1, 4 do by(boss) fire("AttackRequest", p, boss) SIM.run(0.42) end
bossConfig.MaxHealth = bossFull
check(count("PowerEffect", "Finish") == 0 and boss:GetAttribute("Alive"), "chefe nunca é finalizado")
workspace.Raycast = ray

print("CLIENTE")
local pg = SIM.setupClient(p, 1600, 900)
for _, n in ipairs({ "MountRequest", "CrewRequest", "CrewEffect", "BoatRequest", "AssignStat" }) do DM.remote(n, "RemoteEvent") end
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "JanelasClient" or s.Name == "MusicClient" or s.Name == "DesfechoClient" then SIM.runScript(s) end
end
SIM.frames(60)
local function find(name)
	for _, g in ipairs(pg:GetChildren()) do local f = g:FindFirstChild(name, true) if f then return f end end
end
find("JornadaButton").Activated:Fire()
SIM.frames(60)
local win = find("JornadaFrame")
check(win.Visible and win.Feats.Title.Text:find("1 de " .. #Config.Feats) ~= nil, "a janela abre com as conquistas do servidor", win.Feats.Title.Text)
check(win.Gift.Take.Text == "Volte amanhã" and win.Today.Slot1:FindFirstChild("ChallengeName") and win.Today.Slot3:FindFirstChild("ChallengeName"), "presente e três desafios na tela", win.Gift.Take.Text)
local use = win.Feats.List.Kills1.Claim
check(use.Text == "Em uso", "o título em uso aparece marcado", use.Text)
use.Activated:Fire()
SIM.frames(90)
check(d.Journey.Title == "" and use.Text == "Usar", "o botão tira o título", d.Journey.Title .. "/" .. use.Text)
DM.record(p, "Kills", 7)
SIM.frames(90)
check(win.Today.Kills.Text == "107" or tonumber(win.Today.Kills.Text) > 107, "janela aberta: os recordes sobem na hora", win.Today.Kills.Text)
find("JornadaFrame").Close.Activated:Fire()
SIM.frames(120)
local folder = workspace.LocalFx
workspace.CurrentCamera.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position + V(0, 6, 16), p.Character.HumanoidRootPart.Position)
Remotes.PowerEffect:FireClient(p, p, "", "Aerial", p.Character.HumanoidRootPart.Position, p.Character.HumanoidRootPart.Position - V(0, 20, 0), 0.2)
SIM.frames(20)
local drawn = #folder:GetChildren()
Remotes.PowerEffect:FireClient(p, p, "", "Finish", p.Character.HumanoidRootPart.Position + V(6, 0, 0), boss)
SIM.frames(24)
check(drawn > 5 and #folder:GetChildren() > 5, "queda e finalização desenham na tela", drawn)
local clean = false
for _ = 1, 60 do -- o chefe por perto também desenha golpes: basta a pasta esvaziar entre um e outro
	SIM.frames(10)
	clean = clean or #folder:GetChildren() == 0
end
check(clean, "e não deixam nada para trás", #folder:GetChildren())
-- vitória e derrota
local out = pg:FindFirstChild("DesfechoHUD")
check(out and not out.Vitoria.Visible and not out.Derrota.Visible, "fora do fim da luta não aparece nada")
SIM.clearMessages(p)
boss = enemy("BossImperador")
DM.addKi(p, 1e12) -- forte o bastante para o chefe cair logo
for _ = 1, 60 do
	if not boss:GetAttribute("Alive") then break end
	hum.Health = hum.MaxHealth
	by(boss) fire("AttackRequest", p, boss) SIM.frames(18)
end
if boss:GetAttribute("Alive") then print("  (o chefe não caiu a tempo)") end
local wins, win1 = count("PowerEffect", "Victory")
SIM.frames(100)
check(wins == 1 and out.Vitoria.Visible and out.Vitoria.Note.Text == bossConfig.Name .. " derrotado" and out.Vitoria.Prizes.Yen.Text ~= "+0", "derrotar um chefe mostra a vitória com os ganhos", wins .. " " .. out.Vitoria.Note.Text .. " " .. out.Vitoria.Prizes.Yen.Text)
SIM.frames(300)
check(not out.Vitoria.Visible, "a faixa sai sozinha")
hum.Health = 0
hum.Died:Fire()
SIM.frames(60)
check(out.Derrota.Visible and out.Derrota.Note.Text:find("volta em") ~= nil and workspace.CurrentCamera.DerrotaTom.Enabled, "derrota: faixa, contagem e cor sumindo", out.Derrota.Note.Text)
p:LoadCharacter()
SIM.frames(60)
check(not out.Derrota.Visible and not workspace.CurrentCamera.DerrotaTom.Enabled, "voltou: tudo limpo")
local music = game:GetService("SoundService")
local function song()
	for _, s in ipairs(music:GetDescendants()) do if s:IsA("Sound") and s.SoundId == AudioConfig.Fight.Id then return s end end
end
SIM.teleport(p, V(0, 400, 0))
workspace.CurrentCamera.CFrame = CFrame.new(0, 400, 0)
for _ = 1, 6 do p:SetAttribute("FightAt", workspace:GetServerTimeNow()) SIM.frames(60) end
check(song() ~= nil and song().IsPlaying, "lutando há alguns segundos: entra a música de combate")
SIM.frames(700)
check(song() ~= nil and song().Volume < 0.02, "parou de lutar: ela sai", song() and song().Volume)
print(string.format("RESULTADO JORNADA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do print("ERRO " .. tostring(e)) end
