--!strict
-- VfxPecas (ModuleScript) — ReplicatedStorage > Modules > VfxPecas
-- Toca as PEÇAS DE EFEITO dos arquivos do dono do jogo (ReplicatedStorage > Modelos, feitas por tools/modelos/pecas.py) do jeito que elas vieram: a cor, a imagem, o tamanho
-- e a quantidade de cada partícula são os do arquivo (atributos EmitCount e EmitDelay). Aqui só se decide onde a peça fica, quando estoura e quando apaga.
-- Tudo se apaga sozinho, há um limite de peças vivas e a qualidade gráfica diminui a quantidade. Só desenho, só no CLIENTE.

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local kit = require(script.Parent:WaitForChild("Vfx")).kit

local VfxPecas = {}
VfxPecas.Most = 40 -- peças vivas ao mesmo tempo, somando todos os jogadores
export type Peca = { part: BasePart, parts: { ParticleEmitter }, trails: { Trail }, beams: { Beam }, lights: { PointLight }, link: RBXScriptConnection?, gone: boolean }
local alive = 0
function VfxPecas.count(): number
	return alive
end

local function mold(set: string, path: string): Instance?
	local found: Instance? = Modelos.find(set, 2)
	for name in string.gmatch(path, "[^/]+") do
		found = found and found:FindFirstChild(name)
	end
	return found
end
local function grown(seq: NumberSequence, k: number): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)
	end
	return NumberSequence.new(list)
end

-- traz a peça `path` ("LightAxes/disappear") do conjunto `set`, parada em `cf` e apagada. `life` = segundos até ela sumir de vez; `size` = vezes o tamanho do arquivo
function VfxPecas.new(set: string, path: string, cf: CFrame, life: number, size: number?): Peca?
	if alive >= VfxPecas.Most or Graphics.Current.Effects <= 0 or not kit.visible(cf.Position) then
		return nil
	end
	local found = mold(set, path)
	if not found or not found:IsA("BasePart") then
		return nil
	end
	local part = found:Clone()
	local one: Peca = { part = part, parts = {}, trails = {}, beams = {}, lights = {}, link = nil, gone = false }
	local k = size or 1
	for _, d in ipairs(part:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			d.Enabled = false
			if k ~= 1 then
				d.Size, d.Speed, d.Acceleration = grown(d.Size, k), NumberRange.new(d.Speed.Min * k, d.Speed.Max * k), d.Acceleration * k
			end
			table.insert(one.parts, d)
		elseif d:IsA("Trail") then
			d.Enabled = false
			table.insert(one.trails, d)
		elseif d:IsA("Beam") then
			if k ~= 1 then
				d.Width0 *= k
				d.Width1 *= k
			end
			table.insert(one.beams, d)
		elseif d:IsA("PointLight") then
			d.Enabled = false
			table.insert(one.lights, d)
		elseif d:IsA("Attachment") and k ~= 1 then
			d.CFrame = CFrame.new(d.Position * k) * d.CFrame.Rotation
		elseif d:IsA("BasePart") then -- peça dentro da peça: vai junto
			local at = d.CFrame
			if k ~= 1 then
				d.Size *= k
				at = CFrame.new(at.Position * k) * at.Rotation
			end
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = part, d, at
			w.Parent = d
			d.Anchored = false
		end
	end
	if k ~= 1 then
		part.Size *= k
	end
	part.CFrame = cf
	part.Parent = kit.folder()
	alive += 1
	task.delay(life, VfxPecas.drop, one)
	return one
end
function VfxPecas.drop(one: Peca?)
	if one and not one.gone then
		one.gone = true
		alive -= 1
		if one.link then
			one.link:Disconnect()
		end
		one.part:Destroy()
	end
end

-- prende numa parte do corpo (como o arquivo faz com a mão)
function VfxPecas.weld(one: Peca?, to: BasePart?, offset: CFrame)
	if one and to then
		one.part.CFrame = to.CFrame * offset
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = to, one.part, offset
		w.Parent = one.part
		one.part.Anchored = false
	end
end
-- vai para onde `where` disser a cada quadro; nil = para onde está
function VfxPecas.follow(one: Peca?, where: (t: number) -> CFrame?)
	if not one then
		return
	end
	local began = os.clock()
	one.link = RunService.Heartbeat:Connect(function()
		local cf = where(os.clock() - began)
		if cf then
			one.part.CFrame = cf
		end
	end)
end

-- ESTOURA todas as partículas. `count` = quantas de cada (sem ele, o número do arquivo)
function VfxPecas.emit(one: Peca?, count: number?)
	if not one then
		return
	end
	local share = math.clamp(Graphics.Current.Effects, 0.3, 1)
	for _, e in ipairs(one.parts) do
		local n = count or (e:GetAttribute("EmitCount") :: number?) or 30
		if n > 0 then
			n = if n <= 3 then n else math.max(2, math.floor(n * share + 0.5))
			task.delay(math.max(0.02, (e:GetAttribute("EmitDelay") :: number?) or 0), function() -- no mesmo quadro em que a peça nasce o Roblox pode ignorar o estouro
				if not one.gone then
					e:Emit(n)
				end
			end)
		end
	end
	VfxPecas.shine(one, nil)
end
-- liga (ou desliga) o que fica saindo: partículas e rastros. `rate` = vezes o ritmo do arquivo
function VfxPecas.on(one: Peca?, yes: boolean, rate: number?)
	if not one then
		return
	end
	local share = math.clamp(Graphics.Current.Effects, 0.3, 1) * (rate or 1)
	for _, e in ipairs(one.parts) do
		local home = (e:GetAttribute("Ritmo") :: number?) or e.Rate
		if not e:GetAttribute("Ritmo") then
			e:SetAttribute("Ritmo", home)
		end
		e.Rate = home * share
		e.Enabled = yes
	end
	for _, t in ipairs(one.trails) do
		t.Enabled = yes
	end
	if yes then
		VfxPecas.shine(one, nil)
	end
end
-- luz: `fade` = segundos até apagar; nil = acende com o brilho do arquivo
function VfxPecas.shine(one: Peca?, fade: number?)
	if not one then
		return
	end
	for _, l in ipairs(one.lights) do
		if fade then
			TweenService:Create(l, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0 }):Play()
		else
			l.Enabled = Graphics.Current.Lights
		end
	end
end
-- faixas de luz: afinam até sumir em `time` segundos
function VfxPecas.thin(one: Peca?, time: number)
	if not one then
		return
	end
	for _, b in ipairs(one.beams) do
		TweenService:Create(b, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Width0 = 0, Width1 = 0 }):Play()
	end
end

local loaded: { [string]: boolean } = {}
function VfxPecas.preload(set: string) -- baixa malhas e imagens antes do primeiro uso
	if loaded[set] then
		return
	end
	loaded[set] = true
	task.spawn(function()
		local shelf = Modelos.find(set, 10)
		if shelf then
			pcall(function()
				ContentProvider:PreloadAsync(shelf:GetDescendants())
			end)
		end
	end)
end

return VfxPecas
