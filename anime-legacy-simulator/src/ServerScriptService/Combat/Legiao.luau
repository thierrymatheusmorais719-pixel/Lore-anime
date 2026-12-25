--!strict
-- Legiao (ModuleScript) — ServerScriptService > Combat > Legiao
-- Regras do poder Regente do Crepúsculo. Roda só no SERVIDOR: quem é chamado, para onde anda, em quem bate e quanto dano dá.
-- Cada guerreiro é uma peça ancorada invisível em Workspace.Legiao com atributos (tipo, dono, golpe atual). O corpo, os efeitos e a
-- animação são do cliente (LegiaoCorpo). Quem entra no meio da luta vê todos, porque a pasta é replicada pelo próprio Roblox.
-- Tipos de técnica: Legion (chama o esquadrão), Commander (Vésper), Reign (Soberania) e Siege (todos atacam o alvo da mira).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local LegiaoConfig = require(Modules:WaitForChild("LegiaoConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local ArtesGuerra = require(script.Parent:WaitForChild("ArtesGuerra"))

local Legiao = {}
local FLAT = Vector3.new(1, 0, 1)
local Targets = ArtesGuerra.Targets
local ENERGY = GameConfig.Awakening.EnergyPerHit
type Foe = ArtesGuerra.Foe
type Power = GameConfig.Power
type Tech = GameConfig.Technique
type Unit = {
	kind: string, info: LegiaoConfig.Unit, owner: Player, powerId: string, part: Part, pos: Vector3, look: Vector3, slot: number,
	readyAt: number, ends: number, step: number, cooldowns: { [number]: number }, act: number, forced: Foe?, forcedUntil: number, bonus: number, gone: boolean, serial: number,
}

local combat: ArtesGuerra.Combat
local units: { [Player]: { Unit } } = {}
local reign: { [Player]: number } = {} -- número da Soberania em curso
local total, serial = 0, 0
local folder: Folder

--------------------------------------------------------------------------------
-- CHÃO
--------------------------------------------------------------------------------
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true
local grounds: { Instance } = {}
local function refreshGround()
	local list: { Instance } = { workspace.Terrain }
	for _, name in ipairs({ "Islands", "Sea", "Maps" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	if #list ~= #grounds then
		grounds = list
		groundParams.FilterDescendantsInstances = list
	end
end
-- altura do chão em `pos`, ou nil (buraco, água funda ou degrau alto demais)
local function groundAt(pos: Vector3): number?
	local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -22, 0), groundParams)
	if hit and hit.Position.Y > SeaConfig.Water - 1.5 then
		return hit.Position.Y
	end
	return nil
end
local function feetOf(root: BasePart): number
	local hum = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	return root.Position.Y - root.Size.Y / 2 - (if hum and hum.HipHeight > 0 then hum.HipHeight else 2)
end
-- um lugar com chão perto de `spot`; sem chão, vai para o lado do dono
local function place(spot: Vector3, root: BasePart): Vector3
	refreshGround()
	local y = groundAt(spot)
	if y then
		return Vector3.new(spot.X, y, spot.Z)
	end
	local near = root.Position + ((spot - root.Position) * FLAT) * 0.3
	return Vector3.new(near.X, groundAt(near) or feetOf(root), near.Z)
end

--------------------------------------------------------------------------------
-- VIDA DE UM GUERREIRO
--------------------------------------------------------------------------------
local function put(u: Unit)
	u.part.CFrame = CFrame.lookAt(u.pos, u.pos + u.look)
end
-- "número do golpe;hora em que começou (relógio do servidor);x;y;z do alvo"
local function announce(u: Unit, move: number, at: Vector3)
	u.part:SetAttribute("Act", string.format("%d;%.3f;%.1f;%.1f;%.1f", move, workspace:GetServerTimeNow(), at.X, at.Y, at.Z))
end

local function dismiss(u: Unit)
	if u.gone then
		return
	end
	u.gone = true
	local list = units[u.owner]
	local at = list and table.find(list, u)
	if list and at then
		table.remove(list, at)
	end
	u.part:SetAttribute("Leaving", workspace:GetServerTimeNow())
	task.delay(LegiaoConfig.LeaveTime + 0.3, function()
		total -= 1
		u.part:Destroy()
	end)
end
local function dismissAll(player: Player)
	for _, u in ipairs(table.clone(units[player] or {})) do
		dismiss(u)
	end
end

-- lugar de cada um em volta do dono: meia-lua atrás; Vésper logo ao lado
local function station(u: Unit, root: BasePart): Vector3
	local face = CFrame.lookAt(Vector3.zero, (root.CFrame.LookVector * FLAT).Unit)
	if u.kind == "Vesper" then
		return root.Position + face:VectorToWorldSpace(Vector3.new(6, 0, 1))
	end
	local a = math.rad(90 + ((u.slot - 1) % 6 - 2.5) * 30)
	return root.Position + face:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)) * 9)
