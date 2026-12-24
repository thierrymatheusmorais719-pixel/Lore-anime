-- Exporta a Vila vista de cima (peça por peça) para tools/preview/planta.py desenhar a planta e procurar coisas sobrepostas.
for _, s in ipairs(GAME.server) do
	if s.Name == "MapBuilder" or s.Name == "MapService" or s.Name == "Pousadas" or s.Name == "QuestService" then
		SIM.runScript(s)
	end
end
SIM.run(3)
local id = 0
local function dump(kind, inst)
	local parts = {}
	if inst:IsA("BasePart") then
		table.insert(parts, inst)
	end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	id += 1
	for _, p in ipairs(parts) do
		local cf = p.CFrame
		if math.abs(cf.p.X) < 480 and math.abs(cf.p.Z) < 480 and cf.p.Y > -30 and (p.Transparency or 0) < 0.95 then
			local r = cf.r
			print(string.format("P\t%d\t%s\t%s\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%s\t%d,%d,%d\t%s\t%s", id, kind, p.Name, cf.p.X, cf.p.Y, cf.p.Z, p.Size.X, p.Size.Y, p.Size.Z,
				table.concat({ r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] }, ","), p.Color.R * 255, p.Color.G * 255, p.Color.B * 255, tostring(p.Shape and p.Shape.Name), tostring(p.CanCollide)))
		end
	end
end
local vila = workspace.Islands.Vila
for _, c in ipairs(vila:GetChildren()) do
	if c.Name ~= "Decoration" and c.Name ~= "Dirt" and c.Name ~= "Base" then
		dump(c.Name, c)
	end
end
for _, c in ipairs(vila.Decoration:GetChildren()) do
	dump(c.Name, c)
end
for _, name in ipairs({ "Pousadas", "QuestNpcs", "Maps" }) do
	local f = workspace:FindFirstChild(name)
	for _, c in ipairs(f and f:GetChildren() or {}) do
		dump(name .. ":" .. c.Name, c)
	end
end
