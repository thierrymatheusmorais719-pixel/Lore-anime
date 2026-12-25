-- COM PODERES APOSENTADOS
-- Testes do peso dos golpes: efeitos desenhados, quadros de impacto, pausa e rastro das mãos, com o cliente REAL no simulador.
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
local M, V = RS.Modules, Vector3.new
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(1)
local p = SIM.addPlayer("Peso", 911)
SIM.run(1)
workspace.Raycast = function(_, from, dir) -- chão liso, sem paredes
	return if dir.Y < 0 then { Distance = from.Y, Position = V(from.X, 0, from.Z), Normal = V(0, 1, 0), Instance = workspace.Islands, Material = Enum.Material.Grass } else nil
end
SIM.setupClient(p, 1600, 900)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
for _, n in ipairs({ "MountRequest", "CrewRequest", "CrewEffect", "BoatRequest", "AssignStat" }) do
	DM.remote(n, "RemoteEvent")
end
local me = p.Character
if not me or not me:FindFirstChild("RightHand") then
	me = SIM.makeR15(1)
	me.Name, me.Parent = "Peso", workspace
	p.Character = me
end
me:PivotTo(CFrame.new(0, 3, 0))
local foe = SIM.makeR15(1)
foe.Name, foe.Parent = "Alvo", workspace.Enemies
foe:PivotTo(CFrame.new(0, 3, -5))
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(120)
workspace.CurrentCamera.CFrame = CFrame.lookAt(V(9, 6, 9), V(0, 3, 0))
local Flip, Quadros, Pausa, Moves = require(M.VfxFlip), require(M.ImpactFrames), require(M.HitStop), require(M.HeroMoves)
local fire = RS.Remotes.PowerEffect
local function gui()
	return p.PlayerGui:FindFirstChild("ImpactFrames")
end
local function clean()
	SIM.frames(300)
end
local function panels(send, frames)
	local seen, last, bodies = 0, nil, 0
	send()
	for _ = 1, frames do
		SIM.frames(1)
		local g = gui()
		local f = g and g.Enabled and g:FindFirstChild("ImpactPanel")
		if f and f ~= last then
			last, seen = f, seen + 1
			local n = 0
			for _, h in ipairs(g:GetChildren()) do
				if h.ClassName == "Highlight" and h.Enabled and h.Adornee then
					n += 1
				end
			end
			bodies = math.max(bodies, n)
		end
	end
	return seen, bodies
end

print("DESENHOS")
check(Flip.ready(), "as três folhas viram imagem")
for _, name in ipairs({ "Estouro", "Fumaca", "Faisca" }) do
	check(Flip.play(name, V(0, 3, -4), { Size = 4, Color = Color3.new(1, 0, 0), Life = 0.3 }), name .. " aparece")
end
check(Flip.active() == 3, "três desenhos ativos", Flip.active())
clean()
check(Flip.active() == 0, "todos somem", Flip.active())
for _ = 1, 90 do
	Flip.play("Fumaca", V(0, 3, -4), { Size = 4, Color = Color3.new(1, 1, 1), Life = 0.5 })
end
check(Flip.active() == Flip.Max, "nunca passa do limite", Flip.active())
clean()
p:SetAttribute("FxLow", true)
for _ = 1, 90 do
	Flip.play("Fumaca", V(0, 3, -4), { Size = 4, Color = Color3.new(1, 1, 1), Life = 0.5 })
end
check(Flip.active() == Flip.MaxLow, "aparelho fraco usa menos", Flip.active())
p:SetAttribute("FxLow", nil)
clean()

