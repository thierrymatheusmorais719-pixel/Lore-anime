-- as imagens de superfície (SkinTexture) de um bicho, para a foto usar as mesmas do jogo
function skinMaps(species, wanted)
	local RS = game:GetService("ReplicatedStorage")
	local looks, tiles, Skin, Sea = {}, {}, require(RS.Modules.SkinTexture), require(RS.Modules.SeaMesh)
	for _, look in ipairs(wanted) do
		local content
		task.spawn(function() content = Skin.get(look) end)
		while not content do SIM.frames(5) end
		local img, out = content.Object, {}
		for n = 0, buffer.len(img.pixels) - 1, 4 do table.insert(out, string.format("%02x%02x%02x", buffer.readu8(img.pixels, n), buffer.readu8(img.pixels, n + 1), buffer.readu8(img.pixels, n + 2))) end
		table.insert(looks, string.format('"%s":"%s"', look, table.concat(out)))
	end
	for name, piece in pairs(Sea.pieces(species)) do
		local skin = Sea.skinOf(species, name)
		if skin then
			table.insert(tiles, string.format('"Sea:%s/%s":["%s",%.3f,%.4f,%.4f,%.4f,%d,%.3f,%.3f,%d]', species, name, skin.look, skin.tile, piece.size.X, piece.size.Y, piece.size.Z, if skin.up then 1 else 0, skin.front or -1e4, skin.top or 1e4, if skin.look == "Pelo" or skin.look == "Pele" then 1 else 0))
		end
	end
	SKIN_MAPS = string.format('"skins":{%s},"tiles":{%s},', table.concat(looks, ","), table.concat(tiles, ","))
end
