--!strict
-- BeastConfig (ModuleScript) — ReplicatedStorage > Modules > BeastConfig
-- Feras e bichos da floresta. Vida e recompensas das feras ficam em GameConfig.Enemies (campo Beast = nome da fera aqui); o golpe
-- é o mesmo de todo inimigo (MoveConfig.EnemySwing: avisa, espera e acerta quem não saiu, não defendeu nem esquivou).
-- As malhas estão em Modules.SeaMeshes (geradas por tools/fauna/feras.py); o jeito de andar está em LandPose.

export type Beast = {
	Species: string, -- malha
	Size: number, -- multiplica o tamanho da malha
	Reach: number, -- studs do meio do corpo até onde a mordida ou a patada chega
}
export type Tame = {
	Size: number,
	Count: number,
	Walk: number, -- studs por segundo passeando
	Run: number, -- fugindo
	Shy: number, -- foge de quem chega a esta distância
	Flies: boolean,
}

local BeastConfig = {}

BeastConfig.Beasts = {
	Lobo = { Species = "Lobo", Size = 0.62, Reach = 9 },
	Tigre = { Species = "Tigre", Size = 0.8, Reach = 11 },
	Urso = { Species = "Urso", Size = 0.86, Reach = 12 },
	UrsoAnciao = { Species = "Urso", Size = 1.75, Reach = 23 },
} :: { [string]: Beast }

BeastConfig.Show, BeastConfig.Hide = 380, 440 -- studs da câmera em que a fera é montada e desmontada

-- mansos: só enfeitam o Bosque; cada jogador vê os seus (não pesam no servidor)
BeastConfig.Home = "Bosque" -- ilha (SeaConfig.Isles) onde eles vivem
BeastConfig.View = 260 -- aparecem quando a câmera está a menos disto da beira da ilha
BeastConfig.Tame = {
	Raposinha = { Size = 0.72, Count = 6, Walk = 5, Run = 24, Shy = 16, Flies = false },
	Esquilo = { Size = 0.8, Count = 9, Walk = 6, Run = 20, Shy = 12, Flies = false },
	Coruja = { Size = 0.9, Count = 6, Walk = 0, Run = 26, Shy = 14, Flies = true },
} :: { [string]: Tame }

function BeastConfig.of(id: any): Beast?
	return if type(id) == "string" then BeastConfig.Beasts[id] else nil
end

return BeastConfig
