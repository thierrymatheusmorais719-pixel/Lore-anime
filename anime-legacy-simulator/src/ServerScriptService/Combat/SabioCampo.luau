--!strict
-- SabioCampo (ModuleScript) — ServerScriptService > Combat > SabioCampo
-- OS MODOS do Vendaval, regras do SERVIDOR: o Modo Sábio (tecla Y, GameConfig.ModoSabio), o Modo Rikudou (tecla P, GameConfig.ModoRikudou) e as Quatro Caudas (tecla 4,
-- GameConfig.ModoQuatroCaudas). Em todos ele fica parado juntando
-- energia e o modo começa; cair no meio cancela. Só um fica ligado: começar o outro troca. A tecla G chama o gigante do modo (Gamabunta ou Kurama), com as regras do GuardiaoCampo.
-- Publica no Player, com o nome do modo na frente (Sabio, Rikudou ou QuatroCaudas): <modo>Carga (hora do servidor em que a energia fica pronta; 0 = não está juntando), <modo> (ligado?) e
-- <modo>Until (quando acaba). O desenho é do SabioCliente.

local Players = game:GetService("Players")
local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("GameConfig"))
local DataManager = require(game:GetService("ServerScriptService"):WaitForChild("Core"):WaitForChild("DataManager"))
local GuardiaoCampo = require(script.Parent:WaitForChild("GuardiaoCampo"))
local OWNER = "Vendaval"

local SabioCampo = {}
export type Tools = { root: (player: Player) -> BasePart?, hold: (player: Player, root: BasePart, dir: Vector3, time: number) -> () }
type Field = { mode: string, tech: GameConfig.Technique, ready: number, finish: number, root: BasePart, on: boolean, shield: ForceField? }
local tools: Tools
local fields: { [Player]: Field } = {}

function SabioCampo.start(given: Tools)
	tools = given
end
-- quanto o dano cresce (1 = nada)
function SabioCampo.bonus(player: Player): number
	local f = fields[player]
	return if f and f.on then f.tech.DamageMultiplier else 1
end
-- tira a proteção da cena
local function bare(f: Field)
	if f.shield then
		f.shield:Destroy()
		f.shield = nil
	end
end
function SabioCampo.leave(player: Player)
	local f = fields[player]
	if f then
		bare(f)
		fields[player] = nil
		if player.Parent then
			player:SetAttribute(f.mode .. "Carga", 0)
			player:SetAttribute(f.mode .. "Until", 0)
			player:SetAttribute(f.mode, false)
		end
	end
end

-- as duas devolvem (saiu?, espera): com `espera` a recarga é só essa, e não a da ficha
function SabioCampo.sage(player: Player, _power: any, tech: GameConfig.Technique, root: BasePart, dir: Vector3): (boolean, number?)
	local f, mode = fields[player], GameConfig.Modos[tech.Id]
	if f and (f.mode == mode or not f.on) then
		DataManager.notify(player, f.tech.Name .. (if f.on then " já está ligado" else " está começando"), f.tech.Color)
		return true, 1
	end
	if root.Anchored then
		return true, 0.6
	end
	SabioCampo.leave(player) -- o outro modo dá lugar a este
	local now = os.clock()
	local shield: ForceField? = nil
	if tech.Shielded then -- a transformação é uma cena longa, sem poder andar nem se defender: ninguém o machuca (nem ele bate) até ela acabar
		local veil = Instance.new("ForceField")
		veil.Name, veil.Visible = "CenaProtegida", false
		veil.Parent = root.Parent
		game:GetService("Debris"):AddItem(veil, tech.Charge + 1)
		shield = veil
	end
	fields[player] = { shield = shield, mode = mode, tech = tech, ready = now + tech.Charge, finish = now + tech.Charge + tech.Duration, root = root, on = false }
	player:SetAttribute(mode .. "Carga", workspace:GetServerTimeNow() + tech.Charge)
	tools.hold(player, root, dir, tech.Charge)
	return true, nil
end
function SabioCampo.toad(player: Player, _power: any, tech: GameConfig.Technique, root: BasePart, _dir: Vector3): (boolean, number?)
	local f = fields[player]
	local rule = GameConfig.Guardioes[tech.Id]
	if not f or not f.on or f.mode ~= rule.Needs then
		for id, mode in pairs(GameConfig.Modos) do
			if mode == rule.Needs then
				local wanted = (GameConfig :: any)[id] :: GameConfig.Technique
				DataManager.notify(player, "Ligue o " .. wanted.Name .. " primeiro (tecla " .. wanted.Key.Name .. ")", tech.Color)
			end
		end
		return true, 0.6
	elseif GuardiaoCampo.active(player) then
		return true, 0.6
	end
	local time = math.min(tech.Duration, f.finish - os.clock())
	if time < tech.Charge + 3 then -- não daria tempo de lutar com ele: não gasta a recarga
		DataManager.notify(player, f.tech.Name .. " já está acabando", tech.Color)
		return true, 0.6
	end
	GuardiaoCampo.call(player, tech.Id, root, time)
	return true, nil
end

function SabioCampo.step(now: number)
	for player, f in pairs(fields) do
		local data = DataManager.get(player)
		if now >= f.finish or tools.root(player) ~= f.root or not data or data.EquippedPower ~= OWNER then
			SabioCampo.leave(player)
		elseif not f.on and now >= f.ready then
			f.on = true
			bare(f)
			player:SetAttribute(f.mode .. "Carga", 0)
			player:SetAttribute(f.mode .. "Until", workspace:GetServerTimeNow() + f.finish - now)
			player:SetAttribute(f.mode, true)
		end
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	fields[player] = nil
end)

return SabioCampo
