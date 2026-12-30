--!strict
-- VigiaCampo (ModuleScript) — ServerScriptService > Combat > VigiaCampo
-- Vigia da Tempestade em campo (tecla C do ArcoVoltaico no Despertar), regras do SERVIDOR: quando entra, quanto dura (GameConfig.Vigia), quando
-- sai, os cortes de cada clique e os golpes próprios (GameConfig.VigiaArsenal, teclas 1 a 6). O jogador continua no chão para o servidor; o gigante é só desenho (VigiaAlado e VigiaCliente).
-- Ele chega de MÃOS VAZIAS: a tecla 7 (GameConfig.VigiaLaminas) pega e guarda as espadas, e o clique vira soco ou corte.
-- Publica no Player: VigiaUntil (hora do servidor em que ele sai; 0 = não está em campo) e VigiaLaminas (true = espadas nas mãos).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Crateras = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Crateras"))
local DataManager = require(game:GetService("ServerScriptService"):WaitForChild("Core"):WaitForChild("DataManager"))
local Linha = require(script.Parent:WaitForChild("Linha"))
local Duelo = require(script.Parent:WaitForChild("Duelo"))
local Targets = require(script.Parent:WaitForChild("ArtesGuerra")).Targets
local Quebraveis = require(game:GetService("ServerScriptService"):WaitForChild("World"):WaitForChild("Quebraveis"))
local rule = GameConfig.Vigia
local FLAT, SKY = Vector3.new(1, 0, 1), Vector3.new(0, 40, 0)

local VigiaCampo = {}
type Foe = { alive: boolean, root: BasePart, config: any }
export type Tools = {
	enemies: { [any]: Foe },
	effect: RemoteEvent,
	root: (player: Player) -> BasePart?, -- nil = morto ou sem personagem
	busy: (player: Player) -> boolean,
	amount: (player: Player, multiplier: number) -> number, -- dano final contra um inimigo
	damage: (player: Player, foe: any, amount: number, kind: string) -> number,
	push: (foe: any, from: Vector3, distance: number) -> (),
	hold: (player: Player, root: BasePart, dir: Vector3, time: number) -> (), -- prende no lugar enquanto o golpe sai
	landed: (player: Player) -> (), -- acertou alguém: energia e combo
	extend: (player: Player, time: number) -> number, -- completa o Despertar (só uma vez em cada um) e devolve até quando ele vai (os.clock)
}
type Field = { power: string, finish: number, nextAt: number, step: number, root: BasePart, blades: boolean }
local tools: Tools
local fields: { [Player]: Field } = {}
local ready: { [Player]: { [string]: number } } = {} -- recarga dos golpes: continua contando mesmo se o gigante sair e voltar

function VigiaCampo.start(given: Tools)
	tools = given
end
function VigiaCampo.active(player: Player): boolean
	return fields[player] ~= nil
end

local function leave(player: Player)
	fields[player] = nil
	if player.Parent then
		player:SetAttribute("VigiaUntil", 0)
		player:SetAttribute("VigiaLaminas", false)
	end
end

-- o golpe da tecla C acabou de sair: se o gigante ainda não está em campo, entra agora e o Despertar passa a acabar junto com ele.
-- Quem cai e chama de novo no mesmo Despertar fica só com o tempo que restava
function VigiaCampo.call(player: Player, powerId: string, root: BasePart)
	if fields[player] then
		return
	end
	local now = os.clock()
	local finish = tools.extend(player, rule.Time)
	fields[player] = { power = powerId, finish = finish, nextAt = now + rule.Arrive + 1, step = 0, root = root, blades = false }
	player:SetAttribute("VigiaLaminas", false)
	player:SetAttribute("VigiaUntil", workspace:GetServerTimeNow() + finish - now)
end

-- UM CLIQUE com o gigante em campo: uma lâmina (ou, de mãos vazias, um soco) desce numa faixa que vai dos pés dele até onde o golpe alcança
function VigiaCampo.slash(player: Player, root: BasePart, target: Foe?): boolean
	local field = fields[player]
	local now = os.clock()
	if not field or now < field.nextAt or tools.busy(player) then
		return false
	end
	field.nextAt = now + rule.Every
	local blow = if field.blades then rule else rule.Fist
	field.step = field.step % 3 + 1
	local look = root.CFrame.LookVector * FLAT
	local direction = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	if target and target.alive then
		local gap = (target.root.Position - root.Position) * FLAT
		if gap.Magnitude > 0.1 and gap.Magnitude <= blow.Reach + GameConfig.reachOf(target.config) then
			direction = gap.Unit
		end
	end
	tools.effect:FireAllClients(player, field.power, "VigiaSlash", root.Position, direction, if field.blades then field.step else -field.step) -- negativo = soco
	task.delay(rule.Hit, function()
		local here = tools.root(player)
		if not here or fields[player] ~= field then
			return
		end
		Crateras.trample(here.Position + direction * blow.Reach * 0.6, blow.Half * 1.2)
		local function under(rel: Vector3, pad: number): boolean
			local side = rel * FLAT
			local along = side:Dot(direction)
			return along >= -pad and along <= blow.Reach + pad and (side - direction * along).Magnitude <= blow.Half + pad and math.abs(rel.Y) < rule.MaxHeight
		end
		local amount, hits = tools.amount(player, blow.Damage), 0
		for _, foe in pairs(tools.enemies) do
			local at = foe.root.Position
			if foe.alive and under(at - here.Position, GameConfig.reachOf(foe.config)) and Linha.clear(at + SKY, at) then -- só um teto protege
				tools.damage(player, foe, amount, "skill")
				tools.push(foe, at - direction, blow.Push)
				hits += 1
			end
		end
		hits += Duelo.strike(player, here.Position, blow.Damage, blow.Push, "skill", under)
		if hits > 0 then
			tools.landed(player)
		end
	end)
	return true
