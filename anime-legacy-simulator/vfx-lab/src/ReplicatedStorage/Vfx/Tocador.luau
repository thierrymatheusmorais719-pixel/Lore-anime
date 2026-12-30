--!strict
-- Tocador (ModuleScript) — ReplicatedStorage > Vfx > Tocador. Só no CLIENTE.
-- Liga, atualiza e desliga efeitos. É a única porta de entrada: ninguém chama os módulos de Efeitos diretamente.
--   Tocador.toca(id, personagem, { p = parametros, meu = bool, alvo = Vector3 })  -> Vivo?   (golpe ou cena)
--   Tocador.veste(personagem, id ou nil, p)                                      -> Vivo?   (aura; troca com transição)
--   Tocador.paraTudo()

local Relogio = require(script.Parent:WaitForChild("Relogio"))
local Qualidade = require(script.Parent:WaitForChild("Qualidade"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Corpo = require(script.Parent:WaitForChild("Corpo"))
local Config = require(script.Parent:WaitForChild("Config"))
local Efeitos = script.Parent:WaitForChild("Efeitos")

local Tocador = {}

local LONGE = 260 -- studs: mais longe que isso o efeito descansa
local ENTRA, SAI = 0.7, 0.6 -- segundos da aura aparecendo e sumindo

export type Vivo = { id: string, ctx: Kit.Ctx, para: (agora: boolean?) -> (), acabou: () -> boolean }

local raiz: Folder? = nil
local vivos: { Vivo } = {}
local auras: { [Model]: Vivo } = {}

local function pasta(): Folder
	local r = raiz
	if not r or not r.Parent then
		r = Instance.new("Folder")
		r.Name = "VfxVivos"
		r.Parent = workspace
		raiz = r
	end
	return r :: Folder
end

local function comeca(id: string, personagem: Model, opcoes: { [string]: any }?): Vivo?
	local o: { [string]: any } = opcoes or {}
	local ficha = Config.Efeitos[id]
	local modulo = Efeitos:FindFirstChild(id)
	local corpo = Corpo.de(personagem)
	if not ficha or not modulo or not corpo then
		return nil
	end
	local cam = workspace.CurrentCamera
	if cam and not o.meu and (cam.CFrame.Position - corpo.raiz.Position).Magnitude > LONGE and ficha.Tipo ~= "Aura" then
		return nil -- golpe que ninguém vê
	end
	if #vivos >= Qualidade.nivel().Efeitos then
		if ficha.Tipo == "Aura" and not o.meu then
			return nil
		end
		for _, v in vivos do -- abre espaço: sai o golpe mais antigo de outra pessoa
			if not v.ctx.meu and Config.Efeitos[v.id].Tipo ~= "Aura" then
				v.para(true)
				break
			end
		end
	end

	local p = Config.padrao(id)
	for nome, valor in o.p or {} do
		p[nome] = valor
	end
	local ctx = Kit.novo(corpo, p, o.meu == true, pasta())
	ctx.alvo = o.alvo
	if o.avisa then
		ctx.avisa = o.avisa
	end
	local aura = ficha.Tipo == "Aura"
	ctx.nivel = if aura then 0 else 1

	local morto, saida = false, 0
	local passo = 0
	local vivo = {} :: Vivo
	local function acaba()
		if morto then
			return
		end
		morto = true
		Relogio.solta(passo)
		ctx.escopo:limpa()
		local i = table.find(vivos, vivo)
		if i then
			table.remove(vivos, i)
		end
		if auras[personagem] == vivo then
			auras[personagem] = nil
		end
	end
	vivo.id, vivo.ctx = id, ctx
	vivo.acabou = function()
		return morto
	end
	vivo.para = function(agora: boolean?)
		if agora or not aura then
			acaba()
		elseif not ctx.saindo then
			ctx.saindo = true
			for _, em in ctx.emissores do
				em.Enabled = false -- as partículas que já nasceram terminam a vida delas
			end
		end
	end

	-- se a montagem falhar no meio, o que já foi criado sai junto
	local ok, erro = xpcall(require(modulo) :: any, debug.traceback, ctx)
	if not ok then
		ctx.escopo:limpa()
		warn(`[Vfx] {id} não montou: {erro}`)
		return nil
	end
	for _, s in ficha.Sons or {} do
		local som: Sound? = nil
		ctx.em(s.t, function()
			local novo = Instance.new("Sound")
			novo.SoundId, novo.Volume = s.id, s.volume
			novo.PlaybackSpeed = s.tom * ctx.sorte:NextNumber(0.95, 1.05) * math.clamp(p.Velocidade or 1, 0.5, 1.5)
			novo.RollOffMaxDistance = 180
			novo.Parent = corpo.raiz
			ctx.escopo:guarda(novo)
			novo:Play()
			som = novo
		end)
		if s.ate then
			ctx.em(s.t + s.ate, function()
				if som then
					som:Stop()
				end
			end)
		end
	end
	table.sort(ctx.marcas, function(a, b)
		return a.quando < b.quando
	end)

	local proxima, descansa, olha = 1, false, 0
	local function quadro(dt: number)
		if personagem.Parent == nil or corpo.raiz.Parent == nil then
			acaba() -- o personagem renasceu ou saiu do jogo
			return
		end
		if aura then
			olha -= dt
			if olha <= 0 then -- duas vezes por segundo vê se vale a pena desenhar
				olha = 0.5
				local c = workspace.CurrentCamera
				local dorme = c ~= nil and (c.CFrame.Position - corpo.raiz.Position).Magnitude > LONGE
				if dorme ~= descansa then
					descansa = dorme
					ctx.pasta.Parent = if dorme then nil else pasta()
				end
			end
			if descansa then
				if ctx.saindo then
					acaba()
				end
				return
			end
		end
		if ctx.parado > 0 then -- pausa de impacto: o desenho congela, o jogo não
			ctx.parado -= dt
			return
		end
		local passa = dt * (p.Velocidade or 1)
		ctx.t += passa
		if aura then
			ctx.nivel = if ctx.saindo then math.max(0, ctx.nivel - passa / SAI) else math.min(1, ctx.nivel + passa / ENTRA)
			if ctx.saindo then
				saida += passa
			end
		end
		while ctx.marcas[proxima] and ctx.marcas[proxima].quando <= ctx.t do
			local m = ctx.marcas[proxima]
			proxima += 1
			m.faz()
		end
		for _, f in ctx.passos do
			f(passa)
		end
		if (aura and saida > SAI + 1.2) or (not aura and ctx.t >= (ficha.Duracao or 3)) then
			acaba()
		end
	end
	passo = Relogio.liga(quadro, acaba)
	table.insert(vivos, vivo)
	return vivo
end

function Tocador.toca(id: string, personagem: Model, opcoes: { [string]: any }?): Vivo?
	return comeca(id, personagem, opcoes)
end

-- Uma aura por personagem. Vestir outra faz a antiga sair enquanto a nova entra; `nil` tira.
function Tocador.veste(personagem: Model, id: string?, p: { [string]: any }?, meu: boolean?): Vivo?
	local antiga = auras[personagem]
	if antiga then
		auras[personagem] = nil
		antiga.para()
	end
	if not id then
		return nil
	end
	local nova = comeca(id, personagem, { p = p, meu = meu })
	if nova then
		auras[personagem] = nova
	end
	return nova
end

function Tocador.aura(personagem: Model): Vivo?
	return auras[personagem]
end

function Tocador.paraTudo()
	for _, v in table.clone(vivos) do
		v.para(true)
	end
end

function Tocador.conta(): { [string]: number }
	local n = Kit.conta(pasta())
	n.Efeitos = #vivos
	return n
end

return Tocador