end

local function summon(player: Player, power: Power, kind: string, slot: number, time: number, spot: Vector3, look: Vector3, root: BasePart): Unit?
	local list = units[player] or {}
	units[player] = list
	for _, old in ipairs(list) do
		if old.kind == kind and old.slot == slot then -- já está em campo: só ganha mais tempo
			old.ends = math.max(old.ends, os.clock() + time)
			return old
		end
	end
	if #list >= LegiaoConfig.MaxPerPlayer or total >= LegiaoConfig.MaxInServer then
		return nil
	end
	local info = LegiaoConfig.Units[kind]
	local part = Instance.new("Part")
	part.Name = kind
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	serial += 1
	total += 1
	local now = os.clock()
	local u: Unit = {
		kind = kind, info = info, owner = player, powerId = power.Id, part = part, pos = place(spot, root), look = look, slot = slot, readyAt = now + info.Rise, ends = now + info.Rise + time,
		step = 0, cooldowns = {}, act = 0, forced = nil, forcedUntil = 0, bonus = 1, gone = false, serial = serial,
	}
	part:SetAttribute("Owner", player.UserId)
	part:SetAttribute("Born", workspace:GetServerTimeNow())
	put(u)
	part.Parent = folder
	table.insert(list, u)
	return u
end

--------------------------------------------------------------------------------
-- LUTA
--------------------------------------------------------------------------------
local function strike(u: Unit, move: LegiaoConfig.Move, aim: Vector3, act: number)
	if u.gone or u.act ~= act or not combat.owns(u.owner, u.powerId) then
		return
	end
	local from = u.pos + Vector3.new(0, 3 * u.info.Scale, 0)
	local look = u.look
	local edge = math.cos(math.rad(move.Width / 2))
	local center = if move.Shape == "Far" then aim else from
	local hits = 0
	for _, foe in ipairs(Targets.each(u.owner, center, function(rel, pad)
		local flat = rel * FLAT
		if math.abs(rel.Y) > 16 + pad then
			return false
		elseif move.Shape == "Arc" then
			local reach = if move.Dash > 0 then 9 else move.Range
			return flat.Magnitude <= reach + pad and (flat.Magnitude <= 2 + pad or flat.Unit:Dot(look) >= edge)
		end
		return flat.Magnitude <= move.Width + pad
	end)) do
		if Targets.hurt(u.owner, foe, move.Damage * u.bonus, if move.Heavy then "skill" else "hit") then
			hits += 1
			if move.Push > 0 then
				Targets.shove(foe, u.pos, move.Push)
			end
		end
	end
	if hits > 0 then
		combat.registerHit(u.owner, ENERGY * 0.5) -- soma combo e um pouco de energia, uma vez por golpe
	end
end

