--!strict
-- ProceduralPoseLibrary (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > ProceduralPoseLibrary
-- Lê os clipes feitos no Blender (AnimationDefinitions) e entrega a pose de qualquer instante, já interpolada. Também dá nome às
-- poses principais e faz as misturas. Uma pose são 24 números (ver AnimationDefinitions), em graus e studs. Os clipes largos ("Wide", do
-- MovimentoPack, do DashPack, do GolpePack, do EspadaPack, do ZoroPack, do SukunaPack, do IchigoPack, do BankaiPack, do ZangetsuPack, do SaberPack do KatanaPack e do GutsPack) guardam a posição e o giro de cada peça; `Library.body` entrega qualquer um dos dois já como posição das peças.

local Definitions = require(script.Parent:WaitForChild("AnimationDefinitions"))
local Movimento = require(script.Parent:WaitForChild("MovimentoPack"))
local MovimentoV2 = require(script.Parent:WaitForChild("MovimentoV2Pack"))
local Dash = require(script.Parent:WaitForChild("DashPack"))
local Golpes = require(script.Parent:WaitForChild("GolpePack"))
local Espadas = require(script.Parent:WaitForChild("EspadaPack"))
local Zoro = require(script.Parent:WaitForChild("ZoroPack"))
local Sukuna = require(script.Parent:WaitForChild("SukunaPack"))
local SukunaCorte = require(script.Parent:WaitForChild("SukunaCortePack")) -- a tecla G do Sukuna
local Ichigo = require(script.Parent:WaitForChild("IchigoPack"))
local Bankai = require(script.Parent:WaitForChild("BankaiPack"))
local Zangetsu = require(script.Parent:WaitForChild("ZangetsuPack"))
local Saber = require(script.Parent:WaitForChild("SaberPack"))
local Katana = require(script.Parent:WaitForChild("KatanaPack"))
local Rubro = require(script.Parent:WaitForChild("RubroPack")) -- o clique do Ichigo
local IchigoFinal = require(script.Parent:WaitForChild("IchigoFinalPack")) -- o ataque da Bankai
local Guts = require(script.Parent:WaitForChild("GutsPack"))
local TanjiroCena = require(script.Parent:WaitForChild("TanjiroCenaPack"))
local AizenCena = require(script.Parent:WaitForChild("AizenCenaPack"))
local GutsCena = require(script.Parent:WaitForChild("GutsCenaPack"))
local Adapter = require(script.Parent:WaitForChild("R6RigAdapter"))
local Config = require(script.Parent:WaitForChild("AnimationConfig"))
local Library = {}
export type Pose = { number }
local SIZE = 24
Library.Size = SIZE

local DIST = { [1] = true, [2] = true, [3] = true, [19] = true, [23] = true } -- estes são distância, o resto é ângulo
local UNIT = table.create(SIZE, 0.1)
for i in pairs(DIST) do
	UNIT[i] = 0.001
end

-- o mesmo clipe visto no espelho: direita vira esquerda
local PAIR = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, -3, -3, -3, 4, 4, 4, 4, -4, -4, -4, -4, 0 }
local FLIP = { -1, 1, 1, 1, -1, -1, 1, -1, -1, 1, -1, -1, 1, -1, -1, 1, -1, -1, 1, 1, -1, -1, 1, 1 }
local WIDE = 42 -- 6 peças x (posição + quatérnio): tronco, cabeça, braço direito, braço esquerdo, perna direita, perna esquerda
local SWAP = { 0, 0, 1, -1, 1, -1 }
local SIDE = { -1, 1, 1, 1, -1, -1, 1 }
type Clip = Saber.Clip
local function mirror(clip: Clip): Clip
	local data = table.create(#clip.Data, 0)
	if clip.Wide then
		for at = 0, #clip.Data - 1 do
			local part, n = math.floor(at % WIDE / 7), at % 7
			data[at + 1] = clip.Data[at + 1 + SWAP[part + 1] * 7] * SIDE[n + 1]
		end
		return { Time = clip.Time, Loop = clip.Loop, Count = clip.Count, Stride = clip.Stride, Wide = true, Data = data }
	end
	for at = 0, #clip.Data - SIZE, SIZE do
		for n = 1, SIZE do
			data[at + n] = clip.Data[at + n + PAIR[n]] * FLIP[n]
		end
	end
	return { Time = clip.Time, Loop = clip.Loop, Count = clip.Count, Stride = clip.Stride, Data = data }
end

-- o que toca em cada estado: as animações do jogo, com as do pacote por cima (AnimationConfig.Troca)
local Clips: { [string]: Clip } = table.clone(Definitions) :: any
for _, pack in ipairs({ Movimento, MovimentoV2, Dash, Golpes, Espadas, Zoro, Sukuna, SukunaCorte, Ichigo, Bankai, Zangetsu, Saber, Katana, Guts, GutsCena, AizenCena, TanjiroCena, Rubro, IchigoFinal } :: { { [string]: Clip } }) do
	for name, clip in pairs(pack) do
		Clips[name] = clip
	end
end
local stored = table.clone(Clips)
if Config.Pacote then
	for state, name in pairs(Config.Troca) do
		Clips[state] = stored[name] or Clips[state]
	end
	for _, state in ipairs(Config.Espelha) do
		if Clips[state] and not Config.Troca[state .. "B"] then
			Clips[state .. "B"] = mirror(Clips[state])
		end
	end
end
Library.Clips = Clips

function Library.new(): Pose
	return table.create(SIZE, 0)
end

-- pose do clipe de 24 números na fração `u` (0 a 1) escrita em `out`, sem criar tabela nova
function Library.sample(name: string, u: number, out: Pose): Pose
	local clip = Clips[name]
	u = if clip.Loop then u % 1 else math.clamp(u, 0, 1)
	local at = u * clip.Count
	local i = math.min(math.floor(at), clip.Count - 1)
	local k, data = at - i, clip.Data
	local a, b = i * SIZE, (i + 1) * SIZE
	for n = 1, SIZE do
		local v = data[a + n]
		out[n] = (v + (data[b + n] - v) * k) * UNIT[n]
	end
	return out
end

-- posição das peças de qualquer clipe na fração `u`
local PIECES = { "Torso", "Head", "RA", "LA", "RL", "LL" }
local thin = Library.new()
function Library.body(name: string, u: number, out: Adapter.Body): Adapter.Body
	local clip = Clips[name]
	if not clip.Wide then
		return Adapter.solve(Library.sample(name, u, thin), out)
	end
	u = if clip.Loop then u % 1 else math.clamp(u, 0, 1)
	local at = u * clip.Count
	local i = math.min(math.floor(at), clip.Count - 1)
	local k, d = at - i, clip.Data
	local a = i * WIDE
	local j = (1 - k) * 0.001
	k *= 0.001
	for _, key in ipairs(PIECES) do
		local b = a + WIDE
		local spot = CFrame.new(d[a + 1] * j + d[b + 1] * k, d[a + 2] * j + d[b + 2] * k, d[a + 3] * j + d[b + 3] * k,
			d[a + 4] * j + d[b + 4] * k, d[a + 5] * j + d[b + 5] * k, d[a + 6] * j + d[b + 6] * k, d[a + 7] * j + d[b + 7] * k)
		local to: any = out
		to[key] = spot
		a += 7
	end
	out.RH, out.LH = CFrame.identity, CFrame.identity
	local hand = clip.Hand
	if hand then -- a espada gira dentro da mão direita
		local n, m = i * 4, i * 4 + 4
		out.RH = CFrame.new(0, 0, 0, hand[n + 1] * j + hand[m + 1] * k, hand[n + 2] * j + hand[m + 2] * k, hand[n + 3] * j + hand[m + 3] * k, hand[n + 4] * j + hand[m + 4] * k)
		local grip = clip.Grip
		if grip then -- e o cabo muda de lugar no punho
			local g, h = i * 3, i * 3 + 3
			out.RH += Vector3.new(grip[g + 1] * j + grip[h + 1] * k, grip[g + 2] * j + grip[h + 2] * k, grip[g + 3] * j + grip[h + 3] * k)
		end
	end
	local left = clip.Left
	if left then -- a da mão esquerda
		local n, m = i * 4, i * 4 + 4
		out.LH = CFrame.new(0, 0, 0, left[n + 1] * j + left[m + 1] * k, left[n + 2] * j + left[m + 2] * k, left[n + 3] * j + left[m + 3] * k, left[n + 4] * j + left[m + 4] * k)
	end
	return out
end

-- quando um movimento tem várias versões (AnimationConfig.Varia), devolve uma de cada vez
local turnOf: { [string]: number } = {}
function Library.pick(name: string): string
	local list = Config.Varia[name]
	if not list then
		return name
	end
	turnOf[name] = (turnOf[name] or 0) % #list + 1
	return list[turnOf[name]]
end

-- as poses principais: { clipe, fração }
Library.Poses = {
	Idle = { "Idle", 0 }, CombatIdle = { "CombatIdle", 0 }, WalkContact = { "Walk", 0 }, WalkPassing = { "Walk", 0.2 },
	RunContact = { "Run", 0 }, RunPassing = { "Run", 0.31 }, RunStart = { "RunStart", 0.3 }, RunStop = { "RunStop", 0.24 },
	JumpPreparation = { "Jump", 0 }, JumpAscending = { "Jump", 0.6 }, Fall = { "Fall", 0 }, Landing = { "LandHard", 0.12 },
	DashForward = { "DashF", 0.4 }, DashSide = { "DashR", 0.4 }, DashBackward = { "DashB", 0.22 }, Block = { "Block", 0 },
	AttackPreparation = { "Punch2", 0.12 }, AttackRecovery = { "Punch2", 0.7 },
} :: { [string]: { any } }
function Library.pose(name: string, out: Adapter.Body?): Adapter.Body
	local at = Library.Poses[name]
	return Library.body(at[1], at[2], out or Adapter.body())
end

return Library
