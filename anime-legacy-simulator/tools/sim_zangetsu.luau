-- Testes do Ichigo segurando a Zangetsu (ichigo_stuff.rbxm do dono do jogo): parado, andar, correr, de lado, sacar, e nada disso no Bankai nem em outro lutador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (if extra ~= nil then "  (" .. tostring(extra) .. ")" else "")) end
end
local V, CF = Vector3.new, CFrame.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local M = RS.Modules
SIM.groundPlanes = { { y = 0, center = V(0, 0, 0), radius = 5000 } }
local DM = require(SSS.Core.DataManager)
for _, n in ipairs({ "PowerEffect", "DashRequest", "ManobraRequest", "AirJumpRequest", "BlockRequest" }) do DM.remote(n, "RemoteEvent") end
if not workspace:FindFirstChild("Enemies") then local f = Instance.new("Folder") f.Name, f.Parent = "Enemies", workspace end
local function put(p, x)
	local c = SIM.makeR6(1)
	c.Name, c.Parent = p.Name, workspace
	c:PivotTo(CF(x, 3, 0))
	c.Humanoid.MaxHealth, c.Humanoid.Health = 100, 100
	c.Humanoid.FloorMaterial = Enum.Material.Grass
	c.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, 0)
	p.Character = c
	p.CharacterAdded:Fire(c)
	return c
end
local p, q = SIM.addPlayer("Ana", 21), SIM.addPlayer("Beto", 22)
p.CharacterRemoving, q.CharacterRemoving = SIM.Signal(), SIM.Signal()
SIM.setupClient(p, 1600, 900)
workspace.CurrentCamera.CFrame = CF(0, 8, 20)
local me, other = put(p, 0), put(q, 12)
for _, s in ipairs(GAME.client) do
	if s.Name == "AnimacaoR6" or s.Name == "MoveClient" then SIM.runScript(s) end
end
SIM.frames(20)
local A = M.AnimationSystem
local Controller, Library, Adapter, Espada, Hero = require(A.R6AnimationController), require(A.ProceduralPoseLibrary), require(A.R6RigAdapter), require(M.Espada), require(M.HeroMoves)
local Config, GameConfig = require(A.AnimationConfig), require(M.GameConfig)
local saw = {}
local clip = Hero.clip
Hero.clip = function(model, names, ...) table.insert(saw, if type(names) == "table" then names[1] else names) return clip(model, names, ...) end
Espada.start()
local function walk(model, x, z, n)
	for _ = 1, n do
		model.HumanoidRootPart.AssemblyLinearVelocity = V(x, 0, z)
		SIM.frames(1)
	end
end
-- menor diferença entre o braço da espada (posição, giro e punho) e o clipe em qualquer instante dele
local function near(model, name)
	local b, best, at = Controller.Actors[model].body, 9, 0
	for i = 0, 200 do
		local c = Library.body(name, i / 200, Adapter.body())
		local d = 0
		for _, k in ipairs({ "RA", "RH" }) do
			for _, corner in ipairs({ V(0.5, -1, 0), V(0, 1, 0.5), V(0, 0, -3) }) do d = math.max(d, (b[k] * corner - c[k] * corner).Magnitude) end
		end
		if d < best then best, at = d, i / 200 end
	end
	return best, at