local function begin(u: Unit, index: number, foe: Foe, now: number)
	local move = u.info.Moves[index]
	local flat = (foe.root.Position - u.pos) * FLAT
	if flat.Magnitude > 0.1 then
		u.look = flat.Unit
	end
	local aim = foe.root.Position
	u.act += 1
	u.readyAt = now + move.Time + u.info.Rest
	if move.Cooldown > 0 then
		u.cooldowns[index] = now + move.Cooldown
	else
		u.step += 1
	end
	announce(u, index, aim)
	if move.Dash > 0 then -- avança em pedaços até o primeiro acerto, parando na borda do alvo
		local far = math.clamp(flat.Magnitude - 4 - GameConfig.reachOf(foe.config), 0, move.Dash)
		local from, act, wind = u.pos, u.act, move.Hits[1]
		task.spawn(function()
			local started = os.clock()
			repeat
				task.wait(0.05)
				local k = math.clamp(((os.clock() - started) / wind - 0.35) / 0.6, 0, 1)
				local at = from + u.look * far * k
				local y = groundAt(Vector3.new(at.X, u.pos.Y, at.Z))
				if not y or u.gone or u.act ~= act then
					break
				end
				u.pos = Vector3.new(at.X, y, at.Z)
				put(u)
			until k >= 1
		end)
	else
		put(u)
	end
	local act, bonus = u.act, u.bonus
	for i, at in ipairs(move.Hits) do
		task.delay(at, function()
			if foe.alive and not u.gone and u.act == act then -- o alvo pode ter sido empurrado: vira até 60 graus atrás dele
				local to = (foe.root.Position - u.pos) * FLAT
				if to.Magnitude > 0.5 and to.Unit:Dot(u.look) > 0.5 then
					u.look = to.Unit
					put(u)
				end
			end
			strike(u, move, if foe.alive then foe.root.Position else aim, act)
			if i == #move.Hits and u.bonus == bonus then
				u.bonus = 1 -- o reforço do Cerco vale um golpe só
			end
		end)
	end
end

