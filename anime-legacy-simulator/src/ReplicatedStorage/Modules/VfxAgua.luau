--!strict
-- VfxAgua (ModuleScript) — ReplicatedStorage > Modules > VfxAgua
-- O PISO DE ÁGUA do domínio do Sukuna: um espelho escuro que tampa o chão do jogo e reflete o Santuário Malevolente e a lua. O Roblox não reflete objetos sozinho, então a
-- fachada do templo vem fatiada em faixas deitadas (malha "Reflexo", tools/fauna/reflexo_templo.py) e, a cada quadro, cada faixa vai para o ponto da água onde o olho veria
-- aquela altura do templo: um ponto a `h` de altura, visto de `e` de altura a `d` de distância, aparece na água a d*h/(e+h) dele, e e/(e+h) do tamanho. As faixas
-- balançam como água, e quem anda por cima solta anéis. Um laço só, sem dano nem colisão. Roda só no CLIENTE.

local Players = game:GetService("Players")
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles

local VfxAgua = {}
VfxAgua.Row = 0.34 -- altura de templo que cada faixa guarda, na medida da malha
VfxAgua.Level = 0.3 -- a água fica este tanto acima do chão do jogo
local WATER, FOAM = Color3.fromRGB(9, 5, 9), Color3.fromRGB(196, 150, 150)
local WHITE = Color3.new(1, 1, 1)
local MOST = 26 -- anéis ao mesmo tempo

export type Look = {
	Life: number,
	Temple: CFrame?, Scale: number?, Front: number?, -- o meio do pé do templo, quantas vezes a malha, e a que distância do meio fica a fachada
	Moon: { At: Vector3, Radius: number, Color: Color3 }?,
}
export type Water = { stop: () -> (), parts: { BasePart } }