end
print("PACOTE")
for _, n in ipairs({ "ZangetsuParado", "ZangetsuAnda", "ZangetsuCorre", "ZangetsuSaca" }) do
	local c = Library.Clips[n]
	local r = c and c.Count + 1
	check(c and #c.Data == r * 42 and #c.Hand == r * 4 and #c.Grip == r * 3, n .. ": todos os quadros do corpo, do giro e do lugar do cabo")
end
print("ICHIGO")
walk(me, 0, 0, 90)
check(near(me, "ZangetsuParado") > 0.3, "sem o Ichigo, o parado é o de todos", near(me, "ZangetsuParado"))
p:SetAttribute("EquippedPower", "Umbral")
SIM.frames(8)
check(saw[#saw] == "ZangetsuSaca", "ao virar Ichigo ele saca a espada", saw[#saw])
check(Espada.has(me), "e a espada está na mão")
check(near(me, "ZangetsuSaca") < 0.9, "a mão segue a animação de sacar", near(me, "ZangetsuSaca"))
SIM.frames(120)
local d, a1 = near(me, "ZangetsuParado")
check(d < 0.2, "parado: segura a Zangetsu como no arquivo", d)
Controller.combat(me, 5) SIM.frames(60)
check(near(me, "ZangetsuParado") < 0.2, "em guarda continua segurando", near(me, "ZangetsuParado"))
Controller.combat(me, 0)
walk(me, 0, -4, 90)
check(near(me, "ZangetsuAnda") < 0.25, "andando: a animação de andar dele", near(me, "ZangetsuAnda"))
local seen, last, turns = {}, nil, 0
for _ = 1, 100 do walk(me, 0, -4, 1) local _, u = near(me, "ZangetsuAnda") if last and u < last - 0.5 then turns += 1 end last = u end
check(turns >= 1 and turns <= 3, "a passada dá a volta sem travar", turns)
walk(me, 0, -16, 90)
check(near(me, "ZangetsuCorre") < 0.3, "na velocidade normal: a corrida dele", near(me, "ZangetsuCorre"))
walk(me, 0, -28, 90)
check(near(me, "ZangetsuCorre") < 0.3, "na corrida rápida: a corrida dele", near(me, "ZangetsuCorre"))
walk(me, 12, 0, 120)
check(near(me, "ZangetsuAnda") < 0.4, "de lado, o braço da espada não solta", near(me, "ZangetsuAnda"))
walk(me, 0, 10, 120)
check(near(me, "ZangetsuAnda") < 0.4, "de costas também", near(me, "ZangetsuAnda"))
-- nenhum salto entre quadros ao mudar de velocidade
local jump, was = 0, nil
for f = 1, 400 do
	walk(me, 0, -(({ 0, 16, 28, 4, 0 })[math.floor((f - 1) / 80) + 1]), 1)
	local now = Controller.Actors[me].body.RA * V(0, -1, 0)
	if was then jump = math.max(jump, (now - was).Magnitude) end
	was = now
end
check(jump < 0.75, "a mão não dá salto ao arrancar, correr e parar", jump)
print("GOLPES E BANKAI")
walk(me, 0, 0, 60)
Hero.clip(me, "IchigoGetsuga", nil, true) SIM.frames(40)
check(near(me, "ZangetsuParado") > 0.4, "o golpe passa por cima", near(me, "ZangetsuParado"))
SIM.frames(260)
check(near(me, "ZangetsuParado") < 0.2, "e depois dele volta a segurar", near(me, "ZangetsuParado"))
local before = #saw
p:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + GameConfig.awakenTime("Umbral") - GameConfig.Awakening.BankaiScene)
p:SetAttribute("Awakened", true) SIM.frames(120)
check(#saw == before and near(me, "ZangetsuParado") > 0.3, "no Bankai, nada muda: parado de antes e sem sacar", near(me, "ZangetsuParado"))
walk(me, 0, -16, 90)
check(near(me, "ZangetsuCorre") > 0.3, "no Bankai a corrida é a de antes", near(me, "ZangetsuCorre"))
p:SetAttribute("Awakened", false) walk(me, 0, 0, 150)
check(saw[#saw] == "ZangetsuSaca" and near(me, "ZangetsuParado") < 0.2, "acabou o Bankai: saca a Zangetsu e volta a segurar", near(me, "ZangetsuParado"))
print("OS OUTROS")
q:SetAttribute("EquippedPower", "Moncao") walk(other, 0, -16, 90)
check(near(other, "ZangetsuCorre") > 0.3, "outro espadachim corre como antes", near(other, "ZangetsuCorre"))
q:SetAttribute("EquippedPower", "Umbral") walk(other, 0, -16, 120)
check(near(other, "ZangetsuCorre") < 0.3, "o Ichigo de outro jogador também aparece assim", near(other, "ZangetsuCorre"))
p:SetAttribute("EquippedPower", "Moncao") walk(me, 0, 0, 120)
check(near(me, "ZangetsuParado") > 0.3, "trocou de lutador: volta o parado de todos")
local n = 0
for _, x in ipairs(me:GetChildren()) do if x.Name == "Katana" then n += 1 end end
check(n == 1, "uma espada só na mão", n)
check(#SIM.errors == 0, "nenhum erro de script", SIM.errors[1])
print(string.format("RESULTADO ZANGETSU: %d OK, %d FALHAS", ok, bad))
