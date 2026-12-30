--!strict
-- OrbeModelo (ModuleScript) — ReplicatedStorage > Modules > OrbeModelo
-- As esferas de energia dos arquivos do dono do jogo (ReplicatedStorage > Modelos, feitas por tools/modelos): OrbeRasengan, OrbeAzul, OrbeVermelho
-- e OrbeRoxo. Só partículas, com as imagens, as cores e os tempos do arquivo; aqui elas ganham o tamanho pedido e andam com o golpe.
-- Uso igual ao do VfxOrbe: local o = OrbeModelo.new(nome, cf, tamanho, segundos, cor); o.move(cf, escala) a cada quadro. Só no CLIENTE.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit

local OrbeModelo = {}

export type Orb = { move: (cf: CFrame, scale: number) -> (), host: Part, stop: () -> () }

-- diâmetro da bola que se vê no arquivo, em studs (o que gira em volta passa disso)
local WIDE: { [string]: number } = { OrbeRasengan = 1, OrbeAzul = 8, OrbeVermelho = 8, OrbeRoxo = 11 }
local STEP = 1.07 -- as partículas só são refeitas quando o tamanho muda 7%: crescer não custa nada por quadro

type Item = { e: ParticleEmitter, size: NumberSequence, speed: NumberRange, push: Vector3, z: number }

local function scaled(seq: NumberSequence, k: number): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)
	end
	return NumberSequence.new(list)
end

-- `light` = versão leve, para as esferas pequenas nas mãos dos clones: menos partículas e sem lâmpada. nil = o modelo não chegou
function OrbeModelo.new(name: string, cf: CFrame, size: number, life: number, color: Color3, light: boolean?): Orb?
	local host = Modelos.copy(name, 2)
	if not host or not host:IsA("Part") then
		return nil
	end
	local wide = WIDE[name] or 1
	local items: { Item } = {}
	for _, d in ipairs(host:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			d.Rate *= math.min(1, Graphics.Current.Effects) * (if light then 0.45 else 1)
			table.insert(items, { e = d, size = d.Size, speed = d.Speed, push = d.Acceleration, z = d.ZOffset })
		end
	end
	host.CFrame = cf
	host.CastShadow = false
	host.Parent = kit.folder()
	task.delay(life, host.Destroy, host)
	local lamp = if light then nil else kit.light(host, color, math.clamp(size * 9, 10, 60), life, true)
	local last, on = 0, true
	local function move(to: CFrame, scale: number)
		host.CFrame = to
		if (scale > 0.03) ~= on then
			on = not on
			for _, q in ipairs(items) do
				q.e.Enabled = on
			end
		end
		if lamp then
			lamp.Brightness = (5 + math.sin(os.clock() * 37)) * math.clamp(scale, 0, 1)
		end
		local k = math.max(0.02, size * scale / wide)
		if k > last * STEP or k < last / STEP then
			last = k
			for _, q in ipairs(items) do
				q.e.Size = scaled(q.size, k)
				q.e.Speed = NumberRange.new(q.speed.Min * k, q.speed.Max * k)
				q.e.Acceleration = q.push * k
				q.e.ZOffset = q.z * k
			end
		end
	end
	move(cf, 0.05)
	return { move = move, host = host, stop = function()
		host:Destroy()
	end }
end

return OrbeModelo
