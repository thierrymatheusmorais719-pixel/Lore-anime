--!strict
-- CenaBankai (ModuleScript) — ReplicatedStorage > Modules > CenaBankai
-- A CENA DO DESPERTAR DO ICHIGO, igual à do arquivo Bankai_OS.rbxl do dono do jogo: o corpo (AnimationSystem > BankaiPack), a câmera, as duas espadas e todos os efeitos
-- (Modelos > IchigoBankai e IchigoEspadas) com a hora de cada um tirada do arquivo (IchigoDados.Bankai, 60 quadros por segundo). O arquivo não tem som: os daqui são os do jogo.
-- Todos em volta veem o corpo e os efeitos; a câmera é só de quem despertou. Não há nome nem título na tela. Só desenho: a proteção e o corpo parado são do servidor.

local Audio = require(script.Parent:WaitForChild("Audio"))
local Dados = require(script.Parent:WaitForChild("IchigoDados"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local VfxIchigo = require(script.Parent:WaitForChild("VfxIchigo"))
local PRIORITY = require(script.Parent:WaitForChild("AnimationSystem"):WaitForChild("AnimationConfig")).Prioridade
local kit, V, CF = K.kit, K.V, K.CF

local CenaBankai = {}
local Cena = Dados.Bankai
CenaBankai.Time = GameConfig.Awakening.BankaiScene
CenaBankai.Swap = Cena.troca -- a espada selada vira a da Bankai
type Lens = { shake: (number, number) -> (), flash: (Color3, number) -> () }

-- um número por quadro da cena, no segundo t. `cut` = não mistura os dois lados de um corte da câmera
local FPS = 60
local LAST = #Cena.camera / 8 - 1
local function lens(t: number): (CFrame, number)
	local f = math.clamp(t * FPS, 0, LAST)
	local i = math.min(math.floor(f), LAST - 1)
	local u = f - i
	for _, cut in ipairs(Cena.corta) do
		if i + 1 == math.floor(cut * FPS + 0.5) then
			u = 0
		end
	end
	local list, a, b = Cena.camera, i * 8, (i + 1) * 8
	local function at(o: number): CFrame
		return CF(list[o + 1] / 1000, list[o + 2] / 1000, list[o + 3] / 1000, list[o + 4] / 1000, list[o + 5] / 1000, list[o + 6] / 1000, list[o + 7] / 1000)
	end
	return at(a):Lerp(at(b), u), (list[a + 8] + (list[b + 8] - list[a + 8]) * u) / 1000
end
CenaBankai.lens = lens

-- a câmera do arquivo, medida a partir do corpo parado (`body`): lugar, para onde olha, abertura e inclinação a cada quadro
function CenaBankai.shots(body: CFrame): { any }
	local list = {}
	local edges = table.clone(Cena.corta)
	table.insert(edges, 1, 0)
	table.insert(edges, Cena.dura)
	for i = 1, #edges - 1 do
		local from, to = edges[i], edges[i + 1]
		table.insert(list, { At = from, Eye = V(0, 0, 0), Look = V(0, 0, -1), Cut = true, Move = function(u: number)
			local view, fov = lens(math.min(from + (to - from) * u, to - (if i < #edges - 1 then 0.5 / FPS else 0)))
			local cf = body * view
			local far = math.max(3, (body.Position - cf.Position):Dot(cf.LookVector)) -- o alvo fica na altura do corpo: a parede entre os dois é a que importa
			local look = cf.Position + cf.LookVector * far
			local plain = CFrame.lookAt(cf.Position, look)
			local roll = math.deg(math.atan2(-cf.UpVector:Dot(plain.RightVector), cf.UpVector:Dot(plain.UpVector)))
			return cf.Position, look, fov, roll
		end })
	end
	table.insert(list, { At = Cena.dura, Eye = V(0, 0, 0), Look = V(0, 0, -1), Cut = true, Move = (list[#list] :: any).Move })
	return list
end

local SOUNDS: { { any } } = { { 0, "Awaken", 0.9, 0.8 }, { 1.75, "Slam", 0.7, 0.8 }, { Cena.troca - 0.1, "Impact", 0.9, 0.8 }, { Cena.troca, "Lamina", 0.9, 0.7 }, { 5.5, "Vento", 0.6, 0.8 }, { 8.75, "Lamina", 1, 0.6 } }

-- o inimigo parado na frente tapava a câmera: some só na tela de quem despertou e volta no fim. Devolve a função que desfaz
local CLEAR = 45 -- studs em volta do corpo
local function clearStage(center: Vector3): () -> ()
	local hidden: { [BasePart | Decal]: number } = {}
	local signs: { BillboardGui } = {}
	local enemies = workspace:FindFirstChild("Enemies")
	for _, model in ipairs(if enemies then enemies:GetChildren() else {}) do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - center).Magnitude < CLEAR then
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") then
					hidden[d] = d.LocalTransparencyModifier
					d.LocalTransparencyModifier = 1
				elseif d:IsA("BillboardGui") and d.Enabled then
					d.Enabled = false
					table.insert(signs, d)
				end
			end
		end
	end
	return function()
		for part, was in pairs(hidden) do
			part.LocalTransparencyModifier = was
		end
		for _, sign in ipairs(signs) do
			sign.Enabled = true
		end
	end
end

-- `who` = jogador; `char` = corpo dele; `mine` só para quem despertou
function CenaBankai.play(who: Player, char: Model, mine: Lens?)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local base = K.aim(root.Position, root.CFrame.LookVector * V(1, 0, 1))
	local function alive(): boolean
		return char.Parent ~= nil and root.Parent ~= nil and who.Character == char and who:GetAttribute("Awakened") == true
	end
	local restore = if mine then clearStage(base.Position) else nil
	char:SetAttribute("EmCena", true) -- a aura e o contorno do Despertar esperam a cena acabar
	HeroMoves.clip(char, "IchigoBankai", nil, true, PRIORITY.Habilidade)
	Espada.veil(char, Cena.dura)
	VfxIchigo.sword(char, "Selada", "Right Arm", Cena.troca)
	task.delay(Cena.troca, function()
		if alive() then
			VfxIchigo.sword(char, "Bankai", "Right Arm", Cena.dura - Cena.troca, Cena.troca)
		end
	end)
	for _, s in ipairs(SOUNDS) do
		task.delay(s[1], function()
			if alive() then
				Audio.play(s[2], s[3], s[4], if mine then nil else base.Position)
			end
		end)
	end
	local share = math.min(1, Graphics.Current.Effects)
	local model = if share > 0 then Modelos.copy("IchigoBankai", 3) else nil
	-- cada peça: as do chão, do ar e do raio ficam no lugar; as do corpo seguem a parte dele
	local still: { [string]: BasePart } = {}
	local homes: { [BasePart]: CFrame } = {}
	local ride: { { part: BasePart, limb: BasePart, home: CFrame } } = {}
	local things: { [string]: any } = {}
	if model then
		local LIMB = { corpo = "HumanoidRootPart", cabeca = "Head", tronco = "Torso", braco = "Right Arm" }
		for place, name in pairs(Cena.lugar) do
			local part = model:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				homes[part] = part.CFrame
				local limb = LIMB[place] and char:FindFirstChild(LIMB[place])
				if limb and limb:IsA("BasePart") then
					table.insert(ride, { part = part, limb = limb, home = part.CFrame })
					part.CFrame = limb.CFrame * part.CFrame
				else
					still[place] = part
					part.CFrame = base * part.CFrame
				end
			end
		end
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Beam") then
				d.Enabled = false
				things[d.Name] = d
				if d:IsA("ParticleEmitter") and share < 1 then
					d.Rate *= share
				end
			end
		end
		model.Parent = kit.folder()
	end
	task.spawn(function()
		local fired, column = 1, still.feixe
		local started = os.clock()
		while true do
			local t = os.clock() - started
			if not alive() or t >= Cena.dura then
				break
			end
			for _, r in ipairs(ride) do
				r.part.CFrame = K.limb(r.limb) * r.home
			end
			if column then -- o raio sobe do fundo da terra e depois volta para ela
				local x = (t - Cena.sobeDesde) * FPS
				local i = math.clamp(math.floor(x), 0, #Cena.sobe - 2)
				local y = Cena.sobe[i + 1] + (Cena.sobe[i + 2] - Cena.sobe[i + 1]) * math.clamp(x - i, 0, 1)
				column.CFrame = base * CF(0, y, 0) * homes[column]
			end
			for _, l in ipairs(Cena.liga) do
				local thing = things[l[3]]
				local on = t >= l[1] and t < l[2]
				if thing and thing.Enabled ~= on and (on or t < l[2] + 0.5) then
					thing.Enabled = on
				end
			end
			while Cena.estoura[fired] and t >= Cena.estoura[fired][1] do
				local e = Cena.estoura[fired]
				if things[e[2]] then
					things[e[2]]:Emit(if e[3] <= 3 then e[3] else math.max(1, math.floor(e[3] * share)))
				end
				if mine and (fired == 1 or Cena.estoura[fired - 1][1] ~= e[1]) then
					mine.shake(0.7, 0.4)
				end
				fired += 1
			end
			task.wait()
		end
		for _, thing in pairs(things) do
			thing.Enabled = false
		end
		if restore then
			restore()
		end
		if char.Parent then
			char:SetAttribute("EmCena", nil)
			HeroMoves.stop(char, "IchigoBankai")
		end
		for _, name in ipairs({ "EspadaDaCena" }) do -- caiu no meio da cena: a espada dela não fica na mão
			local left = char:FindFirstChild(name)
			if left then
				left:Destroy()
			end
		end
		if model then
			task.wait(3.1) -- a última partícula do arquivo dura 3 s
			model:Destroy()
		end
	end)
end

return CenaBankai