-- escolhe o golpe: finalização, depois o especial pronto, depois a sequência
local function choose(u: Unit, foe: Foe, dist: number, now: number): number?
	local moves = u.info.Moves
	local state = foe :: any
	if u.kind == "Vesper" and not foe.rival and state.health and dist <= moves[LegiaoConfig.Finisher].Range and now >= (u.cooldowns[LegiaoConfig.Finisher] or 0)
		and state.health <= foe.config.MaxHealth * LegiaoConfig.FinisherHealth then
		return LegiaoConfig.Finisher
	end
	local chain: { number } = {}
	for i, move in ipairs(moves) do
		if move.Cooldown == 0 then
			table.insert(chain, i)
		elseif i ~= LegiaoConfig.Finisher and dist <= move.Range and now >= (u.cooldowns[i] or 0) then
			return i
		end
	end
	if u.kind == "Augure" then -- de longe atira; só gira a haste com o inimigo colado
		return if dist <= 7 then 2 elseif dist <= moves[1].Range then 1 else nil
	end
	local index = chain[u.step % #chain + 1]
	return if dist <= moves[index].Range * 0.85 then index else nil
end

local function blink(u: Unit, to: Vector3, look: Vector3, now: number)
	u.act += 1
	u.part:SetAttribute("Dive", string.format("%.3f;%.1f;%.1f;%.1f", workspace:GetServerTimeNow(), u.pos.X, u.pos.Y, u.pos.Z))
	u.pos, u.look = to, look
	u.readyAt = now + LegiaoConfig.DiveTime
	put(u)
end

local function think(u: Unit, root: BasePart, foes: { Foe }, taken: { [Foe]: number }, dt: number, now: number)
	if now > u.ends then
		dismiss(u)
		return
	elseif now < u.readyAt - u.info.Rest then
		return -- chegando ou no meio de um golpe
	end
	local home = station(u, root)
	if ((u.pos - root.Position) * FLAT).Magnitude > LegiaoConfig.Leash or math.abs(u.pos.Y - feetOf(root)) > 45 then
		blink(u, place(home, root), root.CFrame.LookVector * FLAT, now)
		return
	end
	if u.forced and (not u.forced.alive or now > u.forcedUntil) then
		u.forced = nil
	end
	local best: Foe?, score = u.forced, math.huge
	if not best then
		for _, foe in ipairs(foes) do -- o mais perto, espalhando o esquadrão entre os alvos
			local s = ((foe.root.Position - u.pos) * FLAT).Magnitude + (taken[foe] or 0) * 7
			if s < score then
				best, score = foe, s
			end
		end
	end
	local goal, stop = home, 1.5
	if best then
		taken[best] = (taken[best] or 0) + 1
		local dist = ((best.root.Position - u.pos) * FLAT).Magnitude - GameConfig.reachOf(best.config)
		if now >= u.readyAt then
			local index = choose(u, best, dist, now)
			if index then
				begin(u, index, best, now)
				return
			end
		end
		goal, stop = best.root.Position, (if u.kind == "Augure" then 24 else 4) + GameConfig.reachOf(best.config)
	end
	local path = (goal - u.pos) * FLAT
	local way = Vector3.zero
	if path.Magnitude > stop then
		way = path.Unit
	end
	for _, other in ipairs(units[u.owner] or {}) do -- não ficam um dentro do outro
		local gap = (u.pos - other.pos) * FLAT
		if other ~= u and gap.Magnitude < 4 then
			way += (if gap.Magnitude > 0.1 then gap.Unit else Vector3.new(math.cos(u.serial), 0, math.sin(u.serial))) * (1 - gap.Magnitude / 4)
		end
	end
	if way.Magnitude > 0.08 then
		local speed = u.info.Speed * (if best == nil and path.Magnitude > 20 then 1.4 else 1)
		local pace = math.min(way.Magnitude, 1) * math.min(speed * dt, math.max(path.Magnitude - stop, 1))
		local nextAt = u.pos + way.Unit * pace
		local y = groundAt(Vector3.new(nextAt.X, u.pos.Y, nextAt.Z))
		if y and y - u.pos.Y < 5 then
			u.pos = Vector3.new(nextAt.X, y, nextAt.Z)
		end
		u.look = if best and path.Magnitude > 0.1 then path.Unit elseif path.Magnitude > stop then way.Unit else u.look
		put(u)
	elseif best and path.Magnitude > 0.1 and path.Unit:Dot(u.look) < 0.98 then
		u.look = path.Unit
		put(u)
	end
end

--------------------------------------------------------------------------------
-- TÉCNICAS
--------------------------------------------------------------------------------
local function anyRoom(player: Player): boolean
	return total < LegiaoConfig.MaxInServer or #(units[player] or {}) > 0
end

local function legion(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	if not anyRoom(player) then
		return false
	end
	combat.hold(player, root, dir, tech.Charge + 0.2)
	combat.effect:FireAllClients(player, power.Id, tech.Id, root.Position, dir)
	task.delay(tech.Charge, function()
		local here = combat.root(player)
		if not here or not combat.owns(player, power.Id) then
			return
		end
		for i, kind in ipairs(LegiaoConfig.Squad) do
			local side = Vector3.new(-dir.Z, 0, dir.X)
			summon(player, power, kind, i, tech.Duration, here.Position + dir * (if i % 3 == 1 then 6 else 8) + side * (i - 2.5) * 5.5, dir, here)
		end
	end)
	return true
end

local function commander(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	if not anyRoom(player) then
		return false
	end
	combat.hold(player, root, dir, tech.Charge + 0.3)
	combat.effect:FireAllClients(player, power.Id, tech.Id, root.Position, dir)
	task.delay(tech.Charge, function()
		local here = combat.root(player)
		if here and combat.owns(player, power.Id) then
			summon(player, power, "Vesper", 1, tech.Duration, here.Position + dir * 9, -dir, here) -- chega de frente para quem chamou
		end
	end)
	return true
end

-- quem está na mira (ou o mais perto dela)
local function aimed(player: Player, origin: Vector3, dir: Vector3, range: number): Foe?
	local best: Foe?, score = nil, math.huge
	for _, foe in ipairs(Targets.around(player, origin, range)) do
		local flat = (foe.root.Position - origin) * FLAT
		local s = flat.Magnitude + (1 - (if flat.Magnitude > 0.1 then flat.Unit:Dot(dir) else 1)) * 70
		if s < score then
			best, score = foe, s
		end
	end
	return best
end

local function siege(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local list = units[player] or {}
	local foe = aimed(player, root.Position, dir, tech.Range)
	if not foe or #list == 0 then
		return false
	end
	combat.effect:FireAllClients(player, power.Id, tech.Id, foe.root.Position, dir)
	local now = os.clock()
	for i, u in ipairs(list) do
		if now >= u.readyAt - u.info.Rest or u.act > 0 then
			local a = i / #list * math.pi * 2
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local ring = (if u.kind == "Augure" then 16 else 6) + GameConfig.reachOf(foe.config)
			u.forced, u.forcedUntil, u.bonus = foe, now + tech.Duration, tech.DamageMultiplier
			table.clear(u.cooldowns)
			blink(u, place(foe.root.Position + out * ring, root), -out, now + i * 0.06)
		end
	end
	return true
end

-- SOBERANIA: despertar, onda que se abre, corte inteira em campo e o mostrador golpeando a cada hora
local function sovereign(player: Player, power: Power, tech: Tech, root: BasePart, dir: Vector3): boolean
	local center = root.Position
	reign[player] = (reign[player] or 0) + 1
	local mine = reign[player]
	combat.hold(player, root, dir, tech.Charge + 0.4)
	combat.effect:FireAllClients(player, power.Id, tech.Id, center, dir)
	task.delay(tech.Charge, function()
		local function on(): boolean
			return reign[player] == mine and combat.owns(player, power.Id)
		end
		local here = combat.root(player)
		if not here or not on() then
			combat.effect:FireAllClients(player, power.Id, "SoberaniaFim", center)
			return
		end
		local started = os.clock()
		player:SetAttribute("SoberaniaUntil", workspace:GetServerTimeNow() + tech.Duration)
		local hits = 0
		for _, foe in ipairs(Targets.around(player, center, tech.Radius)) do -- a onda que se abre
			if Targets.hurt(player, foe, tech.DamageMultiplier * 2, "ult") then
				Targets.shove(foe, center, tech.Push)
				hits += 1
			end
		end
		Targets.award(player, hits)
		for i, kind in ipairs(LegiaoConfig.Court) do
			local a = i / (#LegiaoConfig.Court - 1) * math.pi * 2
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			if kind == "Vesper" then
				summon(player, power, kind, 1, tech.Duration, center + dir * 10, -dir, here)
			else
				summon(player, power, kind, i, tech.Duration, center + out * 17, out, here)
			end
		end
		local nextTick = started + tech.TickInterval
		while on() and os.clock() - started < tech.Duration do
			task.wait(0.1)
			if os.clock() >= nextTick and os.clock() - started <= LegiaoConfig.Arena.Time then -- cada hora: uma coluna em cada inimigo dentro do mostrador
				nextTick += tech.TickInterval
				local spots: { Vector3 }, struck = {}, 0
				for i, foe in ipairs(Targets.around(player, center, tech.Radius)) do
					if i <= 10 then -- no máximo dez colunas desenhadas; o dano vale para todos
						table.insert(spots, foe.root.Position)
					end
					if Targets.hurt(player, foe, tech.DamageMultiplier, "skill") then
						struck += 1
					end
				end
				combat.effect:FireAllClients(player, power.Id, "SoberaniaHora", center, spots)
				if struck > 0 then
					combat.registerHit(player, 0)
				end
			end
		end
		if reign[player] ~= mine then
			return -- outra Soberania já começou
		end
		if player.Parent then
			player:SetAttribute("SoberaniaUntil", 0)
		end
		combat.effect:FireAllClients(player, power.Id, "SoberaniaFim", center)
		for _, u in ipairs(table.clone(units[player] or {})) do
			if LegiaoConfig.AfterReign == "Ficar" then
				u.ends = os.clock() + LegiaoConfig.StayTime
			else
				dismiss(u)
			end
		end
	end)
	return true
end

-- quanto o dano do dono cresce durante a Soberania
function Legiao.bonus(player: Player): number
	local left = player:GetAttribute("SoberaniaUntil")
	return if type(left) == "number" and left > workspace:GetServerTimeNow() then LegiaoConfig.ReignDamage else 1
end

function Legiao.start(tools: ArtesGuerra.Combat)
	combat = tools
	local f = Instance.new("Folder")
	f.Name = LegiaoConfig.Folder
	f.Parent = workspace
	folder = f
	ArtesGuerra.casts.Legion, ArtesGuerra.casts.Commander, ArtesGuerra.casts.Siege, ArtesGuerra.casts.Reign = legion, commander, siege, sovereign
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.1)
			local now = os.clock()
			local dt = math.min(now - last, 0.3)
			last = now
			if next(units) then
				refreshGround()
			end
			for player, list in pairs(units) do
				local root = combat.root(player)
				local one = list[1]
				if not one then
					units[player] = nil
				elseif not root or not combat.owns(player, one.powerId) then
					dismissAll(player) -- morreu, saiu ou trocou de poder
				else
					local foes = Targets.around(player, root.Position, LegiaoConfig.Sight)
					local taken: { [Foe]: number } = {}
					for _, u in ipairs(table.clone(list)) do
						think(u, root, foes, taken, dt, now)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		dismissAll(player)
		reign[player] = nil
	end)
end

return Legiao
