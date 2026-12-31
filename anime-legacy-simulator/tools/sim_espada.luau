-- Testes do clique de quem usa espada: as animações do arquivo do dono (EspadaPack e ZoroPack), os cortes verdes do Zoro (VfxZoro) e o dano, que não muda.
-- Servidor REAL e cliente REAL no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Dono", 976)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
do -- o jogador do jogo é R6; o do simulador nasce R15
	local old, body = p.Character, SIM.makeR6(1)
	body.Name = p.Name
	body.Parent = workspace
	p.Character = body
	if old then old:Destroy() end
	SIM.frames(30)
end
local HeroMoves, Espada, Lutas = require(RS.Modules.HeroMoves), require(RS.Modules.Espada), require(RS.Modules.Lutas)
local Library = require(RS.Modules.AnimationSystem.ProceduralPoseLibrary)
local Zoro, Adapter = require(RS.Modules.VfxZoro), require(RS.Modules.AnimationSystem.R6RigAdapter)

-- 1. AS ANIMAÇÕES
for _, list in ipairs({ Espada.Clips, Zoro.Clips }) do
	check(#list == #GameConfig.Chain, "uma animação por golpe da sequência", #list)
	for step, name in ipairs(list) do
		local c, move = Library.Clips[name], GameConfig.Chain[step]
		local turn, last = 0, nil
		for i = 0, 20 do
			local b = Library.body(name, i / 20, Adapter.body())
			local look = (b.RA * b.RH).LookVector
			if last then turn += math.acos(math.clamp(look:Dot(last), -1, 1)) end
			last = look
		end
		check(c.Wide and c.Hand and #c.Hand / 4 == #c.Data / 42 and turn > 1.5, name .. ": a lâmina gira " .. math.round(math.deg(turn)) .. " graus com a mão")
		local jump = false
		for i = 5, #c.Hand, 4 do
			if c.Hand[i] * c.Hand[i - 4] + c.Hand[i + 1] * c.Hand[i - 3] + c.Hand[i + 2] * c.Hand[i - 2] + c.Hand[i + 3] * c.Hand[i - 1] < 0 then jump = true end
		end
		check(not jump, name .. ": a espada não dá volta errada entre dois quadros")
		check(c.Time >= move.Time * 0.95 and c.Time <= move.Time + 0.3, name .. ": dura o tempo do golpe", c.Time .. " / " .. move.Time)
	end
end

-- 2. OS CORTES DO ARQUIVO
for i = 1, 3 do
	local m = RS.Modelos:FindFirstChild("CorteZoro" .. i)
	local scripts, on = 0, 0
	for _, d in ipairs(m and m:GetDescendants() or {}) do
		if d:IsA("LuaSourceContainer") then scripts += 1 end
		if d:IsA("ParticleEmitter") and d.Enabled then on += 1 end
	end
	check(m ~= nil and scripts == 0 and on == 0, "CorteZoro" .. i .. " está no jogo, sem script e sem partícula ligada sozinha", scripts .. " / " .. on)
end

-- 3. O CLIQUE DE VERDADE
local used = {}
local real = HeroMoves.clip
HeroMoves.clip = function(model, name, ...)
	local done = real(model, name, ...)
	if done and type(name) == "string" then used[name] = true end
	return done
end
local BOSS
local function stand()
	BOSS = nil
	for _ = 1, 40 do -- se o chefe caiu, espera ele voltar
		for _, m in ipairs(workspace.Enemies:GetChildren()) do
			if m:GetAttribute("EnemyId") == "BossImperador" and m:FindFirstChild("HumanoidRootPart") and m:GetAttribute("Alive") then BOSS = m end
		end
		if BOSS then break end
		SIM.run(5)
	end
	p.Character.Humanoid.Health = p.Character.Humanoid.MaxHealth
	local at = BOSS.HumanoidRootPart.Position
	SIM.teleport(p, at - V(1, 0, 0) * 9)
	local r = p.Character.HumanoidRootPart
	r.CFrame = CFrame.lookAt(r.Position, at)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(r.Position + V(-14, 7, 0), at)
	SIM.frames(2)
end
local fx = workspace:FindFirstChild("LocalFx")
local function cuts()
	local n = 0
	for _, d in ipairs(fx:GetChildren()) do
		if string.sub(d.Name, 1, 9) == "CorteZoro" then n += 1 end
	end
	return n
end
local function chain(who)
	DM.givePower(p, who) DM.equipPower(p, who)
	SIM.frames(300)
	table.clear(used)
	local most, hurt = 0, {}
	for step, move in ipairs(GameConfig.Chain) do
		stand()
		SIM.clearMessages(p)
		RS.Remotes.AttackRequest.OnServerEvent:Fire(p, BOSS)
		for _ = 1, math.ceil(math.max(move.Time + 0.05, 0.3) * 60) do
			SIM.frames(1)
			most = math.max(most, cuts())
		end
		hurt[step] = 0
		for _, m in ipairs(SIM.messages(p, "DamageIndicator")) do hurt[step] += m[2] end
	end
	return most, hurt
end
for _, o in ipairs({ { "Umbral", require(RS.Modules.VfxRubro).Clips }, { "Estuario", Espada.Clips }, { "Zenite", {} }, { "Moncao", Zoro.Clips } }) do
	local id, list = o[1], o[2]
	local most, hurt = chain(id)
	local n = 0
	for _, name in ipairs(list) do if used[name] then n += 1 end end
	if #list > 0 then
		check(n == #list, id .. ": os seis golpes usam a animação nova", n)
	else
		for name in pairs(used) do if string.find(name, "Espada") or string.find(name, "Zoro") then n += 1 end end
		check(n == 0, id .. ": quem luta com as mãos continua com os socos de antes", n)
	end
	local all = true
	for step = 1, 6 do all = all and hurt[step] > 0 end
	check(all, id .. ": os seis golpes tiram vida no servidor", table.concat(hurt, " "))
	check(if id == "Moncao" then most > 0 and most <= 15 else most == 0, id .. ": cortes verdes só no Zoro e reaproveitados", most)
end
-- as peças guardadas somem quando ninguém usa
SIM.frames(60 * 24)
check(cuts() == 0, "sem uso, as peças do corte são apagadas", cuts())
check(#(SIM.errors or {}) == 0, "nenhum erro no servidor nem no cliente", SIM.errors and SIM.errors[1])
print(string.format("RESULTADO: %d OK, %d FALHA", ok, bad))
