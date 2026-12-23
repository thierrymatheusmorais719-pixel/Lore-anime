-- Prévia das animações do bandido (CENA=bandido): as poses e a arma são as REAIS do jogo (BanditPose, BanditMoves);
-- o corpo é um boneco simples no lugar do avatar, porque roupa, cabelo e rosto do catálogo só existem no Roblox.
local RS = game:GetService("ReplicatedStorage")
local Pose = require(RS.Modules.BanditPose)
local GameConfig = require(RS.Modules.GameConfig)
local rgb = Color3.fromRGB
local p = SIM.addPlayer("Jogador", 1)
SIM.setupClient(p, 1600, 900)
p.Character = nil
local folder = Instance.new("Folder")
folder.Name = "Enemies"
folder.Parent = workspace
local SHIRT, PANTS, SKIN, BOOT = rgb(112, 62, 44), rgb(58, 52, 54), GameConfig.EnemySkins.Bandido.SkinColor, rgb(44, 32, 26)
local LOOK = { UpperTorso = SHIRT, LowerTorso = rgb(46, 34, 28), RightUpperArm = SHIRT, LeftUpperArm = SHIRT, RightUpperLeg = PANTS, LeftUpperLeg = PANTS, RightLowerLeg = PANTS, LeftLowerLeg = PANTS, RightFoot = BOOT, LeftFoot = BOOT }
local list = {
	{ Pose.idle(0.4) }, { Pose.idle(6.2) }, { Pose.sneak(1, 0.9) }, { Pose.sneak(2, 0.9 + math.pi) }, { Pose.run(0, 1.2) }, { Pose.guard(0.5) }, { Pose.strike(1, 0.27) }, { Pose.strike(1, 0.55) }, { Pose.strike(3, 0.55) }, { Pose.hurt() },
}
local models = {}
for i, item in ipairs(list) do
	local m = SIM.makeR15(1)
	m:SetAttribute("EnemyId", if i == 6 then "Pirata" else "Bandido")
	m.Parent = folder
	m:PivotTo(CFrame.new(((i - 1) % 5 - 2) * 5.4 + (if i > 5 then 1.2 else 0), 3, if i > 5 then 4 else -5) * CFrame.Angles(0, math.rad(180 + 38), 0))
	models[i] = m
end
workspace.CurrentCamera.CFrame = CFrame.new(0, 6, 20)
for _, s in ipairs(GAME.client) do
	if s.Name == "BanditMoves" then
		SIM.runScript(s)
	end
end
SIM.frames(3)
local parts = {}
local function j(t, f)
	local o = {}
	for i, v in ipairs(t) do
		o[i] = string.format(f, v)
	end
	return "[" .. table.concat(o, ",") .. "]"
end
local function add(shape, size, cf, c, mat)
	table.insert(parts, string.format('{"s":"%s","z":%s,"p":%s,"r":%s,"c":[%d,%d,%d],"m":"%s","t":0}', shape, j({ size.X, size.Y, size.Z }, "%.3f"), j({ cf.p.X, cf.p.Y, cf.p.Z }, "%.3f"), j({ table.unpack(cf.r) }, "%.4f"), c.R * 255, c.G * 255, c.B * 255, mat))
end
add("Block", Vector3.new(400, 1, 400), CFrame.new(0, -0.5, 0), rgb(150, 126, 92), "Ground")
for i, m in ipairs(models) do
	for joint, limb in pairs(Pose.Joints) do
		m[limb][joint].Transform = Pose.cframe(joint, list[i][1], 1)
	end
	local all, cfs = __MOCK_SOLVE(m)
	for _, d in ipairs(all) do
		if d.Name ~= "HumanoidRootPart" and cfs[d] then
			local blade = d.Parent.Name == "HandBlade"
			add(if blade then (if d.ClassName == "WedgePart" then "Wedge" else "Block") elseif d.Name == "Head" then "Head" else "Rounded", d.Size, cfs[d], if blade then d.Color else LOOK[d.Name] or SKIN, if blade then d.Material.Name else "Fabric")
		end
	end
	local head = cfs[m.Head]
	add("Rounded", Vector3.new(1.36, 0.5, 1.36), head * CFrame.new(0, 0.5, 0.04), rgb(60, 38, 26), "Fabric") -- cabelo
	add("Rounded", Vector3.new(1.3, 0.42, 1.3), head * CFrame.new(0, -0.3, -0.01), rgb(150, 40, 36), "Fabric") -- lenço
	for side = -1, 1, 2 do
		add("Ball", Vector3.one * 0.16, head * CFrame.new(side * 0.25, 0.08, -0.58), rgb(20, 16, 16), "Fabric")
	end
end
print(string.format('SCENE bandido {"player":{"p":[0,3,0],"aura":[255,255,255],"awake":false,"hide":true},"parts":[%s],"boards":[],"fx":[],"vfx":[],"moods":[{"haze":[255,214,190],"decay":[120,100,170],"shade":[135,140,175],"tint":[255,246,236],"clock":16.2}]}', table.concat(parts, ",")))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
