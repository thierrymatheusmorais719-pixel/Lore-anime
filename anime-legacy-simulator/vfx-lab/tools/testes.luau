-- Testes do laboratório. ARGS: "R6", "R15" (efeitos soltos) ou "jogo" (servidor + painel + rede).
local Vfx = game:GetService("ReplicatedStorage").Vfx
local Malhas, Tocador, Config, Relogio, Qualidade = require(Vfx.Malhas), require(Vfx.Tocador), require(Vfx.Config), require(Vfx.Relogio), require(Vfx.Qualidade)
local RunService, Lighting = game:GetService("RunService"), game:GetService("Lighting")
local bom, ruim = 0, 0
local function confere(ok, nome)
	if ok then
		bom += 1
	else
		ruim += 1
		print("FALHOU: " .. nome)
	end
end
local function acha(raiz, classe)
	local n = 0
	for _, d in ipairs(raiz:GetDescendants()) do
		n += if d.ClassName == classe then 1 else 0
	end
	return n
end
local function parado(m) -- maior giro que sobrou nas juntas
	local pior = 0
	for _, d in ipairs(m:GetDescendants()) do
		if d.ClassName == "Motor6D" then
			local x = { d.Transform:GetComponents() }
			pior = math.max(pior, math.acos(math.clamp((x[4] + x[8] + x[12] - 1) / 2, -1, 1)), d.Transform.Position.Magnitude)
		end
	end
	return pior
end

