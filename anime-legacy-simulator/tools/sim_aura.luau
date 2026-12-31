-- Testes da aura do Despertar com o servidor e o cliente REAIS: ninguém tem aura fora do Despertar, ela nasce, acompanha e some inteira.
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
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(1)
local p, other = SIM.addPlayer("Desperto", 921), SIM.addPlayer("Vizinho", 922)
SIM.run(1)
local function glow(who)
	local n = 0
	for _, d in ipairs(who.Character:GetDescendants()) do
		n += if d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("PointLight") then 1 else 0
	end
	return n
end
local worst = 0
for _, power in ipairs(GameConfig.Powers) do
	DM.givePower(p, power.Id)
	RS.Remotes.EquipPower.OnServerEvent:Fire(p, power.Id)
	SIM.run(0.6)
	worst = math.max(worst, glow(p))
end
check(worst == 0, "nenhum poder equipado põe fogo, luz ou contorno no corpo", worst)
SIM.setupClient(p, 1600, 900)
for i, who in ipairs({ p, other }) do -- corpo completo, com cabeça: a aura some quando a câmera entra nela
	local body = SIM.makeR6(i)
	body.Name, body.Parent = who.Name, workspace
	body:PivotTo(CFrame.new(i * 12, 3, 0))
	who.Character = body
end
local Flip = require(RS.Modules.VfxFlip)
Flip.start(workspace)
for _, s in ipairs(GAME.client) do
	if s.Name == "AuraClient" then
		SIM.runScript(s)
	end
end
SIM.frames(60)
local function auras()
	local n, shown = 0, 0
	for _, d in ipairs(workspace.Auras:GetChildren()) do
		if d.Name == "Quadro" then
			n += 1
			shown += if d.Enabled then 1 else 0
		end
	end
	return n, shown
end
workspace.CurrentCamera.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position + Vector3.new(0, 3, 14), p.Character.HumanoidRootPart.Position)
-- quem está no pacote de auras do dono do jogo
local Pack = require(RS.Modules.VfxAuraPack)
local function pack(who)
	for _, f in ipairs(workspace.Auras:GetChildren()) do
		if f.Name == "AuraDoPacote" then
			for _, w in ipairs(f:GetDescendants()) do
				if w:IsA("Weld") and w.Part0.Parent == who.Character then
					return f
				end
			end
		end
	end
	return nil
end
local function census(f)
	local n, live, alive, lost = 0, 0, 0, 0
	for _, d in ipairs(f and f:GetDescendants() or {}) do
		if d:IsA("ParticleEmitter") then
			n += 1
			live += if d.Enabled then 1 else 0
			alive += d.Rate * d.Lifetime.Max
		elseif d:IsA("BasePart") then
			local w = d:FindFirstChildWhichIsA("Weld")
			lost += if w and w.Part1 == d and w.Part0 and not d.Anchored and not d.CanCollide and d.Transparency == 1 then 0 else 1
		end
	end
	return n, live, alive, lost
end
local FIGHTERS = { "Vendaval", "ArcoVoltaico", "Umbral", "Moncao", "MolaRubra", "RastroSolar", "Fornalha", "Zenite", "Estuario", "Paralaxe", "Ruptura", "Penumbra", "Trovoada", "Miragem", "Corvos", "GuerraIndigo" }
local missing, heavy, loose, off, twice, most = {}, {}, 0, 0, 0, 0
p:SetAttribute("Awakened", true)
for _, id in ipairs(FIGHTERS) do -- troca de personagem ainda desperto: sai uma aura e entra a outra
	p:SetAttribute("EquippedPower", id)
	SIM.frames(3)
	local f = pack(p)
	local total, live, alive, lost = census(f)
	if total == 0 then
		table.insert(missing, id)
	end
	if alive > Pack.Max * 1.25 then
		table.insert(heavy, id .. " " .. math.floor(alive))
	end
	most = math.max(most, alive)
	loose += lost
	off += total - live
	twice += #workspace.Auras:GetChildren() - 1
end
check(#missing == 0, "os 16 personagens de anime têm a aura do pacote", table.concat(missing, ", "))
check(#heavy == 0, string.format("nenhuma passa do limite de partículas (a mais cheia: %d)", most), table.concat(heavy, ", "))
check(loose == 0, "toda peça da aura está presa num membro, invisível e sem colisão", loose)
check(off == 0 and twice == 0, "tudo ligado e só uma aura por vez", off .. "/" .. twice)
p:SetAttribute("EquippedPower", "Umbral")
SIM.frames(3)
p.Character:SetAttribute("EmCena", true)
SIM.frames(3)
check(select(2, census(pack(p))) == 0, "durante a cena do Bankai a aura fica apagada")
p.Character:SetAttribute("EmCena", nil)
SIM.frames(3)
check(select(2, census(pack(p))) > 0, "a cena acabou: a aura amarela acende")
p.Character.Head.LocalTransparencyModifier = 1
SIM.frames(2)
check(select(2, census(pack(p))) == 0, "a do pacote também some em primeira pessoa")
p.Character.Head.LocalTransparencyModifier = 0
SIM.frames(2)
local Graphics = require(RS.Modules.Graphics)
local before, was = select(3, census(pack(p))), Graphics.Current.Effects
Graphics.Current.Effects = 0.4
SIM.frames(2)
check(select(3, census(pack(p))) < before * 0.75, "gráfico baixo: menos partículas", select(3, census(pack(p))) .. " de " .. before)
Graphics.Current.Effects = was
p:SetAttribute("Awakened", false)
SIM.frames(3)
check(select(2, census(pack(p))) == 0, "acabou o Despertar: para de soltar partículas na hora")
SIM.frames(240)
check(#workspace.Auras:GetChildren() == 0, "e a aura do pacote é apagada", #workspace.Auras:GetChildren())
p:SetAttribute("EquippedPower", "Nenhum") -- quem não está no pacote continua com a aura desenhada
other:SetAttribute("EquippedPower", "Nenhum")
check(Flip.sheet("Aura") ~= nil, "a folha da aura carrega")
check(#workspace.Auras:GetChildren() == 0, "parado no jogo: nenhuma aura", #workspace.Auras:GetChildren())
p:SetAttribute("Awakened", true)
SIM.frames(30)
local n, shown = auras()
check(n == 3 and shown == 3, "desperto: três camadas desenhadas", n .. "/" .. shown)
local gui = workspace.Auras:FindFirstChild("Quadro")
local seen, count = {}, 0
for _ = 1, 60 do
	SIM.frames(1)
	local o = gui:GetChildren()[1].ImageRectOffset
	local key = o.X .. "," .. o.Y
	if not seen[key] then
		seen[key] = true
		count += 1
	end
end
check(count == 8, "a chama passa pelos oito desenhos", count)
check(gui.Adornee == p.Character.HumanoidRootPart, "presa no corpo de quem despertou")
p.Character.Head.LocalTransparencyModifier = 1
SIM.frames(2)
check(select(2, auras()) == 0, "em primeira pessoa ela não tapa a tela")
p.Character.Head.LocalTransparencyModifier = 0
other:SetAttribute("Awakened", true)
SIM.frames(30)
check(select(1, auras()) == 6, "os outros jogadores despertos também têm", select(1, auras()))
other:SetAttribute("Awakened", false)
p:SetAttribute("Awakened", false)
SIM.frames(60)
check(#workspace.Auras:GetChildren() == 0 and glow(p) == 0, "o Despertar acabou: não sobra nada", #workspace.Auras:GetChildren() .. "/" .. glow(p))
print(string.format("RESULTADO AURA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO " .. tostring(e))
end
