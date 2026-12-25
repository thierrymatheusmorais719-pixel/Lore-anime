--!strict
-- ProceduralPoseLibrary (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > ProceduralPoseLibrary
-- Lê os clipes feitos no Blender (AnimationDefinitions) e entrega a pose de qualquer instante, já interpolada. Também dá nome às
-- poses principais e faz as misturas. Uma pose são 24 números (ver AnimationDefinitions), em graus e studs.

local Clips = require(script.Parent:WaitForChild("AnimationDefinitions"))
local Library = {}
export type Pose = { number }
local SIZE = 24
Library.Clips = Clips
Library.Size = SIZE

local DIST = { [1] = true, [2] = true, [3] = true, [19] = true, [23] = true } -- estes são distância, o resto é ângulo
local UNIT = table.create(SIZE, 0.1)
for i in pairs(DIST) do
	UNIT[i] = 0.001
end

function Library.new(): Pose
	return table.create(SIZE, 0)
end

-- pose do clipe na fração `u` (0 a 1) escrita em `out`, sem criar tabela nova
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

-- soma `from` x `k` em `into`
function Library.add(into: Pose, from: Pose, k: number)
	for n = 1, SIZE do
		into[n] += from[n] * k
	end
end
function Library.clear(into: Pose)
	for n = 1, SIZE do
		into[n] = 0
	end
end
function Library.lerp(into: Pose, goal: Pose, k: number)
	for n = 1, SIZE do
		into[n] += (goal[n] - into[n]) * k
	end
end

-- as poses principais: { clipe, fração }
Library.Poses = {
	Idle = { "Idle", 0 }, CombatIdle = { "CombatIdle", 0 }, WalkContact = { "Walk", 0 }, WalkPassing = { "Walk", 0.2 },
	RunContact = { "Run", 0 }, RunPassing = { "Run", 0.31 }, RunStart = { "RunStart", 0.3 }, RunStop = { "RunStop", 0.24 },
	JumpPreparation = { "Jump", 0 }, JumpAscending = { "Jump", 0.6 }, Fall = { "Fall", 0 }, Landing = { "LandHard", 0.12 },
	DashForward = { "DashF", 0.4 }, DashSide = { "DashR", 0.4 }, DashBackward = { "DashB", 0.22 }, Block = { "Block", 0 },
	AttackPreparation = { "Punch2", 0.12 }, AttackRecovery = { "Punch2", 0.7 },
} :: { [string]: { any } }
function Library.pose(name: string, out: Pose?): Pose
	local at = Library.Poses[name]
	return Library.sample(at[1], at[2], out or Library.new())
end

return Library