if ARGS == "semmalha" then -- a opção "Allow Mesh / Image APIs" desligada
	LAB.semMalhas = true
	SIM.setupClient(SIM.addPlayer("Teste", 1))
	Malhas.prepara()
	LAB.problemas = {} -- o aviso no Output é esperado
	local b = LAB.boneco("R6", CFrame.new(0, 3, 0))
	for id, f in pairs(Config.Efeitos) do
		local v = if f.Tipo == "Aura" then Tocador.veste(b, id, nil, true) else Tocador.toca(id, b, { meu = true })
		confere(v ~= nil, id .. " sem malhas")
		LAB.roda(3, 1 / 30)
		local grande = 0
		for _, d in ipairs(workspace.VfxVivos:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.9 and d.Size.X * d.Size.Y * d.Size.Z > 200 and d.Shape ~= Enum.PartType.Ball then
				grande += 1
			end
		end
		confere(grande == 0, id .. ": bloco gigante no lugar da malha")
		Tocador.paraTudo()
	end
	confere(#SIM.errors == 0, "erros: " .. tostring(SIM.errors[1]))
elseif ARGS ~= "jogo" then
	local player = SIM.addPlayer("Teste", 1)
	SIM.setupClient(player)
	player.Character:Destroy()
	Malhas.prepara()
	confere(Malhas.pronto(), "malhas prontas")
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(Vector3.new(9, 7, -15), Vector3.new(0, 3, 0))
	cam.CameraType = Enum.CameraType.Custom -- padrão do Roblox
	local tipoCam, campo, luz = cam.CameraType, cam.FieldOfView, #Lighting:GetChildren()
	local b = LAB.boneco(ARGS, CFrame.new(0, 3, 0))
	local filhos = #b:GetDescendants()
	local function limpo(nome)
		for _ = 1, 60 do -- o tremor da câmera pode durar até um segundo a mais que o efeito, depois se desliga
			if next(LAB.presos) then
				LAB.quadro(1 / 30)
			end
		end
		LAB.quadro(1 / 60)
		LAB.quadro(1 / 60)
		local n = Tocador.conta()
		confere(n.Efeitos == 0 and n.Pecas == 0 and n.Pontos == 0, nome .. ": sobrou peça " .. n.Pecas .. "/" .. n.Pontos)
		confere(Relogio.ativos() == 0, nome .. ": passo ligado")
		confere(LAB.conexoes(RunService.PreRender) == 0 and LAB.conexoes(RunService.PreSimulation) == 0, nome .. ": conexão ligada " .. LAB.conexoes(RunService.PreRender) .. "/" .. LAB.conexoes(RunService.PreSimulation))
		confere(#b:GetDescendants() == filhos, nome .. ": sobrou coisa no personagem")
		confere(parado(b) < 0.02, nome .. ": corpo ficou torto " .. string.format("%.3f", parado(b)))
		confere(cam.CameraType == tipoCam and math.abs(cam.FieldOfView - campo) < 0.01 and next(LAB.presos) == nil, nome .. ": câmera não voltou")
		confere(#Lighting:GetChildren() == luz, nome .. ": luz do mapa mudou")
	end
	for _, nivel in ipairs({ "Alta", "Media", "Baixa" }) do
		Qualidade.escolhe(nivel)
		for id, f in pairs(Config.Efeitos) do
			local nome = ARGS .. " " .. nivel .. " " .. id
			local function comeca(p)
				if f.Tipo == "Aura" then
					return Tocador.veste(b, id, p, true)
				end
				return Tocador.toca(id, b, { p = p, meu = true, alvo = Vector3.new(0, 3, -22) })
			end
			-- vida inteira
			LAB.pico = 0
			local maior, luzes = { Pecas = 0, Feixes = 0, Emissores = 0 }, 0
			local v = comeca({ Cores = f.Cores[if nivel == "Media" then 2 else 1].Lista })
			confere(v ~= nil, nome .. " não começou")
			local t = 0
			while v and not v.acabou() and t < 16 do
				LAB.roda(0.25, 1 / 30)
				t += 0.25
				local n = Tocador.conta()
				for k, x in pairs(maior) do
					maior[k] = math.max(x, n[k])
				end
				luzes = math.max(luzes, n.Luzes)
				if f.Tipo == "Aura" and t == 4 then
					Tocador.veste(b, nil)
				end
			end
			confere(v and v.acabou(), nome .. " não acabou")
			confere(luzes <= Qualidade.nivel().Luzes, nome .. ": luzes demais " .. luzes)
			confere(LAB.pico <= 260, nome .. ": partículas demais " .. LAB.pico)
			limpo(nome)
			if nivel ~= "Media" then
				print(string.format("CUSTO %s | %s | %s | peças %d | raios e feixes %d | emissores %d | luzes %d | partículas %d | %.1f s", id, nivel, ARGS, maior.Pecas, maior.Feixes, maior.Emissores, luzes, LAB.pico, t))
			end
			-- parar no meio, em vários momentos
			for _, q in ipairs({ 0.1, 0.9, 2.1 }) do
				v = comeca()
				LAB.roda(q, 1 / 30)
				Tocador.paraTudo()
				limpo(nome .. " parado em " .. q)
			end
		end
	end
	Qualidade.escolhe("Alta")
	-- trocar de aura muito rápido
	for i = 1, 12 do
		Tocador.veste(b, ({ "GelecaPop", "MantoEclipse", "SeisPecados" })[i % 3 + 1], nil, true)
		LAB.roda(0.1, 1 / 30)
	end
	confere(Tocador.aura(b) ~= nil and Tocador.aura(b).id == "GelecaPop", "a última aura fica")
	Tocador.veste(b, nil)
	LAB.roda(3, 1 / 30)
	limpo("troca rápida")
	-- personagem some no meio
	for id, f in pairs(Config.Efeitos) do
		local x = LAB.boneco(ARGS, CFrame.new(30, 3, 0))
		local v = if f.Tipo == "Aura" then Tocador.veste(x, id, nil, true) else Tocador.toca(id, x, { meu = true })
		LAB.roda(1.2, 1 / 30)
		x:Destroy()
		LAB.quadro(1 / 60)
		confere(v.acabou(), id .. ": continuou sem personagem")
	end
	limpo("personagem sumiu")
	-- passo que quebra não deixa lixo
	local v = Tocador.toca("FioDaMare", b, { meu = true })
	table.insert(v.ctx.passos, function()
		error("quebra de teste")
	end)
	LAB.quadro(1 / 60)
	confere(v.acabou(), "efeito quebrado saiu")
	LAB.problemas = {}
	limpo("efeito quebrado")
	-- estoque de malhas não cresce para sempre
	local function estoque()
		local n = 0
		for _, x in pairs(Malhas.estoque()) do
			n += if type(x) == "number" then x else #x
		end
		return n
	end
	local e1 = if type(Malhas.estoque()) == "table" then estoque() else Malhas.estoque()
	for _ = 1, 4 do
		Tocador.toca("MandibulaObsidiana", b, { meu = true })
		LAB.roda(6, 1 / 30)
	end
	local e2 = if type(Malhas.estoque()) == "table" then estoque() else Malhas.estoque()
	confere(e2 <= e1 + 5, "estoque cresceu " .. e1 .. " -> " .. e2)
	confere(#SIM.errors == 0, "erros: " .. tostring(SIM.errors[1]))
else
	local jogador = SIM.addPlayer("Ana", 1)
	local outro = SIM.addPlayer("Bia", 2)
	SIM.setupClient(jogador)
	local Players = game:GetService("Players")
	SIM.boxAll = true -- as caixas de dano olham os bonecos
	Players.CreateHumanoidModelFromDescriptionAsync = function(_, _, rig)
		local m = if rig.Name == "R15" then SIM.makeR15(1) else SIM.makeR6(1)
		m:FindFirstChildOfClass("Humanoid").HipHeight = if rig.Name == "R15" then 2 else 0
		return m
	end
	for _, p in ipairs({ jogador, outro }) do
		local antigo = p.Character
		local m = SIM.makeR6(1)
		m.Name = p.Name
		m.HumanoidRootPart.CFrame = CFrame.new(if p == outro then 12 else 0, 3, 0)
		m.Parent = workspace
		p.Character = m
		antigo:Destroy()
	end
	for _, s in ipairs(GAME.server) do
		SIM.runScript(s)
	end
	LAB.roda(0.2)
	for _, s in ipairs(GAME.client) do
		SIM.runScript(s)
	end
	LAB.roda(0.5)
	local bonecos = workspace:FindFirstChild("Bonecos")
	confere(bonecos and #bonecos:GetChildren() == 5, "cinco bonecos")
	local remoto = game:GetService("ReplicatedStorage"):FindFirstChild("VfxRemote")
	local gui = jogador:FindFirstChildOfClass("PlayerGui"):FindFirstChild("VfxPainel")
	confere(gui ~= nil, "painel na tela")
	confere(#SIM.errors == 0, "erros ao ligar: " .. tostring(SIM.errors[1]))
	local caixa = gui.Caixa
	local function linha(id)
		caixa.Lista:FindFirstChild(id).Activated:Fire()
	end
	local hum = bonecos["Alvo perto"]:FindFirstChildOfClass("Humanoid")
	linha("FioDaMare")
	confere(caixa.Toca.Text == "Tocar", "botão Tocar")
	caixa.Toca.Activated:Fire()
	LAB.roda(0.1)
	confere(Tocador.conta().Efeitos == 1, "golpe na tela")
	confere(#SIM.messages(outro, "VfxRemote") == 1, "o outro jogador recebeu o golpe uma vez")
	LAB.roda(2.6)
	confere(hum.Health == 500 - 36, "dano dos três cortes: " .. (500 - hum.Health))
	LAB.roda(4)
	confere(hum.Health == 500, "o alvo se curou")
	-- recarga no servidor
	SIM.clearMessages(outro)
	for _ = 1, 5 do
		remoto:FireServer("toca", "FioDaMare", nil, 1, 1)
	end
	LAB.roda(3)
	local n = 0
	for _, m in ipairs(SIM.messages(outro, "VfxRemote")) do
		n += if m[1] == "toca" then 1 else 0
	end
	confere(n == 1 and hum.Health == 500 - 36, "recarga segura cinco pedidos: " .. n .. " / dano " .. 500 - hum.Health)
	-- pedidos inválidos
	LAB.roda(4)
	SIM.clearMessages(outro)
	for _, x in ipairs({ { "toca", "NaoExiste" }, { "toca", 5 }, { "toca", "GelecaPop" }, { "toca" }, { "veste", "FioDaMare" }, { "veste", {} }, { 12 } }) do
		remoto:FireServer(table.unpack(x))
	end
	LAB.roda(1.5)
	remoto:FireServer("toca", "MandibulaObsidiana", Vector3.new(0 / 0, 0, 0), 0 / 0, "x")
	LAB.roda(7.5)
	confere(#SIM.errors == 0, "pedido inválido causou erro: " .. tostring(SIM.errors[1]))
	remoto:FireServer("toca", "MandibulaObsidiana", Vector3.new(0, 0, -900), 99, 99)
	LAB.roda(0.2)
	local ult = SIM.messages(outro, "VfxRemote")
	ult = ult[#ult]
	confere(ult and ult[1] == "toca" and ult[4].Magnitude < 60 and ult[5] == 2, "mira e cor presas no limite")
	LAB.roda(9)
	-- golpe longe pelo botão
	linha("MandibulaObsidiana")
	local longe = bonecos["Alvo longe"]:FindFirstChildOfClass("Humanoid")
	caixa.Toca.Activated:Fire()
	LAB.roda(3)
	confere(longe.Health == 500 - 44, "mandíbula no alvo longe: " .. 500 - longe.Health)
	LAB.roda(6)
	-- aura: servidor -> atributo -> desenho
	linha("MantoEclipse")
	confere(caixa.Toca.Text == "Vestir", "botão Vestir")
	caixa.Toca.Activated:Fire()
	LAB.roda(1)
	confere(jogador.Character:GetAttribute("Aura") == "MantoEclipse" and Tocador.aura(jogador.Character) ~= nil, "aura vestida")
	confere(caixa.Toca.Text == "Tirar", "botão Tirar")
	outro.Character:SetAttribute("AuraCor", 2)
	outro.Character:SetAttribute("Aura", "GelecaPop")
	LAB.roda(1)
	confere(Tocador.aura(outro.Character) ~= nil and Tocador.conta().Efeitos == 2, "aura do outro jogador")
	caixa.Toca.Activated:Fire()
	outro.Character:SetAttribute("Aura", nil)
	LAB.roda(3)
	confere(Tocador.conta().Efeitos == 0, "auras tiradas")
	-- controle deslizante
	local UIS = game:GetService("UserInputService")
	local barra = caixa.Lista:FindFirstChild("Tamanho")
	barra.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(50, 0, 0) })
	UIS.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(100, 0, 0) })
	UIS.InputEnded:Fire({ UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(100, 0, 0) })
	local achou = false
	for _, d in ipairs(caixa:GetDescendants()) do
		if d.ClassName == "TextBox" and string.find(d.Text, "Tamanho = 1.80", 1, true) then
			achou = true
		end
	end
	confere(achou, "controle de tamanho")
	UIS.InputBegan:Fire({ KeyCode = Enum.KeyCode.T, UserInputType = Enum.UserInputType.Keyboard }, false)
	LAB.roda(0.5)
	confere(Tocador.aura(jogador.Character) ~= nil and Tocador.aura(jogador.Character).ctx.e > 1.7, "tecla T e tamanho novo")
	UIS.InputBegan:Fire({ KeyCode = Enum.KeyCode.Y, UserInputType = Enum.UserInputType.Keyboard }, false)
	LAB.roda(2)
	confere(Tocador.conta().Efeitos == 0 and not jogador.Character:GetAttribute("Aura"), "tecla Y para tudo")
	confere(LAB.conexoes(RunService.PreRender) == 0, "sem conexão por quadro parada")
	confere(#SIM.errors == 0, "erros: " .. tostring(SIM.errors[1]))
end
for p in pairs(LAB.problemas) do
	ruim += 1
end
print(string.format("%s: %d certos, %d falhas", ARGS, bom, ruim))
