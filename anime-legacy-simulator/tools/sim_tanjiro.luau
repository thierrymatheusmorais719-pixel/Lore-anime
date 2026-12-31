-- Testes da CENA DO DESPERTAR DO TANJIRO (Estuario): peças do arquivo, câmera, rosto com a marca, corte de fogo, corpo protegido e limpeza. Servidor e cliente reais no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local p = SIM.addPlayer("Kamado", 823)
SIM.run(1)
local M, R = RS.Modules, RS.Remotes
local DM = require(SSS.Core.DataManager)
SIM.setupClient(p, 1600, 900)
local Cena, Dados = require(M.CenaTanjiro), require(M.TanjiroDados)
local Cine, GameConfig, Pecas = require(M.CameraCine), require(M.GameConfig), require(M.VfxPecas)
do -- corpo R6 completo, com braços e cabeça
	local old, body = p.Character, SIM.makeR6(1)
	body.Name, body.Parent = p.Name, workspace
	body:PivotTo(CFrame.new(old.HumanoidRootPart.Position))
	p.Character = body
	old:Destroy()
end
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "MoveClient" then SIM.runScript(s) end
end
SIM.run(2)

local R = RS.Remotes
print("ARQUIVO")
local shelf = RS.Modelos:FindFirstChild("Tanjiro")
check(shelf ~= nil, "as peças da cena chegaram")
local on, scripts = 0, 0
for _, d in ipairs(shelf:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then scripts += 1 end
end
check(scripts == 0, "nenhum script do arquivo entrou", scripts)
for _, name in ipairs({ "Aura", "Chao", "Fundo", "OlhosFechados", "OlhosAbertos", "Respira", "Explosao", "CorteFogo", "CorteBrasa", "Faixa" }) do
	check(shelf:FindFirstChild(name) ~= nil and Dados.Lugar[name] ~= nil, name .. ": tem peça e lugar")
end
check(#Dados.Cortes[1].fila == 16 and #Dados.Cortes[2].fila == 16 and #Dados.Faixa.fila > 1, "os desenhos em fila do corte vieram inteiros", #Dados.Faixa.fila)
check(#Dados.Cena.camera == 232 * 8, "câmera quadro a quadro", #Dados.Cena.camera / 8)
check(math.abs(Cena.Time - GameConfig.Awakening.Cenas.Estuario) < 0.01, "a cena dura o mesmo no servidor e no cliente")
check(math.abs(Cena.mix({ { 0, 40 }, { 60, 35 }, { 67, 80 } }, 63.5) - 57.5) < 0.01, "a conta das curvas")
local shots = Cena.shots(CFrame.new(0, 0, 0))
local _, _, fov0 = shots[1].Move(0)
local _, _, fov1 = shots[1].Move(67 / 60 / Cena.Time)
check(math.abs(fov0 - 40) < 0.5 and math.abs(fov1 - 80) < 1.5, "a abertura da lente é a do arquivo", fov0 .. " / " .. fov1)

DM.givePower(p, "Estuario") DM.equipPower(p, "Estuario")
SIM.run(2)
local char = p.Character
local root, head, hum = char.HumanoidRootPart, char:FindFirstChild("Head"), char:FindFirstChildOfClass("Humanoid")
local home, EAST = root.Position, V(1, 0, 0)
local folder, foes = require(M.Vfx).kit.folder(), workspace.Enemies
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
hum.MaxHealth, hum.Health = 1e7, 1e7
local function wake()
	root.CFrame = CFrame.lookAt(home, home + EAST)
	for _ = 1, 400 do -- enche a energia batendo
		if (p:GetAttribute("Energy") or 0) >= GameConfig.Awakening.MaxEnergy then break end
		local m
		for _, e in ipairs(foes:GetChildren()) do
			local h = e:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 and e.PrimaryPart then m = e break end
		end
		if not m then break end
		m.PrimaryPart.CFrame = CFrame.new(home + EAST * 4)
		R.AttackRequest:FireServer(m)
		SIM.frames(24)
	end
	SIM.run(1)
	root.CFrame = CFrame.lookAt(home, home + EAST)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(home + V(9, 5, 0), home)
	R.AwakenRequest:FireServer()
end
local function has(name) return folder:FindFirstChild(name) ~= nil end
local Lighting = game:GetService("Lighting")

print("CENA")
wake()
SIM.frames(12)
check(p:GetAttribute("Awakened") == true, "despertou")
check(char:GetAttribute("EmCena") == true and Cine.Active, "a cena toma a câmera")
check(has("OlhosFechados") and has("Fundo") and not has("OlhosAbertos"), "começa de olhos fechados, no fundo preto")
local screen = p.PlayerGui:FindFirstChild("TelaDoTanjiro")
check(screen ~= nil and Lighting:FindFirstChild("CorDoTanjiro") ~= nil, "escuro, borda e cores só na tela dele")
local text = 0
for _, d in ipairs(screen and screen:GetDescendants() or {}) do if d:IsA("TextLabel") then text += 1 end end
check(text == 0, "nenhum texto na cena")
local weld = folder:FindFirstChild("OlhosFechados"):FindFirstChildOfClass("Weld")
check(weld ~= nil and weld.Part0 == head, "o rosto anda junto com a cabeça")
SIM.frames(60)
check(has("OlhosAbertos") and not has("OlhosFechados") and not has("Fundo"), "os olhos abrem com a marca e o fundo some")
check(has("Aura") and has("Chao"), "a aura sobe do chão")
local lit = 0
for _, d in ipairs(folder.Aura:GetDescendants()) do if d:IsA("ParticleEmitter") and d.Enabled then lit += 1 end end
check(lit >= 10, "as partículas da aura estão ligadas", lit)
SIM.frames(44)
lit = 0
for _, d in ipairs(folder.Aura:GetDescendants()) do if d:IsA("ParticleEmitter") and d.Enabled then lit += 1 end end
check(lit == 0, "e desligam no quadro do arquivo", lit)
SIM.frames(16)
check(has("Explosao") and has("CorteFogo") and has("CorteBrasa") and has("Faixa"), "o corte de fogo sai")
local first = folder.CorteFogo:FindFirstChildOfClass("Decal").Texture
SIM.frames(8)
check(has("CorteFogo") and folder.CorteFogo:FindFirstChildOfClass("Decal").Texture ~= first, "os desenhos do corte passam em fila")
SIM.frames(40)
check(not has("CorteFogo") and not has("Faixa"), "o corte some depressa")
SIM.run(2)
check(not Cine.Active and char:GetAttribute("EmCena") == nil and p.PlayerGui:FindFirstChild("TelaDoTanjiro") == nil and Lighting:FindFirstChild("CorDoTanjiro") == nil, "a câmera e as cores voltam")
SIM.run(3)
check(has("OlhosAbertos") and not has("Aura") and not has("Chao") and not has("Respira") and not has("Explosao"), "só o rosto com a marca continua")
SIM.run(58)
check(p:GetAttribute("Awakened") ~= true and not has("OlhosAbertos"), "no fim do Despertar o rosto dele volta")

print("CENA INTERROMPIDA")
SIM.run(8)
wake()
SIM.frames(80)
check(p:GetAttribute("Awakened") == true and has("OlhosAbertos"), "despertou de novo")
p:SetAttribute("Awakened", false)
SIM.run(1)
check(not has("OlhosAbertos") and not has("Aura") and p.PlayerGui:FindFirstChild("TelaDoTanjiro") == nil and Lighting:FindFirstChild("CorDoTanjiro") == nil, "acabou no meio: tudo se apaga")
SIM.run(4)
check(Pecas.count() == 0, "nenhuma peça fica viva", Pecas.count())
check(#SIM.errors == 0, "nenhum erro de script", SIM.errors[1])
print(string.format("RESULT %d OK, %d falhas", ok, bad))
