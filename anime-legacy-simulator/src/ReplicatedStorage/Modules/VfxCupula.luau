--!strict
-- VfxCupula (ModuleScript) — ReplicatedStorage > Modules > VfxCupula
-- A casca preta dos domínios. Fica inteira e firme do começo ao fim. No fim, rachaduras de luz correm por ela e TUDO quebra no mesmo
-- instante: 32 cacos que se encaixavam (malha "Cupula") voam para fora, giram e caem. Só desenho, no CLIENTE.
-- Uso: local c = VfxCupula.new(chão, raio, { Color, Glow, Open }); c.crack(); c.shatter()

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit
local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)

local VfxCupula = {}
VfxCupula.Crack = 0.5 -- segundos de rachadura antes de quebrar
VfxCupula.Fall = 1.7 -- segundos até o último caco sumir

export type Look = { Color: Color3, Glow: Color3, Open: number, Life: number }
export type Shell = { crack: () -> (), shatter: () -> (), part: BasePart, radius: number }

type Chunk = { move: (cf: CFrame, k: number) -> (), part: BasePart, out: Vector3, speed: number, spin: Vector3 }

local COUNT = 32
local function chunks(ground: Vector3, radius: number, look: Look): { Chunk }
	local list: { Chunk } = {}
	local base = CFrame.new(ground)
	for i = 1, COUNT do
		local out: Vector3
		local move: (cf: CFrame, k: number) -> ()
		local part: BasePart
		local shape = VfxMalha.new("Caco" .. i, base, V(1, 1, 1) * radius, { Color = look.Glow, Life = VfxCupula.Fall + 0.4, Matte = true })
		if shape then
			part = shape.part
			local size, home = part.Size, part.Position
			out = home - ground
			move = function(cf, k)
				part.Size = size * k
				part.CFrame = cf
			end
		else -- sem a malha: placas pretas espalhadas pela mesma meia esfera
			local y = (i - 0.5) / COUNT
			local a = i * 2.39996
			local flat = math.sqrt(1 - y * y)
			out = V(math.cos(a) * flat, y, math.sin(a) * flat) * radius
			local size = V(radius * 0.42, radius * 0.38, 1.2)
			part = kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, look.Color, size, CFrame.lookAt(ground + out, ground), VfxCupula.Fall + 0.4)
			move = function(cf, k)
				part.Size = size * k
				part.CFrame = cf
			end
		end
		local far = if out.Magnitude > 0.1 then out.Unit else Vector3.yAxis
		table.insert(list, { move = move, part = part, out = far, speed = radius * (0.55 + math.random() * 0.7), spin = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 5 })
	end
	return list
end

function VfxCupula.new(ground: Vector3, radius: number, look: Look): Shell
	local full = radius + 1.5
	local outer = kit.solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, look.Color, Vector3.one, CFrame.new(ground), look.Life)
	outer.Name = "CascaDominio"
	kit.tween(outer, look.Open, { Size = Vector3.one * full * 2 }, Enum.EasingStyle.Quart)
	local broken = false
	local webs: { VfxMalha.Shape } = {}

	-- as rachaduras acendem do lado de fora e do lado de dentro
	local function crack()
		if broken or #webs > 0 then
			return
		end
		for _, r in ipairs({ full * 1.002, radius * 0.97 }) do
			local web = VfxMalha.new("Trinca", CFrame.new(ground), V(1, 1, 1) * r, { Color = look.Glow, Life = VfxCupula.Crack + 1 })
			if web then
				table.insert(webs, web)
			end
		end
		task.spawn(function()
			local t0 = os.clock()
			while not broken and #webs > 0 and webs[1].part.Parent do
				local t = (os.clock() - t0) / VfxCupula.Crack
				local beat = 0.5 + 0.5 * math.sin(t * 34)
				for _, web in ipairs(webs) do
					web.part.Transparency = math.max(0, 0.85 - t * 1.6) + beat * 0.12
					web.part.Color = look.Glow:Lerp(WHITE, math.clamp(t, 0, 1) * 0.7 * beat)
				end
				task.wait()
			end
		end)
	end

	local function shatter()
		if broken then
			return
		end
		broken = true
		outer:Destroy()
		for _, web in ipairs(webs) do
			web.part:Destroy()
		end
		local list = chunks(ground, full, look)
		kit.flash(ground + V(0, radius * 0.5, 0), look.Glow, 12)
		kit.groundRing(ground, look.Glow, radius * 1.25, 0.7, 1.2)
		kit.streaks(ground + V(0, radius * 0.4, 0), look.Glow, math.floor(70 * Graphics.Current.Effects), radius * 3, 1)
		task.spawn(function()
			local t0 = os.clock()
			local from = {}
			for i, c in ipairs(list) do
				from[i] = c.part.CFrame
			end
			while true do
				local t = os.clock() - t0
				local u = math.min(1, t / VfxCupula.Fall)
				for i, c in ipairs(list) do
					local slide = (1 - math.exp(-2.6 * t)) / 2.6 * c.speed * 1.7 -- sai com força e perde velocidade no ar
					local place = from[i].Position + c.out * slide + V(0, 9 * t - 26 * t * t, 0)
					c.move(CFrame.new(place) * CFrame.Angles(c.spin.X * t, c.spin.Y * t, c.spin.Z * t) * from[i].Rotation, 1 - 0.55 * u * u)
					c.part.Transparency = math.max(0, (u - 0.6) / 0.4)
				end
				if u >= 1 then
					break
				end
				task.wait()
			end
			for _, c in ipairs(list) do
				c.part:Destroy()
			end
		end)
	end
	return { crack = crack, shatter = shatter, part = outer, radius = full }
end

return VfxCupula