end

-- TECLA 7: pega as espadas ou guarda. Espera o golpe anterior acabar
local function swords(player: Player, field: Field)
	local blades = GameConfig.VigiaLaminas
	local now = os.clock()
	local clocks = ready[player] or {}
	ready[player] = clocks
	if now < (clocks[blades.Id] or 0) or now < field.nextAt - 0.2 or tools.busy(player) then
		return
	end
	clocks[blades.Id] = now + blades.Cooldown
	player:SetAttribute(blades.Id .. "ReadyAt", workspace:GetServerTimeNow() + blades.Cooldown)
	field.blades = not field.blades
	field.step = 0
	field.nextAt = math.max(field.nextAt, now + 0.6)
	player:SetAttribute("VigiaLaminas", field.blades)
end

-- UM GOLPE PRÓPRIO. Devolve true se `id` é um golpe do gigante (aceito ou não): o pedido termina aqui
function VigiaCampo.art(player: Player, powerId: string, id: string, root: BasePart, dir: Vector3): boolean
	local field = fields[player]
	if not field or field.power ~= powerId then
		return false
	end
	if id == GameConfig.VigiaLaminas.Id then
		swords(player, field)
		return true
	end
	local art: GameConfig.TitanArt? = nil
	for _, a in ipairs(GameConfig.VigiaArsenal) do
		if a.Id == id then
			art = a
		end
	end
	if not art then
		return false
	end
	local now = os.clock()
	local clocks = ready[player] or {}
	ready[player] = clocks
	if now < (clocks[id] or 0) or now < field.nextAt or tools.busy(player) or root.Anchored then
		return true
	end
	if field.finish - now < art.Charge + 0.3 then -- não daria tempo de acertar: não gasta a recarga
		clocks[id] = now + 0.6
		DataManager.notify(player, "O gigante já está partindo", Color3.fromRGB(214, 190, 255))
		return true
	end
	clocks[id] = now + art.Cooldown
	player:SetAttribute(id .. "ReadyAt", workspace:GetServerTimeNow() + art.Cooldown)
	field.nextAt = now + art.Charge + 0.7
	local origin = root.Position
	tools.hold(player, root, dir, art.Charge + 0.35)
	tools.effect:FireAllClients(player, field.power, "VigiaArte", origin, dir, id)

	local struck: { [Model]: boolean } = {} -- cada alvo leva o golpe uma vez
	local function strike(from: Vector3, test: (Vector3, number) -> boolean): number
		local hits = 0
		for _, foe in ipairs(Targets.each(player, from, test)) do
			local at = foe.root.Position
			if not struck[foe.model] and Linha.clear(at + SKY, at) then -- só um teto protege
				struck[foe.model] = true
				Targets.hurt(player, foe, art.DamageMultiplier, "ult")
				Targets.shove(foe, if art.Shape == "Lane" then at - dir else from, art.Push)
				hits += 1
			end
		end
		return hits
	end
	local function inField(): boolean
		return fields[player] == field and tools.root(player) == field.root
	end
	task.delay(art.Charge, function()
		if not inField() then
			return
		end
		local hits = 0
		if art.Shape == "Arc" then
			local edge = math.cos(math.rad(art.Width / 2))
			hits = strike(origin, function(rel, pad)
				local flat = rel * FLAT
				return flat.Magnitude <= art.Range + pad and math.abs(rel.Y) < rule.MaxHeight and (flat.Magnitude <= 30 + pad or flat.Unit:Dot(dir) >= edge)
			end)
			Quebraveis.shatter(origin + dir * art.Range * 0.6, 40)
		elseif art.Shape == "Lane" then
			local started, front = os.clock(), 0
			repeat
				front = math.min((os.clock() - started) * art.Speed + 20, art.Range)
				hits += strike(origin, Targets.lane(dir, front, art.Width, rule.MaxHeight))
				task.wait(0.05)
			until front >= art.Range or not inField()
			Quebraveis.shatter(origin + dir * art.Range, 40)
		else
			local center = origin + dir * art.Range
			hits = strike(center, function(rel, pad)
				return (rel * FLAT).Magnitude <= art.Width + pad and math.abs(rel.Y) < rule.MaxHeight
			end)
			Quebraveis.shatter(center, 40)
		end
		Targets.award(player, math.min(hits, 4)) -- a área é enorme: não enche a energia de uma vez
	end)
	return true
end

-- confere quem ainda pode ter o gigante: acabou o tempo, caiu, saiu ou trocou de poder = ele se desfaz
function VigiaCampo.step(now: number)
	for player, field in pairs(fields) do
		local data = DataManager.get(player)
		if now >= field.finish or player:GetAttribute("Awakened") ~= true or tools.root(player) ~= field.root or not data or data.EquippedPower ~= field.power then
			leave(player)
		end
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	fields[player], ready[player] = nil, nil
end)

return VigiaCampo