print("QUADROS DE IMPACTO")
local AHEAD = V(0, 0, -1)
local SHOTS = {
	{ "Supernova (V do fogo)", "ImperadorChamas", "Supernova", V(0, 3, 0), AHEAD, 44, 1.3 },
	{ "Vermelho", "InfinitoCeleste", "Repulsao", V(0, 3, 0), V(0, 0, -30) },
	{ "Fuga", "CeifaLunar", "Lanterna", V(0, 3, 0), V(0, 0, -30) },
	{ "Finalização", "ImperadorChamas", "Finish", V(0, 3, -5), foe },
	{ "Golpe final", "ImperadorChamas", "Ultimate", V(0, 3, 0), AHEAD },
	{ "Rugido", "BestaInterior", "RugidoBesta", V(0, 3, 0), AHEAD, 44, 0.5 },
}
for _, s in ipairs(SHOTS) do
	local n, bodies = panels(function()
		fire:FireClient(p, p, table.unpack(s, 2, 7))
	end, 260)
	check(n >= 1 and n <= 3, s[1] .. ": de 1 a 3 quadros", n)
	check(bodies >= 1, s[1] .. ": silhueta dos corpos", bodies)
	check(not gui().Enabled and workspace:FindFirstChild("FolhaDeImpacto") == nil, s[1] .. ": a tela volta ao normal")
	clean()
end
local count = Quadros.Count
for _ = 1, 30 do -- pedidos sem parar durante 1 segundo
	Quadros.strike(V(0, 3, -4), Color3.new(1, 0, 0), 3)
	SIM.frames(2)
end
check(Quadros.Count - count <= 2, "nunca vira pisca-pisca", Quadros.Count - count)
clean()
p:SetAttribute("Shake", "Zero")
local none = panels(function()
	fire:FireClient(p, p, "ImperadorChamas", "Finish", V(0, 3, -5), foe)
end, 90)
check(none == 0, "tremor desligado: nenhum quadro", none)
p:SetAttribute("Shake", nil)
clean()
local other = SIM.addPlayer("Outro", 912)
SIM.frames(30)
none = panels(function()
	fire:FireClient(p, other, "InfinitoCeleste", "Repulsao", V(0, 3, 0), V(0, 0, -30))
end, 200)
check(none == 0, "golpe de outra pessoa não toma a sua tela", none)
clean()

print("PAUSA E RASTRO")
RS.Remotes.DamageIndicator:FireClient(p, V(0, 5, -5), 90, "hit", false, foe, V(0, 3, -5), "Heavy")
SIM.frames(1)
check(Pausa.since(me) ~= nil and Pausa.since(foe) ~= nil, "quem bate e quem apanha param juntos")
check(Pausa.tremble(foe) ~= nil and Pausa.tremble(me) == nil, "só quem apanha vibra")
SIM.frames(20)
check(Pausa.since(me) == nil and Pausa.since(foe) == nil, "os dois se soltam")
local stuck = 0
for _ = 1, 60 do -- chuva de golpes: não pode prender para sempre
	Pausa.freeze(foe, 0.1, 0.1)
	SIM.frames(1)
	stuck = if Pausa.since(foe) then stuck + 1 else 0
end
check(Pausa.Longest <= 0.16, "a pausa mais longa é curta", Pausa.Longest)
SIM.frames(20)
check(Pausa.since(foe) == nil, "depois da chuva de golpes o corpo se solta")
local function trailing(limb)
	for _, t in ipairs(me[limb]:GetChildren()) do
		if t.ClassName == "Trail" and t.Enabled then
			return true
		end
	end
	return false
end
for _, s in ipairs({ SHOTS[1], SHOTS[2], SHOTS[3] }) do
	fire:FireClient(p, p, table.unpack(s, 2, 7))
	SIM.frames(6)
	check(trailing("RightHand") and trailing("LeftHand"), s[1] .. ": as mãos riscam o ar")
	SIM.frames(200)
end
SIM.frames(300)
check(not trailing("RightHand") and not trailing("LeftHand"), "o rastro apaga no fim")
local n = 0
for _, t in ipairs(me.RightHand:GetChildren()) do
	n += if t.ClassName == "Trail" then 1 else 0
end
check(n == 2, "o rastro é reaproveitado", n)

print(string.format("RESULTADO: %d OK, %d falhas, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. tostring(e))
end