function VfxAgua.new(ground: Vector3, radius: number, look: Look): Water
	local life, top = look.Life, ground.Y + VfxAgua.Level
	local parts: { BasePart } = {}
	local over = false
	local floor = kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, WATER, V(VfxAgua.Level, radius * 2, radius * 2), CF(ground + V(0, VfxAgua.Level / 2, 0)) * ANG(0, 0, math.rad(90)), life)
	floor.Name, floor.Reflectance = "AguaDominio", 0.12
	table.insert(parts, floor)

	local rows: { VfxMalha.Shape } = {}
	local scale = look.Scale or 1
	if look.Temple then
		local i = 1
		while VfxMalha.has("Reflexo" .. i) do
			local row = VfxMalha.new("Reflexo" .. i, CF(ground), Vector3.one * 0.05, { Color = WHITE, Life = life, Matte = true, Alpha = 0.12 + 0.012 * i }) -- o alto do templo some um pouco mais
			if row then
				table.insert(rows, row)
				table.insert(parts, row.part)
			end
			i += 1
		end
	end
	local moon = look.Moon
	local disc: VfxMalha.Shape? = nil
	if moon then
		disc = VfxMalha.new("Crescente", CF(ground), Vector3.one * 0.05, { Color = moon.Color:Lerp(WATER, 0.45), Life = life })
		if disc then
			table.insert(parts, disc.part)
		end
	end

	-- onde na água o olho vê o reflexo de um ponto a `h` de altura e `d` de distância: (quanto anda para perto do olho, quanto encolhe)
	local function mirror(h: number, d: number, eye: number): (number, number)
		local k = eye / (eye + h)
		return d * (1 - k), k
	end
	local function reflect(now: number, rise: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local e = math.max(1.2, eye.Y - top)
		if look.Temple then
			local foot = V(look.Temple.Position.X, top, look.Temple.Position.Z)
			local flat = V(eye.X - foot.X, 0, eye.Z - foot.Z)
			local far = flat.Magnitude
			if far > 0.5 then
				local way = flat.Unit
				local front = math.min((look.Front or 0) * scale, far * 0.6)
				local face = CFrame.lookAt(foot + way * front, foot + way * (front + 1))
				local d = far - front
				for i, row in ipairs(rows) do
					local h0, h1 = (i - 1) * VfxAgua.Row * scale * rise, i * VfxAgua.Row * scale * rise
					local z0, k0 = mirror(h0, d, e)
					local z1, k1 = mirror(h1, d, e)
					local k = (k0 + k1) / 2
					local sway = math.sin(now * 1.9 - i * 0.85) * 0.05 + math.sin(now * 3.1 + i * 1.7) * 0.022 -- a água balança a imagem, mais longe do pé
					row.move(face * CF(sway * scale * k * math.min(1, i / 6), 0.02 + i * 0.0012, -z0), V(scale * k, 1, math.max(0.02, (z1 - z0) / VfxAgua.Row * 1.04)))
				end
			end
		end
		if disc and moon then
			local flat = V(eye.X - moon.At.X, 0, eye.Z - moon.At.Z)
			if flat.Magnitude > 0.5 then
				local z, k = mirror(moon.At.Y - top, flat.Magnitude, e)
				local face = CFrame.lookAt(V(moon.At.X, top + 0.012, moon.At.Z), V(moon.At.X, top + 0.012, moon.At.Z) + flat)
				local s = moon.Radius * k * 1.1
				disc.move(face * CF(math.sin(now * 1.3) * 0.2, 0, -z) * ANG(math.rad(-90), 0, 0) * ANG(0, 0, 0.5), V(s, s, 0.05))
			end
		end
	end

	-- anéis em volta de quem está na água
	type Wave = { part: BasePart, born: number, from: Vector3, wide: number, time: number }
	local waves: { Wave } = {}
	local function wave(at: Vector3, wide: number, time: number)
		if #waves >= MOST * math.clamp(Graphics.Current.Effects, 0.3, 1) then
			return
		end
		local shape = VfxMalha.new("Onda", CF(V(at.X, top + 0.07, at.Z)), Vector3.one * 0.1, { Color = FOAM, Life = time + 0.3, Alpha = 0.6 })
		if shape then
			local born = os.clock()
			task.spawn(function()
				local one: Wave = { part = shape.part, born = born, from = at, wide = wide, time = time }
				table.insert(waves, one)
				while not over do
					local t = (os.clock() - born) / time
					if t >= 1 then
						break
					end
					shape.move(CF(V(at.X, top + 0.07, at.Z)), V(wide * (0.2 + 0.8 * t), 0.06, wide * (0.2 + 0.8 * t)))
					shape.part.Transparency = 0.6 + 0.4 * t
					task.wait()
				end
				shape.part:Destroy()
				table.remove(waves, table.find(waves, one) or 1)
			end)
		end
	end
	local function walkers()
		local folder = workspace:FindFirstChild("Enemies")
		local list: { Instance } = if folder then folder:GetChildren() else {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then
				table.insert(list, p.Character)
			end
		end
		for _, m in ipairs(list) do
			local root = m:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local rel = root.Position - ground
				if V(rel.X, 0, rel.Z).Magnitude < radius - 3 and math.abs(rel.Y) < 9 then
					local moving = (root.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude > 3
					wave(root.Position, if moving then 4.2 else 2.6, if moving then 0.9 else 1.6)
				end
			end
		end
	end

	task.spawn(function()
		local born, step = os.clock(), 0
		while not over and floor.Parent do
			local now = os.clock()
			reflect(now, math.min(1, 0.04 + (now - born) / 0.7)) -- cresce junto com o templo, que sobe do chão
			if now - born > step * 0.45 then
				step += 1
				walkers()
				if step % 6 == 1 and look.Temple then
					wave(look.Temple.Position, scale * 11, 3)
				end
			end
			task.wait()
		end
	end)
	return { parts = parts, stop = function()
		over = true
	end }
end

return VfxAgua
