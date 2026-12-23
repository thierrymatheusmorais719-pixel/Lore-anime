-- Roda o MapBuilder e o MapService REAIS no simulador e imprime Workspace.Islands e Workspace.Maps no formato .model.json do Rojo.
for _, s in ipairs(GAME.server) do
	if s.Name == "MapBuilder" or s.Name == "MapService" then
		SIM.runScript(s)
	end
end
SIM.run(1)
local SKIP = { Parent = true, ClassName = true, Name = true, AssemblyLinearVelocity = true, AbsolutePosition = true, AbsoluteSize = true, Visible = true, Touched = true }
local NUMSEQ = { Size = true, Transparency = true }
local function n(x)
	return string.format("%.6g", x)
end
local function list(...)
	local t = { ... }
	for i, v in ipairs(t) do
		t[i] = n(v)
	end
	return "[" .. table.concat(t, ",") .. "]"
end
local function str(s)
	return '"' .. s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
end
local function sequence(v, isColor)
	local keys = {}
	if type(v[1]) == "table" and v[1].R == nil then
		for _, k in ipairs(v[1]) do
			table.insert(keys, { k[1], k[2] })
		end
	else
		keys = { { 0, v[1] }, { 1, v[2] or v[1] } }
	end
	local out = {}
	for _, k in ipairs(keys) do
		local val = isColor and ('"color":' .. list(k[2].R, k[2].G, k[2].B)) or ('"value":' .. n(k[2]) .. ',"envelope":0')
		table.insert(out, '{"time":' .. n(k[1]) .. "," .. val .. "}")
	end
	return string.format('{"%s":{"keypoints":[%s]}}', isColor and "ColorSequence" or "NumberSequence", table.concat(out, ","))
end
local function value(class, key, v)
	local t = type(v)
	if t == "number" then
		return n(v)
	elseif t == "boolean" then
		return tostring(v)
	elseif t == "string" then
		return str(v)
	end
	local kind = typeof(v)
	if kind == "Vector3" then
		return list(v.X, v.Y, v.Z)
	elseif kind == "Color3" then
		return list(v.R, v.G, v.B)
	elseif kind == "CFrame" then
		local r, u, l = v.RightVector, v.UpVector, v.LookVector
		return '{"CFrame":{"position":' .. list(v.Position.X, v.Position.Y, v.Position.Z) .. ',"orientation":['
			.. list(r.X, u.X, -l.X) .. "," .. list(r.Y, u.Y, -l.Y) .. "," .. list(r.Z, u.Z, -l.Z) .. "]}}"
	elseif class == "ParticleEmitter" and key == "Color" then
		return sequence(v, true)
	elseif class == "ParticleEmitter" and NUMSEQ[key] then
		return sequence(v, false)
	elseif class == "ParticleEmitter" and v[1] ~= nil then
		return '{"NumberRange":' .. list(v[1], v[2] or v[1]) .. "}"
	elseif type(v.X) == "table" then
		return '{"UDim2":[' .. list(v.X.Scale, v.X.Offset) .. "," .. list(v.Y.Scale, v.Y.Offset) .. "]}"
	elseif type(v.X) == "number" then
		return list(v.X, v.Y)
	elseif type(v.Name) == "string" then
		return str(v.Name) -- Enum
	end
	error("tipo não suportado: " .. class .. "." .. key)
end
local function node(inst)
	local class = inst.ClassName
	local props, attrs, kids = {}, {}, {}
	for k, v in pairs(rawget(inst, "_props")) do
		if not SKIP[k] and type(v) ~= "function" then
			table.insert(props, str(k) .. ":" .. value(class, k, v))
		end
	end
	for k, v in pairs(rawget(inst, "_attrs")) do
		local text = value(class, k, v)
		table.insert(attrs, str(k) .. ":" .. (if typeof(v) == "Vector3" then '{"Vector3":' .. text .. "}" else text)) -- atributo precisa dizer o tipo
	end
	table.sort(props)
	table.sort(attrs)
	for _, c in ipairs(inst:GetChildren()) do
		table.insert(kids, node(c))
	end
	return string.format('{"name":%s,"className":"%s","properties":{%s},"attributes":{%s},"children":[%s]}', str(inst.Name), class,
		table.concat(props, ","), table.concat(attrs, ","), table.concat(kids, ","))
end
print("MAPA Islands " .. node(workspace.Islands))
print("MAPA Maps " .. node(workspace.Maps))
