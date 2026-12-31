# Anime Legacy Simulator (Roblox / Luau)

Simulador de anime: o jogador treina para aumentar o **Ki**, gira a roleta (Gacha) para despertar **Poderes/Auras**,
usa a **Skill** do poder (tecla E ou F), derrota **inimigos e bosses** para ganhar **Ienes** e faz **Rebirth** para
liberar novas **ilhas**. O **Mar 1** tem 13 lugares para visitar de barco, e o dono do jogo tem um **menu ADM**.

## Como abrir (jeito fácil)

Baixe só o arquivo [`AnimeLegacySimulator.rbxl`](AnimeLegacySimulator.rbxl) e abra com dois cliques no Roblox Studio.
O mapa, os scripts, os Remotes e os personagens já estão dentro. Aperte **Play**. Não é preciso importar modelos nem
copiar scripts. Para salvar o progresso dos jogadores, siga a seção 1.4.

Sistemas de combate (tudo decidido no servidor):
- **Luta normal (clique, ou segure o clique):** sequência de seis golpes: direto, cruzado, gancho, rajada de socos,
  soco de baixo para cima e, no fim, um salto com o Punho Relâmpago, que explode e joga todos em volta. Não é habilidade:
  vale com qualquer poder, sem botão, sem recarga e sem gastar fôlego. Parou por 1,2 s, volta ao primeiro golpe.
- **No celular:** toque na tela ou segure o botão 👊.
- **Fôlego (barra verde):** correr com **Shift** (no celular, toque no brasão da bota) gasta; volta sozinho.
- **Combo:** golpes seguidos dentro de 1,6 s somam +3% de dano cada, até +75%.
- **Crítico:** 12% de chance de dano x2,5, com o número vermelho "CRÍTICO".
- **Despertar (Ctrl):** cada acerto enche a energia. Com 100%, o jogador desperta por 15 s (MolaRubra e ArcoVoltaico: 2 min 30): dano x2, Ki x2, recarga do
  Golpe Final pela metade, aura 2.5D de anime, tela tingida e cut-in de anime.
- **Golpe Final (R):** um raio em linha na direção da câmera, com nome e recarga próprios por poder. Por exemplo,
  "Lança do Trovão" tem 56 studs de alcance e dano x13.
- **Boss:**
  - marca um círculo vermelho no chão e, 1,4 s depois, dá uma pancada que empurra quem estiver dentro;
  - abaixo de 50% de vida, fica enfurecido: pega fogo, anda mais rápido e ataca mais vezes.
- **Poderes Secretos:** "Vazio Celeste" (0,5%), "Infinito Celeste" (0,2%), "Rei das Maldições" (0,2%), "Madaro Utchira" (0,2%) e "Regente do Crepúsculo" (0,2%).

> **Status:** as 4 partes estão escritas. **Nada disto foi aberto no Roblox Studio ainda.** O código foi
> conferido fora do Roblox de três jeitos:
> - o analisador oficial do Luau;
> - uma checagem de nomes de classes, propriedades e Enums contra o dump oficial da API do Roblox;
> - 706 checagens (jogo, combate, mapas, mar, animais, Kraken, barcos, clima, bandidos, menu ADM, carros, skins e poderes especiais), rodando os scripts reais num simulador (veja "Testes fora do Studio").
>
> As imagens em [`preview/`](preview) foram geradas por esse simulador e desenhadas com three.js. **Não são
> capturas do Roblox:** a luz, os materiais e o avatar são aproximações. Os personagens aparecem nelas
> como **bonecos cinza** porque o simulador não baixa roupa, cabelo nem rosto do catálogo do Roblox.
> A direção dos carros foi conferida com uma conta de corpo rígido simples, **não** com o motor de física do Roblox.

Entrega em partes:
- **Parte 1 e Parte 2:** arquitetura e ModuleScripts de configuração.
- **Parte 3:** `DataManager`, `CombatAndTrainServer`, `GachaAndRebirthServer` (+ `MapBuilder`, mapa inicial opcional).
- **Parte 4:** `ClientController` e o guia de montagem da HUD.

![Prévia: Golpe Final com cut-in de anime, desperto](preview/09_golpe_final.png)

| Golpe Final (visto de lado) | Arena do boss: aviso da pancada |
|---|---|
| ![](preview/11_raio_lateral.png) | ![](preview/10_boss_arena.png) |

---

## PARTE 1 — Arquitetura e configuração no Roblox Studio

### 1.1 Árvore do Explorer

```
Workspace
├── Islands                      (Folder)
│   ├── Vila                     (Folder — o nome é o Id da ilha em GameConfig.Islands)
│   │   ├── Spawn                (Part, Anchored — onde o jogador chega ao viajar para a ilha)
│   │   ├── EnemySpawns          (Folder)
│   │   │   ├── Spawn1           (Part, Anchored, CanCollide off, Transparency 1)  atributo EnemyId = "Bandido"
│   │   │   └── Spawn2 ...       (quantos quiser; um inimigo por Part)
│   │   └── Portal               (Part, Anchored)  atributo IslandId = "Floresta"   (leva para a próxima ilha)
│   ├── Floresta                 (mesma estrutura; EnemyId = "NinjaRenegado"; Portal IslandId = "Templo")
│   ├── Templo                   (mesma estrutura; EnemyId = "CapitaoEspiritual"; Portal IslandId = "Palacio")
│   └── Palacio                  (mesma estrutura; EnemyId = "BossImperador"; sem Portal)
├── Maps                         (Folder — mapas extras do MapConfig; ver 1.8)
│   └── PortoAurora              (Folder — a cidade)
│       ├── Terrain              (cais, asfalto, faixas, calçadas, gramados, barreiras da orla)
│       ├── Structures           (uma pasta por quadra: torres, prédios, casas, mercado, garagem)
│       ├── Props                (uma pasta por quadra: postes, semáforos, árvores, bancos, pontos de ônibus...)
│       ├── Spawns               (Spawn, VehicleSpawn1..6 e os dois TravelGate)
│       └── Vehicles             (os carros, criados ao dar Play)
├── Sea                          (Folder — criado ao dar Play: 9 ilhas do mar e a pasta Docks; ver 1.9)
├── Boats                        (Folder — barcos dos jogadores)
└── Enemies                      (Folder — vazio; o servidor coloca os inimigos vivos aqui)

ReplicatedStorage
├── Modules                      (Folder)
│   ├── GameConfig               (ModuleScript — Parte 2)
│   ├── NumberFormat             (ModuleScript — Parte 2)
│   ├── MapConfig                (ModuleScript — tamanho, quadras e carros ligados/desligados de cada mapa extra)
│   ├── VehicleConfig            (ModuleScript — velocidade, direção, suspensão e cores dos carros)
│   ├── SeaConfig                (ModuleScript — tamanho do mar, ilhas, inimigos de cada acampamento e cais)
│   ├── SeaWaves                 (ModuleScript — a conta das ondas: tamanho, direção e calmaria perto da costa)
│   ├── SeaLifeConfig            (ModuleScript — animais, tubarões e Kraken: tamanho, quantidade, lugares e golpes)
│   ├── SeaMesh                  (ModuleScript — lê as malhas pintadas dos animais)
│   ├── SeaMeshes                (Folder — as malhas: Kraken1, Kraken2, Raposa1 a Raposa8, Guardioes1, Guardioes2, Folhagem1, Folhagem2, Tubarao1, Tubarao2, Polvo1, Polvo2, Baleia1, Baleia2, Tartaruga1 a Tartaruga4, Palhaco1, Cirurgiao1, Orca1, ArraiaManta1, TubaraoBranco1, TubaraoBranco2, Corais1, Corais2, Dedos1, Colosso1 a Colosso9)
│   ├── SeaPose                  (ModuleScript — o nado de cada bicho e os tentáculos)
│   ├── SeaSplash                (ModuleScript — água espirrada)
│   ├── HudWindows               (ModuleScript — janelas da tela: só uma aberta por vez)
│   ├── FantasyUi                (ModuleScript — o estilo de fantasia da interface: cores, letras, molduras e pedras)
│   ├── SeaTerrain               (ModuleScript — relevo das ilhas e "em que ilha estou?")
│   ├── FoamTexture              (ModuleScript — desenha a espuma do mar)
│   ├── WeatherConfig            (ModuleScript — os tempos do clima: chance, duração, chuva, vento e ondas)
│   ├── BanditPose               (ModuleScript — as poses dos bandidos)
│   ├── BoatConfig               (ModuleScript — os dois barcos: velocidade, assentos, cores e tempos)
│   ├── CarMesh                  (ModuleScript — lê as malhas e veste carros e barcos com o modelo 3D)
│   ├── CarMeshes                (Folder — as malhas: Brisa1, Brisa2, Cometa1, Cometa2, Bigorna1, Bigorna2, Veleiro1, Veleiro2, Navio1 a Navio4)
│   ├── VehiclePhysics           (ModuleScript — a física do carro: molas, tração e aderência das 4 rodas)
│   ├── Vfx                      (ModuleScript — efeitos de todos os poderes)
│   ├── VfxVazio                 (ModuleScript — o VAZIO ROXO inteiro: carga, disparo, impacto e fim)
│   ├── VfxOrbe                  (ModuleScript — esfera de energia em camadas, reutilizável)
│   ├── VfxFormas                (ModuleScript — aros, vento, estrelas, meteoros e cratera, reutilizáveis)
│   ├── VfxSocos                 (ModuleScript — efeitos da luta corpo a corpo)
│   ├── CameraCine               (ModuleScript — câmera de cinema)
│   ├── ImpactFrames             (ModuleScript — quadros de impacto de anime)
│   ├── AnimationSystem          (Folder — animações R6 do jogador, ver "Animações R6")
│   │   ├── AnimationConfig          (ModuleScript — todos os ajustes: velocidades, inclinação, transições, prioridades)
│   │   ├── AnimationDefinitions     (ModuleScript — os 41 clipes feitos no Blender; gerado por tools/anim/r6.py)
│   │   ├── MovimentoPack            (ModuleScript — pacote de movimento do dono: a animação atual do jogador; gerado por tools/anim/converter_movimento.py)
│   │   ├── ProceduralPoseLibrary    (ModuleScript — lê e mistura os clipes; poses com nome)
│   │   ├── R6RigAdapter             (ModuleScript — acha as seis juntas e converte as poses antigas para R6)
│   │   ├── AnimationStateMachine    (ModuleScript — decide o estado: parado, correndo, caindo...)
│   │   ├── TransitionController     (ModuleScript — troca de animação sem salto)
│   │   └── R6AnimationController    (ModuleScript — o único que escreve nas juntas do R6)
│   ├── HeroPose                 (ModuleScript — poses de luta do jogador; no R6 são convertidas)
│   ├── PosePoderes              (ModuleScript — uma animação para cada golpe de cada poder)
│   ├── PoseChao                 (ModuleScript — assenta cada pose no chão)
│   ├── Queda                    (ModuleScript — cinco quedas de derrota; o `QuedaClient` mostra)
│   ├── HeroMoves                (ModuleScript — aplica as poses no avatar)
│   ├── StatusBars               (ModuleScript — barras de vida e fôlego)
│   ├── FantasyUi, HudArte, HudArt, MenuLateral, BarraDeArtes, HudWindows, SocialConfig (a interface; ver 4.2)
│   ├── Janelas                  (pasta — Loja, Festa, Cla, Arvore, Personagem, Jornada)
│   ├── BarArt                   (pasta — o desenho das barras, gerado por tools/barras)
│   ├── VfxInfinito              (ModuleScript — esferas, véu e domínio do Infinito Celeste)
│   ├── HandSign                 (ModuleScript — as mãos com dedos quadrados e juntas que dobram: sinais dos domínios e do meteoro; no R6 cada mão sai do seu braço e as duas se juntam na frente do peito)
│   ├── VoidTravel               (ModuleScript — a viagem para o vazio: túnel de estrelas e campo de visão que abre)
│   ├── SailCloth                (ModuleScript — a física do pano das velas)
│   ├── Colosso                  (ModuleScript — o guerreiro gigante da Madaro Utchira: corpo, andar e golpes)
│   ├── ColossoPoses             (ModuleScript — as poses dos golpes do gigante)
│   ├── LegiaoConfig, LegiaoPoses, LegiaoCorpo   (ModuleScripts — guerreiros do Regente do Crepúsculo: dados, animações e corpo)
│   ├── VfxRegente, RegenteClient  (ModuleScripts — efeitos, traje, domínio e câmera do Regente do Crepúsculo)
│   ├── ArtesClient              (ModuleScript — câmera, som e tempo das artes da Madaro Utchira)
│   ├── VfxArtes                 (ModuleScript — efeitos das artes e do arsenal do Colosso)
│   ├── BarraDeArtes             (ModuleScript — ícones com tecla e recarga)
│   ├── VfxMalha                 (ModuleScript — formas de energia esculpidas, usadas por todos os poderes)
│   ├── VfxGuerra                (ModuleScript — fogo, meteoro, corte final e colosso da Madaro Utchira)
│   ├── PousadaConfig            (ModuleScript — as 14 pousadas: lugar, dono, dica e quanto o descanso recupera)
│   ├── Cratera                  (ModuleScript — tamanho e tempo do buraco do meteoro)
│   ├── VfxImpacto               (ModuleScript — a batida do meteoro: chão voando e poeira)
│   ├── QuestConfig              (ModuleScript — os 15 NPCs de missão, as missões e os prêmios)
│   └── VfxCeifa                 (ModuleScript — luas, lanterna e domínio da Rei das Maldições)
└── Remotes                      (Folder — ver 1.2)

ServerStorage
└── EnemyTemplates               (Folder — OPCIONAL: rigs seus, com o nome do Id do inimigo; ver 1.5)

ServerScriptService
├── DataManager                  (ModuleScript — Parte 3)
├── ArtesGuerra                  (ModuleScript — dano, alcance e recarga das artes e do arsenal do Colosso)
├── Guarda                       (ModuleScript — rebater e absorver golpes)
├── Duelo                        (ModuleScript — PvP opcional)
├── CombatAndTrainServer         (Script — Parte 3)
├── GachaAndRebirthServer        (Script — Parte 3)
├── EnemySkin                    (ModuleScript — monta os inimigos R15 com itens do catálogo e toca as animações oficiais)
├── QuestService                 (Script — põe os NPCs nas ilhas, confere e paga as missões)
├── LightingSetup                (Script — opcional: céu de fim de tarde, Bloom, SunRays, nuvens e oceano de Terrain)
├── Maps                         (Folder — só mapas)
│   ├── MapService               (Script — monta Workspace.Maps se não existir e cuida dos portões)
│   ├── CityBuilder              (ModuleScript — distribui ruas, quadras, vagas e pastas)
│   ├── CityKit                  (ModuleScript — torre, prédio, casa, barraca, muro, barreira, garagem)
│   └── CityProps                (ModuleScript — poste, semáforo, árvore, banco, ponto de ônibus, fonte, portão)
├── Sea                          (Folder — o Mar 1)
│   ├── SeaService               (Script — ergue as ilhas, ilha atual de cada jogador, elevador de luz)
│   ├── SeaCreatures             (ModuleScript — cérebro dos tubarões e do Kraken, e o dano deles)
│   ├── SeaFloor                 (ModuleScript — areia do fundo e as pedras em volta da toca do Kraken)
│   ├── SeaBuilder               (ModuleScript — onde vai cada coisa em cada ilha, e os cais)
│   └── SeaProps                 (ModuleScript — naufrágio, coliseu, pirâmide, farol, palmeira, cacto, cais...)
├── Boats                        (Folder — barcos)
│   ├── BoatService              (Script — barqueiros, menu Barcos, quem pilota, limites e barcos abandonados)
│   └── BoatFactory              (ModuleScript — monta o barco)
├── Weather                      (Folder — clima)
│   ├── WeatherService           (Script — sorteia o tempo, igual para todos)
│   └── WeatherControl           (ModuleScript — troca o tempo; também usado pelo menu ADM)
├── Admin                        (Folder — menu ADM; o cliente não enxerga nada daqui)
│   ├── AdminConfig              (ModuleScript — quem é administrador)
│   └── AdminService             (Script — confere a permissão e executa cada pedido)
├── Travel                       (ModuleScript — leva um personagem a outro lugar, levantando do carro ou barco)
├── Vehicles                     (Folder — só carros; não conhece os poderes)
│   ├── VehicleService           (Script — vagas, quem dirige, limites e devolução dos carros)
│   └── VehicleFactory           (ModuleScript — monta o carro peça por peça)
├── MapDistricts                 (ModuleScript — bairros que enchem a parte nova das 4 ilhas principais)
├── MapKit                       (ModuleScript — peças do cenário: casas, pagode, castelo, árvores, lago...)
├── MapWonders                   (ModuleScript — marcos gigantes: dragão, raposas, sakura e torii colossais, halo, nuvens)
├── MapProps                     (ModuleScript — objetos do cenário: poço, horta, sino, acampamento, casa na árvore...)
└── MapBuilder                   (Script — opcional: monta as 4 ilhas se Workspace.Islands não existir)

StarterPlayer
└── StarterPlayerScripts
    ├── ClientController         (LocalScript — Parte 4)
    ├── VehicleClient            (LocalScript — direção, rodas e velocímetro)
    ├── VehicleSkin              (LocalScript — troca o carro ou barco simples pelo modelo 3D quando você chega perto)
    ├── BoatClient               (LocalScript — pilotagem do barco)
    ├── BoatMenu                 (LocalScript — menu Barcos: escolher, pintar, chamar e guardar)
    ├── ReefClient               (LocalScript — corais, florestas de algas e areia no fundo; a água escurece ao descer)
    ├── SeaLifeClient            (LocalScript — peixes, tartaruga, polvo, golfinhos, cavalos-marinhos, baleia e o desenho dos tubarões)
    ├── FerasClient              (LocalScript — desenha as feras do Bosque e os bichos mansos)
    ├── RideClient               (LocalScript — desenha as montarias, senta o avatar na sela e controla o voo)
    ├── KrakenClient             (LocalScript — desenho, golpes e empurrão do Kraken)
    ├── SeaClient                (LocalScript — mapa do mar, nome da ilha ao chegar e clima)
    ├── OceanClient              (LocalScript — mar com ondas 3D, espuma, borrifo)
    ├── WakeClient               (LocalScript — rastro de espuma em V atrás dos barcos)
    ├── SailClient               (LocalScript — enche e balança as velas dos barcos perto de você)
    ├── WeatherClient            (LocalScript — chuva, neve, areia, raios, trovão e vento)
    ├── BanditMoves              (LocalScript — anima os bandidos e põe a faca na mão deles)
    ├── AdminClient              (LocalScript — painel ADM)
    ├── CityLod                  (LocalScript — esconde os enfeites das quadras longe e troca o clima na cidade)
    ├── QuestClient              (LocalScript — janela de missões, missão em andamento e a marca "!" sobre o NPC)
    └── EnemyFace                (LocalScript — rosto dos inimigos e dos NPCs: piscar, olhar em volta, raiva, sorriso)

StarterGui
└── MainHUD                      (ScreenGui — montagem na Parte 4)
```

### 1.2 Remotes: criar em `ReplicatedStorage > Remotes`

| Nome | Tipo | Direção | Argumentos | Para quê |
|---|---|---|---|---|
| `TrainRequest` | RemoteEvent | cliente → servidor | (nenhum) | um treino manual de Ki |
| `AttackRequest` | RemoteEvent | cliente → servidor | `enemy: Model?` | próximo golpe da sequência (sem alvo = soco no ar); o servidor conta a sequência e confere ritmo, alcance e dano |
| `PartyRequest` | RemoteEvent | os dois lados | ação, UserId | festa: convidar, aceitar, recusar, tirar, sair |
| `ClanRequest` | RemoteEvent | os dois lados | ação, dados | clã: fundar, convidar, aceitar, tirar, sair, lista |
| `EquipPower` | RemoteEvent | cliente → servidor | Id do poder | equipar um poder que o jogador já tem |
| `SkillRequest` | RemoteEvent | cliente → servidor | (nenhum) | Skill do poder equipado (dano em área em volta do jogador) |
| `TechniqueRequest` | RemoteEvent | cliente → servidor | `techniqueId: string, direction: Vector3` | técnica extra do poder equipado (X e G) |
| `SetAutoTrain` | RemoteEvent | cliente → servidor | `enabled: boolean` | liga/desliga o Auto-Train |
| `SetAutoFarm` | RemoteEvent | cliente → servidor | `enabled: boolean` | liga/desliga o Auto-Farm |
| `TeleportRequest` | RemoteEvent | cliente → servidor | `islandId: string` | viajar para uma ilha liberada |
| `AwakenRequest` | RemoteEvent | cliente → servidor | (nenhum) | Despertar (só com a energia cheia) |
| `SprintRequest` | RemoteEvent | cliente → servidor | `on: boolean` | começar ou parar de correr |
| `UltimateRequest` | RemoteEvent | cliente → servidor | `direction: Vector3` | Golpe Final (a direção é achatada e validada; inválida = frente do personagem) |
| `DamageIndicator` | RemoteEvent | servidor → cliente | `position: Vector3, amount: number, kind: "hit"/"skill"/"ult", crit: boolean` | número de dano flutuante |
| `PowerEffect` | RemoteEvent | servidor → todos | `player: Player?, powerId: string, kind: string, position: Vector3?, extra: Vector3?` | efeitos: Hit, Skill, Ultimate, Awaken, BossSlam, BossRage, Rebirth… |
| `Notify` | RemoteEvent | servidor → cliente | `text: string, color: Color3?` | avisos na tela |
| `SpinGacha` | RemoteFunction | cliente → servidor | (nenhum) | gira a roleta; devolve o resultado |
| `RequestRebirth` | RemoteFunction | cliente → servidor | (nenhum) | faz Rebirth; devolve `{ ok, message }` |
| `UnlockIsland` | RemoteFunction | cliente → servidor | `islandId: string` | compra a ilha com Ienes; devolve `{ ok, message }` |
| `BoatRequest` | RemoteEvent | cliente → servidor | `action: "Summon"/"Store", boatId: string, color: number` | chama ou guarda o barco; o servidor escolhe o lugar |
| `MountRequest` | RemoteEvent | cliente → servidor | `action: "Buy"/"Ride"/"Leave", mountId: string` | compra, monta ou desce das montarias de terra e céu; o servidor confere preço, posse e recarga |
| `JourneyRequest` | RemoteEvent | os dois lados | `action: "Open"/"Close"/"Gift"/"Challenge"/"Feat"/"Title"`, `id` | Jornada: presente diário, desafios, conquistas e títulos; o servidor confere o dia e a contagem e devolve a tabela da janela |
| `QuestRequest` | RemoteEvent | cliente → servidor | `action: "Accept"/"Cancel", questId: string` | pega ou larga uma missão; o servidor confere a distância do NPC, a ilha e a contagem |
| `AdminRequest` | RemoteFunction | cliente → servidor | `action: string, targetUserId: number, value: any` | pedido do menu ADM; devolve `{ ok, message }` |

O servidor confere cada argumento (tipo, valor, distância, cooldown). Se faltar algum Remote, o servidor cria e
avisa no Output. Mesmo assim, crie todos para o Explorer ficar igual ao desta lista.

### 1.3 Atributos (Attributes)

**Criar à mão** (Properties > Attributes > `+`):

| Onde | Atributo | Tipo | Exemplo |
|---|---|---|---|
| cada Part dentro de `Islands/<Ilha>/EnemySpawns` | `EnemyId` | string | `Bandido` |
| cada `Portal` | `IslandId` | string | `Floresta` |

**Criados pelo servidor** (não crie; a lista é para você saber o que existe):

| Onde | Atributo | Tipo | Significado |
|---|---|---|---|
| Player | `Ki`, `Yen`, `Rebirths` | number | valores atuais (a HUD lê daqui) |
| Player | `EquippedPower` | string | Id do poder equipado |
| Player | `UnlockedIslands` | string | Ids separados por vírgula, ex. `Vila,Floresta` |
| Player | `AutoTrain`, `AutoFarm` | boolean | estado dos automáticos |
| Player | `SkillReadyAt` | number | horário do servidor em que a Skill volta (para a barra de recarga) |
| Player | `Stamina` / `Sprinting` | number / boolean | fôlego e corrida (só o servidor escreve) |
| Player | `UltimateReadyAt` | number | horário do servidor em que o Golpe Final volta |
| Player | `Combo` | number | acertos seguidos (a HUD mostra "12 HITS") |
| Player | `Energy` | number | energia do Despertar (0 a 100) |
| Player | `Awakened`, `AwakenedUntil` | boolean, number | Despertar ativo e até quando |
| Model do inimigo | `Enraged` | boolean | boss enfurecido (abaixo de 50% de vida) |
| Model do inimigo | `Life` | number | vida do boss, de 0 a 1 (barra do topo) |
| Model do Kraken | `Risen` | number | horário em que ele subiu; 0 = dormindo no fundo |
| Player | `BoatReadyAt` | number | horário em que dá para chamar outro barco |
| Model do inimigo | `EnemyId` | string | Id em GameConfig.Enemies |
| Model do inimigo | `IsBoss` | boolean | mostra a barra de boss |

Também é o servidor que cria o `leaderstats` (Ki, Ienes, Rebirths), com os números já formatados.

### 1.4 Configurações do jogo

1. **File > Publish to Roblox** (o DataStore só funciona num jogo publicado).
2. **Experience Settings > Security > Enable Studio Access to API Services**: liga o DataStore no Play do Studio.
3. **Lighting > Technology = Future** (ou ShadowMap). Essa propriedade **não pode ser mudada por script**, então o
   `LightingSetup` não consegue fazer isso. Com `Future`, as lanternas, braseiros e cristais iluminam o chão.
4. **StreamingEnabled ligado** (o `.rbxl` já vem assim): `StreamingMinRadius = 768`, `StreamingTargetRadius = 3072`, `StreamOutBehavior = LowMemory`. Inimigos, bosses e NPCs são `Persistent`, então existem sempre no cliente.
   para a mira e o Auto-Farm. Com streaming ligado, as partes longe do jogador não chegam ao cliente.

### 1.5 Skins dos inimigos (R15 do Roblox)

O `EnemySkin` monta cada inimigo quando o jogo começa: avatar **R15** do Roblox com cabeça animada, cabelo, roupa e
acessórios do catálogo. Parado e andando, ele usa as animações oficiais do Roblox. O `EnemyFace` faz os olhos
piscarem. Os jogadores usam o próprio avatar.

| Inimigo | Itens do catálogo |
|---|---|
| Bandido | [cabeça](https://www.roblox.com/catalog/96296240695607), [camisa](https://www.roblox.com/catalog/1993190167), [calça](https://www.roblox.com/catalog/1993185865), [cabelo](https://www.roblox.com/catalog/8035045018) |
| Ninja Renegado | [cabeça](https://www.roblox.com/catalog/83905868917193), [camisa](https://www.roblox.com/catalog/5981949759), [calça](https://www.roblox.com/catalog/5839114155), [cabelo](https://www.roblox.com/catalog/11203098913), [máscara](https://www.roblox.com/catalog/5231192146), [katanas](https://www.roblox.com/catalog/10076288934) |
| Capitão Espiritual | [cabeça](https://www.roblox.com/catalog/118500795911769), [camisa](https://www.roblox.com/catalog/101613121151124), [calça](https://www.roblox.com/catalog/97080270281766), [cabelo](https://www.roblox.com/catalog/16070013526) |
| Boss Imperador | [cabeça](https://www.roblox.com/catalog/96378158776724), [camisa](https://www.roblox.com/catalog/12124747023), [calça](https://www.roblox.com/catalog/12124768105), [cabelo](https://www.roblox.com/catalog/14282300628), [coroa](https://www.roblox.com/catalog/14953378270), [capa](https://www.roblox.com/catalog/7550747484) |

**Bandidos e piratas** têm movimentos próprios, feitos por script (`BanditPose` e `BanditMoves`): ginga parado, andar
sorrateiro, corrida, guarda, golpes com faca ou sabre e o tranco ao apanhar. Os golpes no ar são só visuais e **não
tiram vida** do jogador.

![](preview/66_bandido.png)

**Desempenho:** inimigo sem nenhum jogador a menos de 270 studs dorme (sem física) e acorda quando alguém chega a 230.

- **Trocar uma roupa:** abra o item no site do Roblox, copie o número do link e cole em `GameConfig.EnemySkins`.
- **Item que não carregar** é ignorado, com um aviso no Output. Se o catálogo inteiro falhar, o jogo tenta de novo a
  cada 5 segundos.
- Os itens foram conferidos no catálogo do Roblox. O personagem montado **ainda não foi visto** no jogo.
- Para usar um rig seu, coloque-o em `ServerStorage > EnemyTemplates` com o nome do Id (por exemplo `Bandido`).

### 1.6 Poder Infinito Celeste (Secreto, 0,2%)

| Tecla | Golpe | O que faz |
|---|---|---|
| sempre ligado | Véu Infinito | inimigos ficam lentos e param antes de encostar; a pancada do boss não empurra; bloqueia `Humanoid:TakeDamage` |
| E | Azul | puxa os inimigos para a esfera e implode |
| X | Vermelho | esfera que voa, explode e joga todos para longe |
| **R** | **Vazio Roxo** | a vermelha e a azul se juntam numa esfera roxa que atravessa tudo e explode no fim |
| G | Expansão de Domínio: Vazio Infindo | 16 s: inimigos na cúpula não andam nem atacam e levam dano em pulsos |

- Bosses não são puxados nem empurrados, mas o Domínio prende.
- Para testar no **Studio**, coloque `GameConfig.StudioTestPower = "InfinitoCeleste"`. No jogo publicado, só pela roleta.
- **Formas esculpidas dos golpes** (nada de blocos): `VfxMalha` traz núcleo, redes, vórtice, onda partida, coroa de pontas, cauda, labareda, disco, céu e estrelas (malha `Energia`, `tools/fauna/energia.py`). Os anéis e as explosões de todos os poderes (`Vfx.kit.ring` e `Vfx.kit.dome`) também usam essas formas. O gelo é a malha `Glaciar` (`tools/fauna/glaciar.py`): cachos de cristal, lança e placa de cacos. As pedras, rachaduras, sulcos e fundos de cratera são a malha `Rochas` (`tools/fauna/rochas.py`), ligada em `Vfx` (`solid`, `cracks`, `gash`, `pit`): todo bloco de chão pedido por um golpe já sai como pedra lascada, com a cor do lugar. Se o Roblox não liberar a criação de malhas, cada golpe volta para a versão simples.
- O visual do Vazio Roxo fica no módulo `VfxVazio`; tempo de carga e velocidade, em `GameConfig` (`Projectile`).

| Véu | Azul | Vermelha | Roxa | Domínio |
|---|---|---|---|---|
| ![](preview/inf_1_veu.png) | ![](preview/inf_2_azul.png) | ![](preview/inf_4_explosao.png) | ![](preview/vazio_08.png) | ![](preview/inf_7_dominio.png) |

![Vazio Roxo, da carga à cratera](preview/vazio_sequencia.png)

![Sequência de luta no clique](preview/luta_sequencia.png)

### 1.7 Poder Rei das Maldições (Secreto, 0,2%)

Poder original do jogo, com o tema lua de sangue e colheita: fumaça, destroços, faíscas e cortes em brasa no chão.

| Tecla | Golpe | O que faz |
|---|---|---|
| E | Desmantelar | três luas crescentes cortam tudo em volta |
| X | Fuga | flecha de fogo que voa reta e explode |
| R | Corte | uma lua crescente gigante atravessa 100 studs e abre uma fenda no chão |
| G | Expansão de Domínio: Santuário Malevolente | 16 s: inimigos na cúpula não andam nem atacam e levam dano em pulsos |

- Para testar no **Studio**, coloque `GameConfig.StudioTestPower = "CeifaLunar"`.

| Meia-Lua | Lanterna | Florada | Eclipse | Domínio |
|---|---|---|---|---|
| ![](preview/cei_1_meialua.png) | ![](preview/cei_2_lanterna.png) | ![](preview/cei_3_florada.png) | ![](preview/cei_4_eclipse.png) | ![](preview/cei_5_dominio.png) |

---

### 1.7.1 Poder Madaro Utchira (Secreto, 0,2%)

![Sussanô Perfeito](preview/gue_colosso.png)

Poder original do jogo: fogo, meteoro e um guerreiro gigante de energia. O corpo do gigante foi esculpido em `tools/fauna/samurai.py` pela folha azul do dono do jogo: quimono cruzado, corda na cintura, saia de pregas, ombreiras em lâminas, mãos de cinco dedos, calça fofa presa no joelho com a barra em sino, sapatos de bico virado, asas em manto (ponta alta de chama, penas retangulares e uma mão que segura a bainha) e quatro katanas na cintura. Parado ele fica de mãos abertas; no golpe ou na defesa saca duas espadas, e guarda depois de 2,5 s sem lutar. O dono fica na testa. Tem **60 metros** (`Colosso.Meters`; os efeitos, a câmera e o andar crescem junto por `Colosso.Grow`), pernas compridas, olhos vermelhos, o rosto do quadro de perto (queixo em V, pedra de cinco lados, pontas em pé na testa, dentes quadrados, tudo em relevo, sem contorno branco) e o corpo inteiro aceso (Neon), com a sombra pintada na malha. Anda sem balançar os braços e cada passo racha e queima o chão em azul. O alcance dos golpes fica em `GameConfig` (clique: 145 studs). O modelo anterior, com chifres e peito aberto, continua em `tools/fauna/colosso.py`.

| Tecla | Golpe | O que faz |
|---|---|---|
| E | Katon: Mar de Fogo | três ondas de fogo em volta |
| X | Tengai Shinsen | oito sinais de mão, cada um com o seu som, e um meteoro gigante cai onde você mira, parte o chão e abre um buraco |
| Bloqueio | Guarda do gigante | cruza as espadas e fecha as asas; ao defender, recua com o tranco e solta faíscas (quem decide a defesa é o servidor, `Guarda`) |
| R | Lâmina do Sussanô | o colosso desce as duas espadas e parte o chão |
| G | Sussanô Perfeito | Só no Despertar (tecla Ctrl). O corpo tem o contorno claro do desenho (`casca` em `samurai.py`: a mesma forma um pouco maior, virada do avesso; a da cabeça é a peça `Linha`). 2 minutos e meio com o gigante em campo: cada clique é um corte do combo de três |
| 1 | Katon: Gouka Mekyaku | parede de fogo que avança e queima cada um uma vez |
| 2 | Katon: Gouka Meshitsu | onda larga que cobre a área e deixa todos queimando |
| 3 | Tengai Shinsen: Gêmeos | dois meteoros seguidos, com cinemática |
| 4 | Utchira Gaeshi | guarda curta: segura os golpes e devolve em onda de choque (fraca se nada bater) |
| 5 | Limbo: Hengokku | cópias de sombra com lanças atacam sozinhas |
| 6 | Noite da Lua Rubra | prende quem está na mira e machuca quando a ilusão se quebra |
| 7 | Caminho Pretta | puxa energia dos inimigos perto, cura um pouco e absorve golpes |
| Y | Olho do Eclipse | liga e desliga os olhos vermelhos: com eles, 15% mais dano |

**Com o Colosso em campo**, as teclas 1 a 6 viram os golpes dele: Corte Colossal, Impacto Terrestre, Corte Horizontal, Corte Vertical, Investida e Golpe Supremo.

- **Onde mexer:** `GameConfig.Powers` (artes) e `GameConfig.Arsenal` (gigante). Dano, alcance (`Range`, `Radius`), carga e recarga são números ali.
- **Servidor:** `ArtesGuerra` valida e aplica dano, alcance e recarga; `Guarda` cuida de rebater e absorver; `Duelo` cuida do PvP (`GameConfig.Pvp`).
- **Cliente:** `ArtesClient` (câmera, sons, tremor), `VfxArtes` (efeitos), `BarraDeArtes` (ícones, feitos por `tools/hud/desenhar.py`), `Colosso` e `ColossoPoses` (corpo, passos e golpes).
- **PvP opcional:** botão "PvP" no Menu. Só há dano entre dois jogadores que ligaram, e não dá para desligar no meio da luta.
- O avatar só sobe no desenho. Para o servidor ele continua no chão.
- Para testar no **Studio**, coloque `GameConfig.StudioTestPower = "GuerraIndigo"`.

| Barra de artes | Golpe Supremo | Correndo | Celular |
|---|---|---|---|
| ![](preview/hud_artes.png) | ![](preview/gue_supremo1.png) | ![](preview/gue_correr2.png) | ![](preview/hud_celular.png) |

### 1.7.2 Meteoro, chão partido e cratera

![Impacto do meteoro](preview/meteoro_impacto.png)

A batida não tem fogo: o chão se parte e voa em pedaços para todos os lados, com uma parede de poeira e uma coluna que sobe (`VfxImpacto`).
Só na ilha em que ele cai, o servidor abre um buraco de verdade e o cenário em volta quebra; depois de 14 s tudo se regenera.

- **Onde mexer:** `Cratera` (tempo, tamanho do buraco e do estrago). O raio do dano fica em `GameConfig.Powers`.
- **Servidor:** `Crateras` prepara o buraco enquanto o meteoro cai, abre e fecha. Lojas, missões, pousadas com o dono e o ponto de chegada ficam inteiros.
- **Objetos inteiros:** casa, árvore e pedra caem por completo ou ficam de pé, e o que estava apoiado cai junto. Perto de castelo ou loja o buraco encolhe.
- **Cliente:** `CraterClient` despedaça e devolve o cenário na tela.
- A onda de choque de todos os golpes é poeira do próprio chão, riscos da cor do poder e pedaços que pulam (`Vfx.groundRing`), sem anel transparente.

### 1.7.3 Sons próprios

A pasta `sons/` traz efeitos feitos só para este jogo, por programa (`tools/sons/sons.py`): `SinalMao`, `SinalFim`, `OlhoAtiva` (os olhos do Madaro Utchira acendendo), `MeteoroQueda`, `MeteoroExplosao`,
golpes (`CorteAr`, `Toque`, `Peso`, `Hit`, `Crit`, `Dash`, `Block`, `Parry`, `Break`), pancadas (`Impact`, `Slam`, `Blast`), elementos (`Fogo`, `Gelo`, `Raio`, `Energia`), `Awaken` e `LevelUp`.
O Roblox só toca áudio que foi enviado à conta de quem publica o jogo. Para ligar um deles: em *create.roblox.com* envie o arquivo `.ogg` ou `.mp3` como Áudio,
copie o número e cole em `AudioConfig.Proprios`, assim: `SinalMao = "rbxassetid://NUMERO"`. Enquanto o campo estiver vazio, o jogo usa sons do catálogo do Roblox.
Os do Naruto são `Rasengan.mp3` (a esfera girando, sem voz, emenda sozinha), `RasenganGolpe.mp3` e `BijudamaExplode.mp3`.

### 1.7.4 Poder Regente do Crepúsculo (Secreto, 0,2%)

![O domínio aberto](preview/reg_sob_208.png)

Personagem, guerreiros, nomes e cenas originais. Quem usa comanda guardas de um relógio de sol, pretos com detalhes e luz roxos. Os cinco guerreiros e o traje são esculpidos por `tools/fauna/legiao.py` e `tools/fauna/regente.py`.

| Tecla | Golpe | O que faz | Energia / recarga |
|---|---|---|---|
| Z | Corte do Poente | lua de sombra que corre pelo chão | 20 / 4 s |
| X | Legião do Crepúsculo | chama quatro guerreiros por 22 s | 60 / 26 s |
| C ou G | Soberania do Crepúsculo | cena de 2,3 s, traje por 28 s (dano +25%), domínio de 10 s, seis guerreiros e o Vésper | 140 / 90 s |
| V | Queda do Meio-Dia | um ponteiro gigante cai do céu | 90 / 24 s |
| F | Manto da Penumbra | escudo | (igual aos outros escudos) |
| 1 | Vésper, a Última Hora | chama só o comandante por 30 s | 90 / 48 s |
| 2 | Cerco das Horas | todos mergulham na sombra e atacam juntos quem está na mira | 40 / 10 s |

- **Guerreiros** (`LegiaoConfig`): Sentinela (sabre), Punho (corpo a corpo), Baluarte (lança e escudo), Áugure (elite, ataca de longe) e Vésper (comandante, cinco golpes e uma finalização em inimigo quase caindo).
- **Corpo dos guerreiros**: chifres, ombreiras de espinhos, garras, capas rasgadas, armas grandes de fio aceso e rachaduras de luz (`tools/fauna/legiao.py`). Áugure e Vésper têm um anel de lâminas que gira nas costas; os olhos deixam rastro. No gráfico baixo as rachaduras dos braços e das pernas não são criadas.
- **Servidor** (`Combat/Legiao`): escolhe alvo, anda, bate e dá o dano. Cada guerreiro é uma peça invisível em `Workspace.Legiao`. No máximo 7 por pessoa e 42 no servidor. Somem se o dono morre, sai ou troca de poder.
- **Cliente**: `LegiaoCorpo` (corpo e movimento), `LegiaoPoses` (animações, nos mesmos tempos do dano), `VfxRegente` (efeitos, domínio e traje) e `RegenteClient` (câmera, som e luz).
- **Fim da Soberania**: `LegiaoConfig.AfterReign = "Partir"` faz todos irem embora; `"Ficar"` deixa mais 12 s em campo.
- No **Studio** este poder já vem equipado (`GameConfig.StudioTestPower = "RegenteCrepusculo"`).

### 1.7.5 Kakashi, Shisui, Ituchi, Modo Sábio, Gamabunta, Modo Rikudou e Kurama

**Golpes do Naruto (Vendaval)** — números em `PowerConfig`, dano no servidor (`Combat/Elementos`), desenho em `LutasVento` e `Clones`:

| Tecla | Normal | Chakra Desperto (Ctrl) | Modo Sábio (Y) | Modo Rikudou (P) |
|---|---|---|---|---|
| Z | Rasengan (anda e corre com ele) | Rasengan Gigante | Grande Rasengan Sábio (também correndo) | Garras do Sol |
| X | Jutsu Clones das Sombras | Barragem de Clones | Punho do Sapo | Nove Caudas |
| C | Rasen Shuriken (corta 6 vezes) | Rasengan Duplo | Rasen Shuriken Sábio (corta 8 vezes) | Bijudama |
| V | Jutsu Multiclones das Sombras | Chuva de Rasengans | Óleo, Vento e Fogo | Rasen Shuriken Bijudama (corta 7 vezes) |
| F | Jutsu de Substituição | Revide dos Clones | Canto dos Sapos | Muralha das Orbes |

O Rasengan usa `Corre` no `PowerConfig`: a esfera fica na mão por até 5 segundos, você anda para onde quiser e ela estoura no primeiro inimigo que encostar (quem decide é o servidor).

Os clones são cópias do corpo do jogador, com a roupa dele, só na tela: sem colisão e no máximo 18 ao mesmo tempo (`Clones.Most`). A Bijudama solta um clarão ao tocar o chão (`VfxBijudama.glare`), mais fraco com "Reduzir movimento" ou efeitos no mínimo. Teste: `tools/sim_naruto.luau`.


**Kakashi, Shisui e Ituchi** são lutadores grátis (lista *Fighters* do `PowerConfig`, Ids `Trovoada`, `Miragem` e `Corvos`). No Despertar (Ctrl) o guardião
do arquivo `.blend` enviado pelo dono do jogo aparece em volta deles por 100 segundos. Tamanho, alcance e dano de cada um: `GameConfig.Guardioes`.

![Guardiões novos](preview/guardioes_novos.png)

O Susanoo do **Kakashi tem 45 metros** (160,7 studs) e o corpo todo articulado (`GuardiaoCorpo`): 30 partes, com joelho, cotovelo, pulso, dedos e asas de três
seções. Ele nasce encolhido dentro das asas e as abre, respira parado, anda pisando de verdade (o pé fica preso no chão enquanto o corpo passa por cima, `Passadas`), levanta
voo quando corre e volta a pousar. O clique alterna dois socos e dois golpes de martelo; C e V têm movimento próprio. Cada pisada levanta poeira e treme a câmera de quem está perto.

![Kakashi em movimento](preview/kakashi_movimento.png)

O corpo, as asas e a juba do Kakashi são desenho original do jogo (`tools/fauna/kakashi_armadura.py`); a cabeça é a do arquivo. O dono vai mandar um modelo novo para entrar no lugar.

Todos os guardiões são **sólidos**: meio transparente, o Roblox não ordena as camadas da armadura e a pintura parece quebrada (em cima, como era; embaixo, como ficou). Quando a
câmera do dono entra no corpo, ele some por inteiro da tela dele em vez de ficar translúcido.

![Antes e depois](preview/guardioes_solidos.png)

Na última fase, os olhos do Sasuke e do Madara **brilham** (`OlharTempestade`: `shine`, o desenho `Halo` e a luz em cada olho), e todo rosto com os olhos acesos tem a boca fechada.

![Olhos brilhando](preview/olhos_brilho.png)

**Shisui e Ituchi** também são articulados (`GuardiaoGestos` + `GuardiaoAnima`): cada parte é uma mola que segue a de cima, então braço, arma e cabeça chegam atrasados e
passam um pouco do ponto. O brilho de todos os guardiões é controlado em um lugar só: `CALM` e `SPARK`, no `SeaMesh` (cinza mais escuro = menos brilho).

**Modo Sábio** (lutador `Vendaval`, tecla **Y**, `GameConfig.ModoSabio`): 3 segundos parado juntando a energia da natureza e o modo dura 80 segundos, com 20% a mais de
dano. Os olhos são o desenho `Olhos_Sabio.svg` do dono do jogo: `OlhosSabio` pinta as mesmas curvas e cores no rosto e desce a pálpebra para piscar. Cair no meio cancela.

| Tecla | Golpe | O que faz |
|---|---|---|
| Z X C V F | golpes do Modo Sábio | os da tabela acima (`PowerConfig.SageKits`) |
| Z, com o Gamabunta | Punho de Tronco | um punho de madeira cresce em linha reta |
| X, com o Gamabunta | Jardim de Espinhos | raízes com espinhos brotam embaixo dos inimigos, 7 acertos e sangramento |
| C, com o Gamabunta | Queda da Montanha | uma rocha cai do céu, racha o chão, atordoa e quebra defesa |
| G | Gamabunta | chama o sapo |

![Olhos do Modo Sábio, abertos e piscando](preview/modo_sabio_olhos.png)

Fora do modo ele usa a roupa e o cabelo do próprio jogador. Quando o Modo Sábio liga, o servidor (`Combat/RoupaSabio`) veste itens da loja do Roblox, com os números em `GameConfig.RoupaModos`: camisa, calça, manto 3D e duas mangas 3D.
No fim do modo a roupa do jogador volta. O corpo é R6, que não aceita camisa 3D "de vestir por cima" (layered clothing); por isso o 3D vem de acessórios rígidos. Os itens são de criadores da loja; se um sair do ar, os outros continuam e o Output avisa.

**Gamabunta** (tecla **G**, só com o Modo Sábio ligado) é o modelo do arquivo `Gamabunta_V6` do dono do jogo, sem mudar forma nem cores (`tools/fauna/gama_dono.py`). A lâmina da espada e as pálpebras foram acrescentados.
Tem 38 studs, cai do céu acertando quem está embaixo e fica até 45 segundos: você luta em cima da cabeça dele, o clique vira patada, ele anda aos pulos e você
recebe menos dano.

Ele se mexe como sapo (`GuardiaoSapo`): descansa com as mãos no chão, respira e pisca; anda aos saltos (encolhe, empurra com as pernas, recolhe no ar e cai com as
mãos primeiro). Os cliques alternam dois cortes de espada, a palma e a cabeçada; a Queda da Montanha (C) vira um salto enorme.

![Gamabunta](preview/gamabunta.png)

![O salto do Gamabunta](preview/gamabunta_salto.png)

**Modo Rikudou** (lutador `Vendaval`, tecla **P**, `GameConfig.ModoRikudou`): 2,6 segundos juntando luz e o modo dura 100 segundos, com 35% a mais de dano. O corpo ganha
a pele acesa e os olhos (o mesmo desenho do Modo Sábio) brilham. Só um modo fica ligado: começar o outro troca, e o gigante do primeiro vai embora.
Ele veste camisa, calça, manto 3D, duas mangas 3D, as listras do rosto e o **cabelo** 3D de pontas laranja com a faixa na testa (121633646464953), tudo da loja do Roblox (`Combat/RoupaSabio`, números em `GameConfig.RoupaModos.Rikudou`). O cabelo e o chapéu do jogador somem durante o modo e voltam depois.
Por cima entram peças 3D deste projeto (`tools/fauna/rikudou.py` → `SeaMeshes/Rikudou1` a `Rikudou3`): a **calça folgada** com dobras, faixa preta com anel e sandália, e a **pele acesa** no rosto, nas mãos e nos pés. São peças próprias porque o Neon da perna e do braço some debaixo da roupa clássica do Roblox. O brilho da pele se ajusta em `BRIGHT` (`SabioCliente`) e o da calça em `CALMER` (`SeaMesh`, o mesmo da Kurama).
Atrás dos ombros flutuam nove esferas negras lisas, sem anel. Os raios de luz e o giro de vento da transformação usam duas imagens do pacote de efeitos do dono (1085001473 e 6805553497).

| Tecla | Golpe | O que faz |
|---|---|---|
| Z | Garras do Sol | três garras de luz rasgam o chão em linha reta |
| X | Nove Caudas | nove caudas descem do alto, uma atrás da outra, e queimam |
| C | Bijudama | **segure**: a esfera cresce por 5 s até 10 vezes o tamanho; o estouro pega até 4 vezes mais longe (+50% de dano); solte para disparar. Com a Kurama em campo, sai da boca dela e quebra defesa |
| G | Kurama | chama a raposa dourada (neste modo ela fica no lugar do Gamabunta na barra) |

![Modo Rikudou](preview/modo_rikudou.png)

**Kurama** é o modelo do arquivo `Kurama_V7_Chakra.blend` do dono do jogo, com 70% do tamanho do arquivo: 53,5 metros do focinho à garupa (1 stud = 0,28 m), em amarelo claro (`tools/fauna/amarelo_chakra.py`), nove caudas e até 75 segundos em campo.
`tools/fauna/kurama_chakra.py` corta a peça única em ossos sem reduzir a malha (cerca de 242 mil triângulos), com as listras negras recortadas no próprio modelo, e grava `SeaMeshes/Kurama*` e `KuramaJuntas`.
`GuardiaoRaposa` a move sempre nas **quatro patas**: parada, usa a animação do arquivo; andando, uma pata de cada vez, presa no chão; correndo, em diagonal. Os cliques alternam quatro golpes de garra.
Na tela do dono, some só a cauda que passa entre a câmera e ele. Não é a Enko, a raposa chefe do mapa.

A **Bijudama** é o `VfxBijudama` (cliente). O tempo segurando é medido no servidor (`Combat.Carga`; `Segura`, `Cheia` (tempo), `Esfera` (vezes que ela cresce) e `Cresce` (raio do estouro) no `PowerConfig`) e só vale com o Modo Rikudou ligado.
Na boca da Kurama a esfera vai de 13 a 130 studs (sem ela, de 6 a 60). Ao tocar o chão, toca a **explosão branca e dourada** do arquivo do dono do jogo (`VfxExplosaoRosa`, ver
"A explosão da Bijudama"), com o clarão roxo, o chão se erguendo e as pedras em volta. A luz passa um pouco da área que dá dano. Não há mais nuvem de cogumelo.
A explosão dura **7 segundos** (`VfxBijudama.Last`): a câmera treme do começo ao fim (`CameraCine.earthquake`, bem mais fraco com "Reduzir movimento") e uma parede de poeira corre pelo chão para todos os lados (`VfxBijudama.wave`).

Se o modelo ainda não chegou no aparelho do jogador, entra a explosão de antes, no `VfxDomoLuz`: a cúpula de luz (malhas de `tools/fauna/domo.py`) e o fogo laranja do pacote (`Modelos > FogoBijudama`, efeito 28). A raposa do mapa usa a mesma explosão.

![Bijudama](preview/bijudama.png)

![Kurama dourada](preview/kurama_dourada.png)

![Kurama nas quatro patas](preview/kurama_quatro_patas.png)

- Regras no servidor: `Combat/GuardiaoCampo` (guardiões, sapo e Kurama) e `Combat/SabioCampo` (os dois modos). Desenho: `GuardiaoCliente`, `GuardiaoDono`, `SabioCliente`, `OlharTempestade` (rosto), `LutasTemas` (golpes).
**Forma de Quatro Caudas** (lutador `Vendaval`, tecla **4**, `GameConfig.ModoQuatroCaudas`): uma cena de 8,6 segundos e a forma dura 90 segundos, com 28% a mais de dano e recarga de 120. O corpo é desenhado por contas, no estilo do vídeo de referência do dono
(`tools/fauna/fera_corpo.py` → `quatro_caudas.py` → `SeaMeshes/QuatroCaudas1` a `5`): blocos quase pretos com manchas vermelhas, cotovelo, joelho e cintura que dobram, patas com unhas pequenas e um queixo que abre. É vestido só na tela por cima do personagem R6: juntas, colisão e dano não mudam. Anda de quatro patas e as caudas são 36 fatias encaixadas, sem emenda
(`QuatroCaudas`). Os golpes usam o corpo e as caudas de verdade (`QuatroCaudas.act`), com desenhos próprios (`VfxFera`; mão, garras e bloco em seis cacos em `tools/fauna/quatro_golpes.py` → `SeaMeshes/FeraGolpes1` a `3`):

| Tecla | Golpe | O que o servidor faz (`Combat/Elementos`, números no `PowerConfig.TailKits`) |
|---|---|---|
| Clique | Garras de fogo (`VfxGarra`, com as imagens do `Fire_Slash_Attack_VFX.rbxm` do dono): lados alternados, uma de baixo para cima e as duas patas cruzadas | A mesma sequência de sempre (`GameConfig.Chain`) |
| Z | **Mãos da Fera**: o braço se estica e agarra; duas mãos brotam do chão e esmagam | `Lane` com `Esmaga`: para no primeiro que pega e bate de novo ali |
| X | **Martelo de Concreto**: as caudas arrancam um bloco do chão e batem três vezes na cabeça; na última ele se parte | `Burst` com `Prende` (segura até o fim; outro jogador só no começo) e `Fecha` (a última pancada) |
| C | **Bijudama**: segure para crescer. A explosão é só dela (`VfxEstouroRubro`): fogo vermelho com pontas, anéis brancos e o chão partido em blocos que afundam em 7 segundos | `Orb` com carga medida no servidor |
| V | **Fúria da Fera**: joga para o alto, rasga doze vezes e crava no chão | `Surra`: avança, lança (`Aereo`), 12 acertos e estouro. Chefe apanha no chão |
| F | **Broca Carmesim**: gira, puxa quem está perto e estoura | `Burst` em volta com `Pull` e `Fecha` |

![Quatro Caudas](preview/quatro_caudas.png)

- **A cena** (`CenaQuatroCaudas`): ele cai de quatro; a câmera cola no rosto e os olhos, desenhados na própria cabeça (`OlharTempestade.paper`), fecham azuis e abrem vermelhos; o fogo toma a tela; uma coluna de chakra negro sobe com um anel vermelho no chão; a pata rompe o casulo; as caudas nascem uma a uma; no close acendem só os olhos, depois a boca aparece e se abre; e ela ruge de boca toda aberta. Os efeitos usam as imagens de fundo transparente do pacote do dono (`ART`). Todos em volta veem o rosto e os efeitos. Câmera, barras e cor da tela só para quem se transforma; com "Reduzir movimento" a câmera fica livre. O servidor segura e protege o jogador durante a cena (`Shielded` → `CenaProtegida`, um ForceField invisível). Se for interrompida, tudo volta ao normal.
- **Andar** (`QuatroCaudas.pose` e `bend`): cada pata fica plantada e o cotovelo e o joelho se dobram sozinhos para alcançá-la; passo e galope em que cada pata pisa e sai do chão, corpo que inclina na curva e na freada, e caudas com peso (`whip`).
- **Aura** (`Modelos/AuraRubra`): emissores do "Kaioken x20" do pacote do dono, com as duas chamas de fundo transparente do mesmo pacote.

- Testes: `tools/sim_guardioes.luau`, `tools/sim_sabio.luau`, `tools/sim_rikudou.luau`, `tools/sim_explosao.luau`, `tools/sim_quatro.luau` e `tools/sim_quatro_golpes.luau`.

### 1.8 Porto Aurora: a cidade com carros

![](preview/40_cidade.png)

Cidade de 588 x 588 studs (cada ilha tem de 240 a 300 de diâmetro), com 16 quadras e ruas de 44 studs. Entre pelo
**portão dourado** perto da chegada da Vila, ao lado da pousada; na praça da cidade há um portão de volta.

| Avenida | Carro esportivo | Praça | Mercado |
|---|---|---|---|
| ![](preview/41_avenida.png) | ![](preview/42_carro.png) | ![](preview/44_praca.png) | ![](preview/46_mercado.png) |

**Dirigir:** os carros ficam na garagem, na quadra ao lado da praça. Chegue perto e aperte **T** (no celular, toque no aviso).

| Tecla | Ação |
|---|---|
| W / S | acelerar / frear e dar ré |
| A / D | virar |
| Shift esquerdo | freio de mão |
| Espaço | sair do carro |

Três carros: **Brisa** (compacto), **Cometa** (esportivo) e **Bigorna** (picape), com lugar para um carona.

| Brisa | Bigorna |
|---|---|
| ![](preview/49_compacto.png) | ![](preview/47_picape.png) |

**Modelos 3D:** cada carro é uma malha curva de 14 a 16 mil triângulos, montada no computador do jogador pelo `CarMesh`.
Funciona no Studio sem configurar nada. **No jogo publicado, ligue `Experience Settings > Security > Allow Mesh / Image
APIs`**; o Roblox exige isso (e conta verificada) para criar malhas por script. Sem essa opção, aparecem os carros simples de peças.
As malhas são geradas por `tools/cars` (Blender).

**Créditos (obrigatório manter):** o Cometa é baseado em
["Car Concept"](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept), de Eric Chadwick / Darmstadt
Graphics Group GmbH, licença [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), modificado (simplificado, sem texturas
nem logotipos). Copie este crédito para a descrição do jogo ao publicar. O Brisa e a Bigorna são modelos próprios.

Um carro vazio longe da vaga volta sozinho depois de 60 s; se cair no mar volta na hora; se virar, é posto em pé.

**Para mudar:**
- *Tamanho e quadras:* em `MapConfig`, edite `Layout` (uma letra por quadra; mantenha o mesmo número de linhas e
  colunas), `Pitch`, `Road` e `Sidewalk`.
- *Ligar/desligar carros num mapa:* `VehiclesEnabled` em `MapConfig`. As vagas ficam nas quadras `G`.
- *Como o carro anda:* `VehicleConfig` (velocidade, aceleração, direção, aderência, suspensão).
- O arquivo `.rbxl` já traz a cidade montada. Depois de mudar o `MapConfig`, apague `Workspace.Maps` e aperte Play:
  ela é montada de novo com os números novos.

**Desempenho:** as peças do cenário são Anchored; as pequenas não têm colisão, e as miúdas não têm sombra. Cada
jogador vê os enfeites só das quadras a até 270 studs. Carro parado fica preso na vaga e não gasta física.

**Segurança:** o servidor decide quem senta e para onde o portão leva. O carro é movido pelo computador de quem dirige
(assim não há atraso), e o servidor confere velocidade e limites do mapa e recolhe o carro se algo não bater.

### 1.9 Mar 1: o mapa grande

![](preview/50_mar_aereo.png)

O mar tem 10.400 x 10.400 studs. As 4 ilhas principais ficaram espalhadas nele, junto com a cidade e 10 ilhas novas de
terreno natural. As ilhas novas são abertas a todos; o que segura o jogador é a força dos inimigos.

| Ilha | O que tem | Inimigos | Ki recomendado | Treino |
|---|---|---|---|---|
| Enseada do Naufrágio | praia, palmeiras, navio partido | Pirata Encalhado | 300 | x1,1 |
| Selva dos Ancestrais | mata fechada, templo em degraus | Guardião da Selva | 1.200 | x1,15 |
| Bosque Selvagem | floresta de outono, toca do urso, acampamento, casas na árvore | Lobo, Caçador, Tigre, Urso e **Boss Urso Ancião** | 500 a 1.500 (boss: 12 mil) | x1,12 |
| Arena dos Campeões | coliseu | Gladiador | 8.000 | x1,2 |
| Dunas de Âmbar | pirâmides, oásis, cactos | Saqueador das Dunas | 20 mil | x1,25 |
| Pico Branco | montanha nevada, vila de inverno | Guerreiro Glacial | 140 mil | x1,3 |
| Fortaleza da Maré | muralha, canhões, farol | Soldado e **Boss Almirante da Maré** | 300 mil (boss: 4 mi) | x1,35 |
| Jardins do Céu | ilha flutuante, com elevador de luz | Sentinela Celeste | 700 mil | x1,4 |
| Caldeira Rubra | vulcão com lava | Forjador de Magma | 1,2 mi | x1,5 |

| Naufrágio | Selva | Pico Branco | Jardins do Céu |
|---|---|---|---|
| ![](preview/51_naufragio.png) | ![](preview/52_selva.png) | ![](preview/55_pico.png) | ![](preview/57_jardins.png) |

**Barcos:** aperte **B** (ou **Menu > Barcos**), escolha o barco e a cor e toque em **Chamar**.

- Com um cais por perto, ele encosta numa vaga. Chegue perto dele e aperte **T** para pilotar.
- Na praia ou no mar aberto, ele aparece na água ao lado. Se você estiver nadando, já sobe no leme.
- Longe da água ele não aparece. Cada jogador tem um barco por vez; **Guardar barco** some com o seu.
- As placas **Barcos** na ponta dos cais continuam funcionando.

![](preview/74_menu_barcos.png)

| Barco | Tecla na placa | Velocidade (com Shift) | Lugares |
|---|---|---|---|
| Vento Norte (veleiro) | T | 120 (190) studs/s | 4 |
| Corvo do Mar (navio pirata) | G | 105 (170) studs/s | 8, um deles na gávea |

| Tecla | Ação |
|---|---|
| W / S | andar / ré |
| A / D | virar |
| Shift | correr |
| Espaço | levantar |
| B (ou Menu > Barcos) | menu de barcos |
| M (ou Menu > Mapa) | mapa do mar, com a sua posição e o Ki de cada ilha |

- As ilhas novas são erguidas **ao dar Play**, em alguns segundos: antes disso elas não aparecem no Studio.
- Chegar de barco numa ilha principal bloqueada é permitido, mas lá não dá para lutar nem ganhar o bônus até liberá-la.
- **Tamanho das ilhas:** `SeaConfig.Grow` muda todas as 9 ilhas novas de uma vez (1 = tamanho antigo, 1.5 = agora). As 4
  principais usam o `Radius` de cada ilha em `GameConfig`.
- Para mover ou mudar uma ilha, edite `SeaConfig`. Para esculpir à mão, dê Play, copie o terreno e a pasta `Sea`
  para o jogo parado e crie em `Workspace` o atributo `SeaTerrainBuilt = true`.
- **Desempenho:** a mais de 2.000 studs os enfeites de uma ilha saem da sua tela e sobra o relevo; ao chegar perto, voltam.

**Ondas:** em mar aberto a água sobe e desce até uns 14 studs, com espuma nas cristas; perto das praias e dos cais ela é
calma. Todos os jogadores veem a mesma onda no mesmo lugar, e o barco acompanha a onda, andando ou parado.

![](preview/63_ondas.png)

**Rastro:** o barco em movimento deixa um V de espuma que abre, acompanha as ondas e some aos poucos.
**Cor da água:** `Deep`, `Mid` e `Pond` em `SeaConfig` mudam o mar, os lagos e as fontes.

- Para mudar o tamanho, edite `Height` e `Length` no começo de `ReplicatedStorage > Modules > SeaWaves`.
- As ondas 3D precisam de **Allow Mesh / Image APIs** (Experience Settings > Security) no jogo publicado. Sem isso, o
  jogo usa a água normal do Roblox com a ondulação mais forte.
- **Desempenho:** a malha muda no máximo 30 vezes por segundo, só em volta da câmera, e menos vezes em aparelhos lentos.

**Animais marinhos**

| Tubarão | Peixes-palhaço | Peixes-cirurgião |
|---|---|---|
| ![](preview/82_tubarao.png) | ![](preview/83_peixes.png) | ![](preview/87_fundo.png) |

| Tartaruga | Polvo | Baleia |
|---|---|---|
| ![](preview/84_tartaruga.png) | ![](preview/85_polvo.png) | ![](preview/86_baleia.png) |

| Orca | Tubarão-branco (no bote) | Arraia-manta |
|---|---|---|
| ![](preview/88_orca.png) | ![](preview/82_tubarao.png) | ![](preview/89_arraia_manta.png) |

![Orca, tubarão-branco e arraia-manta de perto, no Blender](preview/90_animais_facetados.png)

![Os seis modelos de perto, no Blender](preview/89_animais_detalhe.png)

- **Orcas:** três viajam juntas, respiram em arcos com a barbatana de fora e cada uma salta a cada 36 segundos.
- **Arraias-manta:** duas voam entre 23 e 39 studs de fundura e dão uma cambalhota a cada 28 segundos.
- **Tubarão-branco:** é o mesmo inimigo, com outra aparência. Os 14 pontos de ronda se dividem entre o branco, o **martelo** e o antigo (`SeaLifeConfig.Shark.Skins`).
- **Golfinhos:** quatro nadam juntos e saltam em arco, um depois do outro, a cada 7,5 segundos.
- **Cavalos-marinhos:** ficam em pé perto da areia, com o rabo enrolando e a nadadeira das costas tremendo.
- Peixes, tartaruga, polvo, orcas, golfinhos, arraias e baleia são mansos. Cada jogador vê os seus, em volta da câmera.
- Cada animal é uma malha pintada: de 5 a 8 mil triângulos nos peixes e de 20 a 41 mil nos grandes. Os três facetados são leves: 2,8 mil na orca, 2,5 mil na arraia e 5,8 mil no tubarão-branco.
- O tubarão tem mandíbula própria, com dentes e língua: fica entreaberta e abre toda na mordida.
- **Tubarão** (3.000 de vida): ronda 14 pontos de água funda. Quando percebe alguém nadando, para, abre a boca e mostra uma **faixa vermelha** na água por 1 segundo; depois dispara em linha reta. Quem sai da faixa escapa. Se você está num barco, ele ronda por uns segundos e dá uma cabeçada no casco, também com aviso (dano pequeno e empurrão). Se for levado para longe, volta ao território sem atacar e recupera a vida. Ajustes em `SeaLifeConfig.Shark` (`Strike` e `Ram`).
- **Peixes e polvos ficam embaixo da água:** os cardumes nadam entre a areia e a superfície e o polvo anda no fundo.
- A tartaruga, a baleia e a barbatana do tubarão ainda aparecem por cima.
- O mar aberto tem 30 studs de fundura. A água é escura por cima e clara quando a câmera mergulha.

**Recifes**

![](preview/90_recife.png)

- O fundo é de areia, com montes, pedras, algas, estrelas-do-mar e oito tipos de coral.
- **Vegetação:** florestas de algas gigantes, canteiros de capim, algas de fita, algas vermelhas e plantas que brilham no escuro. No celular nasce metade.
- O mar aberto tem 94 studs de fundura e escurece até a areia. Os recifes ficam sempre nos mesmos lugares.
- Todo quadrado do fundo tem corais e algas, e eles descem pela encosta das ilhas. Num raio de 300 studs tudo existe de uma vez;
  a névoa azul da água cobre o fim do recife, para nada ser visto nascendo. Mexa em `SeaLifeConfig.Reef`.
- Eles começam a uns 100 studs das ilhas, onde o mar já é fundo.
- **Desempenho:** só existem em volta da câmera (160 studs) e só são desenhados quando ela está embaixo da água.
- Quantidade e distância ficam em `SeaLifeConfig.Reef`.

**Boss Kraken**

![](preview/81_kraken_golpe.png)

![](preview/82_kraken_rosto.png)

Dorme no fundo, ao norte da Vila (procure o polvo no mapa). Sobe quando alguém chega a 430 studs e volta a dormir, com a
vida cheia, quando todos vão embora. Tem 25 milhões de vida e dá 4 milhões de Ienes e 200 mil de Ki; o Ki recomendado é 6 milhões.

- O rosto é vivo: ele pisca, segue você com os olhos, respira pela boca, rosna, grita, morde e fecha os olhos quando apanha.
- Todo golpe mostra antes, em luz por cima da água, a área que vai acertar. A linha de dentro cresce; quando encosta na de fora, o golpe cai.
- **Tentáculo:** ergue um braço e bate. Saia do círculo.
- **Varredura:** arrasta um braço pela água num arco à frente dele. Pule alto na hora certa, voe ou dê a volta.
- **Rajada de tinta:** cospe três bolas pela boca. A mancha que fica na água queima quem está dentro por 5 segundos.
- **Redemoinho e mordida:** puxa barcos e nadadores para a boca e morde. Fuja para longe antes do fim do aviso.
- **Rugido:** empurra quem está colado nele.
- Com metade da vida ele se enfurece: olhos acesos, golpes mais rápidos, cinco bolas de tinta e chuva de tentáculos.
- Há um rochedo em frente à toca para lutar a pé. O administrador chama o Kraken no menu ADM, aba **Mundo**.
- Vida e prêmios ficam em `GameConfig.Enemies`; golpes, lugar e distâncias, em `SeaLifeConfig`.

### 1.9.1 Missões

![](preview/94_missoes.png)

Há um NPC de missão em cada ilha (15 no total), ao lado do mural perto da chegada. Chegue perto e aperte **T**.

- Cada um tem duas missões de derrotar inimigos daquela ilha. O prêmio da primeira vez vem em dobro.
- Só uma missão por vez. Ela aparece no canto direito e fica salva se você sair do jogo.
- O servidor conta as derrotas e paga; o jogo do jogador só mostra.
- NPCs, falas, missões e prêmios ficam em `QuestConfig`.
- Todos usam o corpo R15 normal. Cada um tem o seu rosto animado da loja, roupa, altura e jeito de ficar parado (pacotes de
  animação oficiais do Roblox): respira, olha em volta de vez em quando e cumprimenta quem chega perto.
- O servidor mede o chão embaixo de cada NPC durante o primeiro minuto e encosta a sola do pé nele.

![](preview/npc_rostos.png)

### 1.9.1b Pousadas

![Pousada](preview/pousada_fora.png)

Cada ilha tem uma pousada em que dá para entrar. Fale com o dono (tecla T): ele recupera 35% da sua vida, uma vez a cada 45 s, e conta uma dica.
Nomes, donos, dicas, lugar e valores ficam em `PousadaConfig`; `Pousadas` (servidor) constrói e confere distância, vida e intervalo.

### 1.9.2 Aldeia das Mil Folhas e a raposa Enko

| Aldeia vista do mar | Praça e paredão | Enko |
|---|---|---|
| ![](preview/5x_folhas.png) | ![](preview/5y_folhas_praca.png) | ![](preview/enko_toca.png) |

A nona ilha do mar fica em `SeaConfig` com o Id `Folhas`. Tem portão de entrada, avenida com barracas de lámen, casas de telhado
vermelho e verde, praça com fonte, torre do conselho, mata em volta e um paredão com quatro rostos de pedra, duas cachoeiras
e um mirante no alto (a trilha sobe por trás). Uma **muralha de pedra** sai do paredão e cerca a aldeia toda, com cipós e estandartes;
há três passagens: o portão, a clareira da raposa e a trilha do mirante. Altura, formato e passagens ficam em `SeaConfig.Wall`. Todos os rostos e nomes são **originais** do jogo.

**Wano** (Id `Wano` em `SeaConfig`) é o mapa do arquivo `Wano_V5.glb` enviado pelo dono do jogo, no canto oposto do mar, longe da ilha inicial.

- Forma, cores e pintura são as do arquivo. `tools/fauna/wano_dono.py` passa o `.glb` para `SeaMeshes/Wano*`, `WanoPintura` e `WanoPlanta` (as colisões).
- `WanoClient` desenha só o que está perto; o servidor cria apenas os blocos invisíveis onde se pisa.
- Fora do arquivo entraram: cais, escadas de mão nos canais, 4 acampamentos de samurais errantes, a pousada Cerejeira e as missões da Sayo.
- As casas são sólidas (não dá para entrar) e a câmera pode atravessar as paredes. Teste: `tools/sim_wano.luau`.

**Enko, a raposa das nove chamas** (9 milhões de vida) mora na **Toca da Raposa** (Id `Toca` em `SeaConfig`), uma ilha só dela no canto sudeste do mar:
um campo aberto com 440 studs de raio de luta, torii e braseiros na chegada e árvores gigantes só na beirada.

| ![](preview/enko_toca.png) | ![](preview/enko_cara_v7.png) |
|---|---|

O modelo é o do arquivo `Kurama_85m_V7.blend`, enviado pelo dono do jogo: 85 m do focinho à garupa (304 studs), nove caudas, pelo e a animação `Kurama_Alerta`
que veio nele. `tools/fauna/raposa_dono.py` passa o arquivo para o jogo: grava as cores como aparecem no Blender, separa uma peça por osso e deixa cerca de um terço
dos fios de pelo, um pouco mais largos, para caber no Roblox (148 mil triângulos). Os dentes vão inteiros. `FoxPose` toca a animação e soma o movimento do jogo por cima:
as quatro patas pisam uma de cada vez e não escorregam (`Passadas`; na fúria, viram trote em diagonal), a coluna e a cabeça acompanham, as caudas ondulam da raiz
para a ponta e cada golpe é uma pose do corpo inteiro. Por dentro das juntas das patas há uma bola de pelo, para nada abrir quando dobra;
`RaposaMovimento` guarda os quadros. Tamanho e alcance dos golpes ficam em `FoxConfig`. A raposa anterior está em `guardado/raposa_antiga`.

O sopro (`OrbeRachada`, malha de `tools/fauna/orbe.py`) é uma bola lisa e redonda, roxo quase preto, com manchas macias de fumaça roxa
que correm devagar e um contorno fino de luz (referência: a do anime). Antes de sair ela respira; no voo fica firme e deixa um rastro de fumaça roxa. Ela se forma puxando
bolas vermelhas escuras e bolhas azuis. É a mesma na Bijudama do Modo Rikudou e no disco negro. No chão ela estoura com o fogo do
arquivo "5 vfxs" tingido de roxo.

![](preview/enko_orbe.png)

A esfera em etapas: ela firma as patas e ergue a boca; bolas de energia vermelha e azul sobem em espiral; a esfera cresce além da conta; a mira trava, ela baixa a cabeça
e a esfera é espremida até ficar densa; o corpo joga para a frente, atira e o tranco a empurra para trás.

![A esfera em etapas](preview/enko_esfera_etapas.png)

**Quatro jeitos de soltar a Bijudama** (`FoxConfig`): a esfera carregada, a **rajada** (5 pequenas em fila), a **chuva** (a esfera estoura no céu e cai em pedaços) e, só na
fúria, o **raio** que varre o chão. Os três primeiros saem desde o começo da luta. O `FoxBoss` reveza um golpe de corpo com uma Bijudama e evita repetir; toda explosão é avisada no
chão antes, e quem acerta é o servidor.

![Rajada, chuva e raio](preview/enko_bijudamas.png)

![A andada](preview/enko_andada.png)

| Fase | Golpe | O que faz | Como escapar |
|---|---|---|---|
| 1 e 2 | Garra | Rasga o chão na frente dela | Saia do círculo vermelho |
| 1 e 2 | Rugido | Empurra quem está perto e treme a câmera | Afaste-se |
| 1 e 2 | Salto | Cai em cima do lugar marcado | Saia do círculo |
| 2 (abaixo de 50%) | Esfera | Cresce na boca por 2,9 s, voa reto e explode num raio de 56 studs; a cratera some em 14 s | Quando a mira trava (1,9 s), o chão mostra o círculo: saia dele |
| 2 (abaixo de 50%) | Investidas | Três seguidas, cada uma com faixa no chão | Saia da faixa |

O prêmio é dividido pela **porcentagem do dano**: quem deu 75% do dano leva 75% dele. Abaixo de 1% não ganha nada.
Sem ninguém na clareira por 10 segundos, ela volta a dormir e recupera a vida. Os números ficam em `FoxConfig`.

| Arquivo | Onde | Faz |
|---|---|---|
| `FoxConfig` | ReplicatedStorage > Modules | Tamanho, arena e golpes |
| `FoxPose` | ReplicatedStorage > Modules | Corpo, patas e nove caudas independentes de nove gomos |
| `OrbeRachada` | ReplicatedStorage > Modules | A esfera escura com manchas roxas (sopro e Bijudama) |
| `VfxBijudama` | ReplicatedStorage > Modules | A Bijudama do Modo Rikudou: cresce segurando, voa e estoura |
| `VfxExplosaoRosa` | ReplicatedStorage > Modules | A explosão da Bijudama, do arquivo do dono do jogo (Kurama e raposa do mapa) |
| `VfxDomoLuz` | ReplicatedStorage > Modules | O chão e as pedras em volta da explosão, e a cúpula de reserva |
| `VfxGolpes` | ReplicatedStorage > Modules | Os efeitos do pacote nos ataques dos lutadores de anime |
| `FoxBoss` | ServerScriptService > Combat | Cérebro e dano (tudo no servidor) |
| `FoxClient` | StarterPlayerScripts > World | Desenho, aura, avisos e efeitos |
| `GroundWarn` | ReplicatedStorage > Modules | Avisos vermelhos no chão e na água |
| `MapVillage` | ServerScriptService > World | Peças da aldeia (portão, fonte, casas, rostos, cachoeiras) |

### 1.9.3 Folhas, vento e a vila nova

`Foliage` e `FoliageClient` trocam as copas lisas das árvores, moitas, pinheiros e cipós por malhas de folhas e fazem capim,
copas, cipós e bandeiras balançarem perto da câmera. Isso acontece só na tela do jogador. No Studio, sem dar Play, você ainda
vê as copas antigas. Se o Roblox não liberar a criação de malhas (**Experience Settings > Security > Allow Mesh / Image APIs**), as
copas antigas continuam no lugar.

**Planta da Vila (`World/MapVila.luau`)** — a ilha inicial inteira sai de uma praça redonda com a fonte: **oeste** chegada, portais,
pousada e mirante; **norte** rua das casas, arrozais, bambuzal e santuário; **sul** feira, laguinho, dojo e rua do porto até o cais;
**leste** portão da vila e, do lado de fora, os bandidos. Dentro da vila só há árvore plantada em lugar escolhido. Para procurar coisas
sobrepostas e ver a planta com os nomes: `python tools/preview/planta.py <luau> saida.png`.

A vila inicial ganhou uma praça com fonte no centro, caminho de pedras com musgo, barris, caixotes, lanternas quentes, pétalas
no vento e cores mais naturais.

### 1.9.3b Árvores de anime

`World/ArvoresLoja` troca as árvores do mapa por modelos gratuitos da loja do Roblox (folhas lisas e detalhadas, nenhuma quadrada), na mesma posição e altura. Existem dois jeitos de elas chegarem ao jogo; basta um:

1. **Pasta (recomendado).** No Studio, abra **View > Command Bar**, cole a linha abaixo, aperte Enter e salve o jogo. Ela cria a pasta `ServerStorage > ArvoresAnime`.

```lua
local F=Instance.new("Folder") F.Name="ArvoresAnime" for n,id in {Verde1=9813558016,Verde2=9203561683,Rosa1=97580195845587,Rosa2=80974560057890,Outono1=96627043728902,Pinheiro1=17118898603,Pinheiro2=12850055543} do local ok,o=pcall(function() return game:GetObjects("rbxassetid://"..id) end) if ok and o[1] then o[1].Name=n o[1].Parent=F else warn(n,o) end end F.Parent=game.ServerStorage
```

2. **Direto da loja.** Ligue **Allow Loading Third Party Assets** em **Experience Settings > Security**. O jogo baixa os modelos ao começar.

Sem nenhum dos dois, as árvores do próprio jogo continuam no lugar e o Output avisa. Para usar outra árvore, ponha o modelo na mesma pasta com o nome começando por `Verde`, `Rosa`, `Outono` ou `Pinheiro`. Scripts que venham dentro de um modelo são descartados. As árvores da ilha inicial usam `MapVila.Arvores` como tamanho (2,2 vezes o antigo).

Os modelos foram conferidos só pela página e pela foto da loja; dentro do Studio isso ainda não foi testado.

### 1.9.4 Bosque Selvagem e as feras

| Lobos | Tigres | Boss Urso Ancião |
|---|---|---|
| ![](preview/bq_lobos.png) | ![](preview/bq_tigres.png) | ![](preview/bq_boss_pancada.png) |

- Ilha de floresta com toca do urso, acampamento de caçadores, lago, casas na árvore e trilhas.
- Inimigos: Lobo Selvagem, Caçador, Tigre Listrado, Urso-pardo e o boss Urso Ancião, que se levanta e bate com as patas.
- As feras usam o mesmo combate dos outros inimigos: bloqueio, esquiva e defesa perfeita funcionam contra elas.
- Raposas, esquilos e corujas são mansos. A pessoa das missões da ilha se chama Jaci.
- Vida e prêmios: `GameConfig.Enemies`. Tamanho e alcance: `BeastConfig`. Passo e golpes: `LandPose` e `BirdPose`.

### 1.9.5 Montarias

Aperte **H** (ou **Menu > Montarias**). Montado, **H** desce.

| Montaria | Onde | Preço | Como anda |
|---|---|---|---|
| Baleia-jubarte | mar | grátis | leva dois; **E** salta |
| Urso-pardo | terra | 15.000 Ienes | 1,9 vez a velocidade a pé |
| Lobo de Guerra | terra | 60.000 Ienes | 2,6 vezes |
| Dragão Azul | céu e terra | 250.000 Ienes | pule para decolar; a câmera guia; **Espaço** sobe, **Ctrl** desce, **Shift** acelera |

| Baleia | Urso | Lobo | Dragão |
|---|---|---|---|
| ![](preview/mt1_baleia.png) | ![](preview/bq_montar_urso1.png) | ![](preview/bq_montar_lobo1.png) | ![](preview/bq_montar_dragao1.png) |

- A compra fica salva no perfil. O servidor confere preço, posse, recarga, altura e limite do mapa.
- Atacar no chão desmonta. Voando não dá para atacar: pouse primeiro.
- Montaria de terra não nada: na água funda ela some e avisa para chamar a baleia.
- Preço, velocidade, tamanho e altura do assento ficam em `MountConfig`. Regras: `Montaria` e `MountService`.
- Malhas das feras: `tools/fauna/feras.py`; golfinho, martelo e cavalo-marinho: `tools/fauna/marinhos.py`.

### 1.10 Clima

![](preview/67_tempestade.png)

O servidor sorteia o tempo, igual para todos: Sol, Nublado, Chuva, Tempestade ou Neblina.

- A chuva não cai debaixo de telhado, e lá dentro o som fica abafado.
- No Pico Branco a chuva vira neve; nas Dunas vira vento de areia.
- **Raios na chuva e na tempestade** (mais frequentes na tempestade): canal quebrado com galhos, clarão nas nuvens, faíscas onde bate e trovão atrasado pela distância. Alguns só acendem as nuvens.
- **Nuvens:** claras no sol, cinza quando fica nublado e quase pretas na tempestade. São as nuvens do próprio Roblox
  (`Terrain.Clouds`), que não aparecem com a qualidade gráfica muito baixa.
- **Velas:** o vento do clima enche o pano dos barcos perto da câmera. De longe volta a vela parada, para não pesar.
- Na tempestade há também vento forte e ondas 60% maiores.
- Chance, duração e força de cada tempo ficam em `WeatherConfig`. Para desligar o clima, use `Enabled = false`.
- O administrador troca o tempo no menu ADM, aba **Servidor**.

### 1.10b Tela inicial (o Santuário das Nove Marés)
![](preview/lob_1_inicio.png)

Ao entrar, o jogador vê o seu próprio avatar diante de um portal gigante. Volta com **F2** ou **Menu > Início**.

| Botão | O que faz |
|---|---|
| **JOGAR** | a tela sai voando, o avatar corre e salta para dentro do portal, e a câmera desce até ele na ilha (uns 3 s, sem tela preta) |
| **PERSONALIZAR** | troca o herói e a cor da faixa; cada herói tem a sua pose. O botão **APARÊNCIA** abre cabelo, rosto, roupa, capa, pele e raça |
| **LOJA** | os passes de enfeite. Enquanto o `Id` em `CrewConfig.Passes` for 0, aparece "ainda não está à venda" |
| Alto-falante e engrenagem | liga e desliga a música; gráficos, música, efeitos e som de combate |
| **NOVIDADES** | textos em `LobbyConfig.News` (é só trocar ali) |
| **AGORA NO MUNDO** | dia e noite, tempo e chefes como estão mesmo no servidor |

- `LobbyConfig` guarda cores, tomadas da câmera, tempos e notícias; `LobbyPose`, as poses; `LobbyCena`, a cena 3D; `LobbyUi`, a tela;
  `MainMenu` liga os botões ao jogo. As peças 3D saem de `tools/fauna/lobby.py` e os desenhos (logo, JOGAR, ícones) de `tools/lobby/desenhar.py`.
- O portal é o modelo enviado pelo dono do jogo (`Portal.rbxm`): arco de pedra com raízes e a energia girando dentro. Ele fica pronto em
  `ReplicatedStorage.Modelos.PortalMenu` e entra no menu por `Modelos.copy`. Para trocar: `python tools/modelos/converter.py portal <arquivo.rbxm>`.
- A logo, o botão JOGAR e os ícones usam `EditableImage`, e o piso usa `EditableMesh`. Se o Roblox recusar as imagens, entram letras no
  lugar; se recusar as malhas, o piso é montado com peças comuns (mais simples). A permissão fica em **Game Settings > Security > Allow Mesh / Image APIs**.
- Reabrir a tela no meio do jogo não protege de ataques: levar dano fecha a tela.
- Para testar sem ela: em `ReplicatedStorage`, atributo `PularMenu` = true.

### 1.11 Menu ADM

![](preview/70_adm_jogador.png)

Abra em **Menu > ADM** ou com a tecla **P**. Escolha o jogador com as setas do topo.

Sete abas: **Jogador** (Ki, Ienes, Rebirths, velocidade, pulo, curar, ilhas), **Poderes**, **Combate**, **Viajar**, **Mundo** (inimigos, Kraken, clima), **Moderação** e **Ajustes**.
As ações que não têm volta pedem dois toques.

**Quem é administrador:** o dono do jogo, sempre. Em jogo de grupo, quem tem cargo 254 ou 255. No teste do Studio, todos.
Para dar o menu a um amigo, coloque o UserId dele em `ServerScriptService > Admin > AdminConfig` (o número do link do perfil).

**Segurança:** esconder o botão é só enfeite. O servidor confere a permissão, o jogador e o valor em cada pedido, limita a
frequência e escreve no Output quem fez o quê. O que você der em Ki, Ienes, Rebirths, poderes e ilhas **fica salvo**.

---

## PARTE 2 — ModuleScripts de configuração (ReplicatedStorage > Modules)

- [`GameConfig`](src/ReplicatedStorage/Modules/GameConfig.luau): raridades, poderes/auras (chance, multiplicador de
  Ki, cor da aura, Skill com cooldown, dano e raio), ilhas, inimigos/bosses (vida, Ienes, Ki recomendado, respawn),
  treino, combate, Gacha, Rebirth (custo progressivo e multiplicador), sons e nome do DataStore. Também traz as
  funções de busca e `validate()`, que o servidor roda ao iniciar.
- [`NumberFormat`](src/ReplicatedStorage/Modules/NumberFormat.luau): `short(1500) = "1.5K"`, até `Dc` (10^33).
  Também tem `commas(1234567) = "1,234,567"`.

Para adicionar um poder novo, acrescente uma entrada em `GameConfig.Powers` e ajuste as chances para a soma
continuar 100. Para um inimigo novo, acrescente em `GameConfig.Enemies` e ponha uma Part com o atributo
`EnemyId` na pasta `EnemySpawns` da ilha (nas ilhas do mar, acrescente um acampamento em `SeaConfig`).

Os sons usam caminhos internos do Roblox (`rbxasset://sounds/...`), que existem em qualquer instalação do Studio.
Para usar sons seus, troque por `rbxassetid://<id>`.

---

## PARTE 3 — Servidor (ServerScriptService)

Copie cada arquivo para o objeto de mesmo nome. O tipo do objeto está no nome do arquivo: `.server.luau` é um
**Script** e `.luau` sem sufixo é um **ModuleScript**.

| Arquivo | Objeto no Studio | O que faz |
|---|---|---|
| [`DataManager.luau`](src/ServerScriptService/DataManager.luau) | ModuleScript `DataManager` | Veja abaixo. |
| [`CombatAndTrainServer.server.luau`](src/ServerScriptService/CombatAndTrainServer.server.luau) | Script `CombatAndTrainServer` | Treino e combate (veja abaixo). |
| [`GachaAndRebirthServer.server.luau`](src/ServerScriptService/GachaAndRebirthServer.server.luau) | Script `GachaAndRebirthServer` | Gacha, Rebirth e ilhas (veja abaixo). |
| [`MapKit.luau`](src/ServerScriptService/MapKit.luau) | ModuleScript `MapKit` | Peças do cenário usadas pelo MapBuilder. |
| [`SceneryLod.client.luau`](src/StarterPlayerScripts/SceneryLod.client.luau) | LocalScript `SceneryLod` (StarterPlayerScripts) | Tira da sua tela os enfeites pequenos das ilhas longe, para o jogo ficar leve. |
| [`MapWonders.luau`](src/ServerScriptService/MapWonders.luau) | ModuleScript `MapWonders` | Marcos gigantes do mapa, usados pelo MapBuilder. |
| [`Scenery.luau`](src/ReplicatedStorage/Modules/Scenery.luau) | ModuleScript `Scenery` (Modules) | Caminho do dragão e das carpas e o clima (luz e névoa) de cada ilha. |
| [`SceneryLife.client.luau`](src/StarterPlayerScripts/SceneryLife.client.luau) | LocalScript `SceneryLife` (StarterPlayerScripts) | Move o cenário, cria borboletas e pássaros e troca o clima conforme a ilha. |
| [`MapProps.luau`](src/ServerScriptService/MapProps.luau) | ModuleScript `MapProps` | Objetos que dão vida às ilhas, usados pelo MapBuilder. |
| [`MapBuilder.server.luau`](src/ServerScriptService/MapBuilder.server.luau) | Script `MapBuilder` (opcional) | Monta as 4 ilhas (veja abaixo). |

**DataManager** cuida do salvamento:
- Lê e salva no DataStore com `pcall` e 3 tentativas, mais autosave e `BindToClose`.
- Guarda Ki, Ienes, Rebirths, poder equipado, poderes obtidos, ilhas liberadas e abates.
- Se a leitura falhar, o jogador joga com um perfil temporário que **não** é salvo, para nunca apagar o
  progresso real.
- Espelha os valores em Attributes e no `leaderstats`, com os números formatados.

**CombatAndTrainServer** cuida do treino e do combate:
- Treino com cooldown e Auto-Treino.
- Nascimento e IA simples dos inimigos.
- Golpe com distância e cooldown conferidos no servidor.
- Skill em área com recarga por poder.
- Recompensas e renascimento dos inimigos.
- O Auto-Farm do lado do servidor.

**GachaAndRebirthServer** cuida do Gacha, do Rebirth e das ilhas:
- Roleta com peso, sorteada no servidor.
- **Aura de cada personagem** (`VfxAuraPack` + `Modelos/Auras`): 16 auras do pacote de 200 efeitos do dono, uma para cada personagem de anime, só durante o Despertar (a do Ichigo, amarela, no Bankai). Partículas, imagens e tempos do arquivo; Goku, Kakashi, Gojo, Tanjiro, Benimaru e Shisui receberam a própria cor. Limite de 230 partículas vivas por personagem, menos no gráfico baixo. Gerado por `tools/modelos/converter.py auras`.
- Aura 2.5D desenhada quadro a quadro (`VfxAura` + `AuraClient`), para quem não está no pacote: só existe durante o Despertar, no jogo e em todos os jogadores. Fora dele não há fogo, luz nem contorno no personagem, e por isso também não aparece no menu.
- Anúncio das raridades altas.
- Rebirth com custo progressivo.
- Compra de ilhas, viagem e Portais.

**MapBuilder** monta as 4 ilhas: chão, Spawn, pontos de inimigos e Portais. Só age se `Workspace.Islands`
**não** existir: com o seu mapa no lugar, ele não faz nada. Cada ilha tem uma base de rochas, pedras flutuando em
volta e lanternas com luz ao longo do caminho, além da decoração do tema:

| Ilha | Decoração |
|---|---|
| Vila Inicial | 4 casas, dojo, feira, bonecos de treino, lago com ponte, roda d'água e cachoeira, cerejeiras, torii, poço, horta com espantalho, varal, carroça, sino, carpas de pano, barcos |
| Floresta Ninja | Árvore anciã, pinheiros, bambuzal, 2 torres de vigia, cabana, cogumelos que brilham, acampamento com fogueira, casa na árvore, alvos com kunais, estatuazinhas de pedra, samambaias |
| Templo Espiritual | Pagode de 5 andares, colunata, altar com orbe, lagoa, cristais, árvores claras, sino, incenso, plaquinhas de desejos, jardim de areia, bandeirinhas, lanternas na água |
| Palácio Imperial | Castelo de 4 andares, arena do boss, muralha, bordos vermelhos, obeliscos, braseiros, tapete, tambores, armas, espadas gigantes, torres de guarda, poças de lava, tesouros |

**LightingSetup** (opcional) monta o visual de fim de tarde:
- `Atmosphere`, `Bloom`, `SunRays`, `ColorCorrection`, `DepthOfField` e `Clouds`;
- um oceano de água do Terrain, preenchido aos poucos com `FillBlock`.

Se você já tem a sua iluminação, não copie este script.

**Segurança (anti-exploit):**
- O cliente só *pede* as ações. Quem decide o Ki, os Ienes, o dano, o sorteio e o Rebirth é o servidor.
- Cada pedido tem cooldown por jogador no servidor:

  | Pedido | Cooldown |
  |---|---|
  | treino | 0,25 s |
  | golpe | 0,35 s |
  | Skill | 4 a 8 s |
  | Golpe Final | 20 a 30 s (metade se desperto) |
  | Gacha | 1,5 s |
  | Rebirth | 3 s |
  | viagem | 2 s |

- Combo, crítico, energia e Despertar são calculados e guardados só no servidor. O cliente apenas lê os Attributes.
- Os argumentos são validados:
  - o alvo precisa ser um inimigo vivo da pasta `Enemies` e estar dentro do alcance;
  - booleanos precisam ser booleanos;
  - o id da ilha precisa existir e estar liberado.
- A física dos inimigos fica com o servidor (`SetNetworkOwner(nil)`), então o cliente não consegue puxar nem
  teleportar NPCs.
- A vida real do inimigo fica numa tabela do servidor; o `Humanoid` do NPC não recebe dano.

---

## PARTE 4 — Cliente e HUD

### 4.1 ClientController (LocalScript)

Copie [`ClientController.client.luau`](src/StarterPlayerScripts/ClientController.client.luau) para um **LocalScript**
chamado `ClientController` em `StarterPlayer > StarterPlayerScripts`. Ele cuida de:

- **Entrada:**
  - clique ou toque golpeia o inimigo sob o cursor (ou o mais perto no alcance);
  - **E** ou **F** usam a Skill;
  - **R** solta o Golpe Final na direção da câmera;
  - **Ctrl** desperta (montado, Ctrl desce);
  - **Q** dá o dash;
  - os botões da HUD chamam os Remotes.
- **Juice:**
  - números de dano flutuantes: os da Skill são dourados, os do Golpe Final azuis e os críticos vermelhos, com
    "CRÍTICO";
  - **Golpe Final:**
    - esfera carregando, depois um raio Neon, anéis ao longo do caminho e explosão na
      ponta;
    - flash de tela e **cut-in de anime**: faixa inclinada com linhas de velocidade e o nome do golpe;
  - **Despertar:** coluna de luz, cut-in, `ColorCorrectionEffect` local na câmera e borda colorida na tela;
  - contador de combo ("12 HITS · +36% dano");
  - barra de energia (vira o botão "DESPERTAR! [Ctrl]" quando enche) e botão do Golpe Final com recarga;
  - pancada do boss: onda vermelha. Quem estiver dentro é empurrado pelo próprio cliente, que é dono da física do
    personagem.
  - tremor de câmera leve via `Humanoid.CameraOffset`;
  - sons locais e partículas de golpe;
  - onda de choque e esfera da Skill na cor do poder;
  - coluna de luz no Rebirth;
  - "+Ki" subindo da barra de Ki;
  - roleta do Gacha passando pelos nomes;
  - avisos no topo da tela.
- **Auto-Farm:** anda até o inimigo mais perto. Quem ataca é o servidor, com o mesmo cooldown do clique.

### 4.2 A interface

Não precisa montar nada no StarterGui: os scripts criam a tela inteira. A arte (ícones, moldura, líquido das barras) é original,
desenhada por `tools/hud/desenhar.py` e `tools/barras/desenhar.py` e guardada em `Modules > HudArt` e `BarArt`.

| Parte | Onde fica | Script |
|---|---|---|
| Vida, energia, nível, XP, Ki, Ienes, Rebirth e efeitos com tempo | canto inferior esquerdo | `StatusBars`, `LevelClient` |
| Festa, Clã, Habilidades (K), Personagem (L), Jornada (O), Menu, Loja (N) | menu lateral | `MenuLateral`, `JanelasClient` |
| Golpes Z X C V F, com recarga e destaque | embaixo, no centro | `BarraDeArtes`, `ClientController` |
| Atalhos, lugar, bússola, alvo da missão, jogadores online | faixa de cima | `TopoClient` |
| Janelas | `Modules > Janelas` | `Loja`, `Festa`, `Cla`, `Arvore`, `Personagem`, `Jornada` |

- **Estilo:** cores, letras, botões, sombras e animações ficam em `FantasyUi`. Janela nova: `Ui.window` + `HudWindows.register`.
- **Celular e tablet:** o menu lateral vira uma gaveta e os golpes vão para perto do polegar. A escala se ajusta à tela.
- **Festa** (`PartyService`): até 4 pessoas do mesmo servidor. Não se machucam no PvP e dividem 40% do XP quando estão perto.
- **Clã** (`ClanService`): ¥5.000 para fundar, até 20 membros, pontos por inimigo derrotado, sigla na frente do nome. Fica num
  DataStore próprio; o nome passa pelo filtro de texto do Roblox. Com o DataStore desligado, o clã só vale naquele servidor.
- **Árvore de Habilidades:** `LevelConfig.Tree`. O bônus é calculado no servidor.
- **Trocar de poder:** remote `EquipPower`, só entre os poderes que o jogador já tem.
- Os números de Festa e Clã ficam em `SocialConfig`.

| Computador | Celular |
|---|---|
| ![](preview/hudpc_04_luta.png) | ![](preview/hudcelular_04_luta.png) |

| Menu | Árvore | Personagem | Clã |
|---|---|---|---|
| ![](preview/hudpc_05_menu.png) | ![](preview/hudpc_10_arvore.png) | ![](preview/hudpc_11_personagem.png) | ![](preview/hudpc_09_cla.png) |

Fotos novas: `python3 tools/preview/hud.py <luau> <node_modules> <fundo.png>`. Testes: `tools/sim_hud.luau`.

Outras imagens, geradas pela prévia (as cinco primeiras ainda mostram a tela antiga):

| Luta | Golpe Final | Boss | Gacha | Ilhas |
|---|---|---|---|---|
| ![](preview/01_luta.png) | ![](preview/09_golpe_final.png) | ![](preview/10_boss_arena.png) | ![](preview/02_gacha.png) | ![](preview/03_ilhas_menu.png) |

| Mapa | Vila | Floresta | Templo | Palácio (boss) |
|---|---|---|---|---|
| ![](preview/50_mar_aereo.png) | ![](preview/05_vila.png) | ![](preview/07_floresta.png) | ![](preview/06_templo.png) | ![](preview/08_palacio.png) |

| Rua da Vila | Lago | Árvore anciã | Pagode | Castelo |
|---|---|---|---|---|
| ![](preview/12_vila_rua.png) | ![](preview/13_vila_lago.png) | ![](preview/14_arvore_ancia.png) | ![](preview/15_pagode.png) | ![](preview/16_castelo.png) |

| Dragão do Palácio | Raposas guardiãs | Carpas e halo | Torii no mar | Sakura gigante |
|---|---|---|---|---|
| ![](preview/25_dragao.png) | ![](preview/26_raposas.png) | ![](preview/27_carpas_halo.png) | ![](preview/28_torii_mar.png) | ![](preview/29_sakura.png) |

| Poço da Vila | Acampamento | Sino do Templo | Entrada do Palácio | Casa na árvore |
|---|---|---|---|---|
| ![](preview/18_vila_vida.png) | ![](preview/19_acampamento.png) | ![](preview/20_templo_jardim.png) | ![](preview/21_palacio_entrada.png) | ![](preview/22_casa_arvore.png) |

---

### 4.3 Movimento e defesa (MoveConfig, MoveService, MoveClient)

**Movimento V2** (`MovimentoV2`, `MovimentoV2Client`, `MovimentoV2Pack`): animações e sons do arquivo do dono (`OS_Movement_V2.rbxl`), regras escritas para este jogo.

| Movimento | Como usar |
|---|---|
| Deslizar | correndo, Alt esquerdo (celular: botão ao lado da bota, só aparece correndo; controle: B). Ladeira abaixo acelera; pular no meio leva a velocidade |
| Correr na parede | correndo e no ar, ao lado de uma parede. Espaço salta para longe dela; a mesma parede só vale de novo depois do chão |
| Passar por cima | correndo contra mureta de 1,5 a 3,6 studs: sozinho. Andando: pulando. Três animações se revezam |
| Subir a beirada | no ar, indo contra uma parede que acaba perto da cabeça |
| Pulo longo | pular correndo na ponta de um lugar alto; cai rolando |
| Rolamento | apertar deslizar pouco antes de cair, correndo |

Não funcionam montado, sentado, na água, em cena, voando, de guarda, atordoado, no meio de um golpe ou dentro de um gigante. O fôlego é cobrado no servidor (`ManobraRequest`); nenhum protege de golpe
nem dá dano. `MovimentoV2.Ativo = false` desliga; `AnimationConfig.MovimentoV2 = false` volta o andar anterior. Animações: `converter_movimento.py ARQUIVO.rbxl SAIDA.luau v2`. Teste: `tools/sim_movimentov2.luau`.

- **Q** (ou dois toques em W/A/S/D): dash, do sistema enviado pelo dono do jogo ("Dash System :)"). Do arquivo: as cinco animações, 92 studs/s por 0,5 s
  (para trás, 0,52 s), a câmera curva o caminho, no ar a altura fica presa, para ao encostar na parede, vento com 28 partículas, rastros nos braços e
  pernas, sombras brancas, som e a abertura da câmera. Do jogo: custa 30 de fôlego e por 0,32 s nenhum golpe entra (a proteção vale no máximo uma vez a cada 1,1 s).
  Não foram instalados do arquivo: caminhada, corrida, balanço de câmera e trava de câmera, que brigariam com os do jogo.
  Gerar de novo: `python -I tools/anim/converter_movimento.py sistema.rbxm src/ReplicatedStorage/Modules/AnimationSystem/DashPack.luau dash` e
  `python -I tools/vfx/converter_dash.py sistema.rbxm src/ReplicatedStorage/Modules/DashVento.luau`. Ajustes em `MoveConfig.Dash`.
- **Espaço no ar**: até três pulos extras, com anel de ar. Queda alta termina em pouso pesado.
- **Segurar T**: guarda. Erguida na hora certa vira defesa perfeita (faísca dourada, atordoa quem bateu). A postura acaba, a guarda quebra.
- Efeitos de estado: queimadura, congelamento, sangramento, atordoado, eletrificado, veneno e repulsão (`MoveConfig.Status`).
- Tudo é decidido no servidor (`Guarda`, `StatusEffect`, `Hitbox`, `Speeds`). Para ver as caixas de acerto: atributo `MostrarHitboxes = true` no Workspace.

### 4.4 Poderes por tecla (PowerConfig, Elementos, VfxElementos)

- **Z** rápida, **X** movimento, **C** área, **V** suprema, **F** utilitária. E e R continuam valendo como Z e V.
- Quatro poderes novos completos: Imperador das Chamas (Épico 4%), Zero Absoluto (Épico 4%), Senhor do Trovão (Lendário 2%) e Besta Interior (Mítico 0,9%). Os antigos ganharam as teclas que faltavam.
- Para criar um poder: copie um bloco de `PowerConfig.Powers`, troque os números e tire a chance dele de outro poder em `GameConfig.Powers` (a soma precisa dar 100).

### 4.4b Pacote de efeitos (VfxPacote)

`VfxPacote` traz os cinco efeitos do arquivo "5 vfxs" (explosão, tornado, bola de fogo, raio e chão rachado) com as 22 imagens originais do catálogo. Cada efeito aceita tamanho e cor do poder, some sozinho e tem limite de 14 ao mesmo tempo (5 no modo leve).

- Fogo: bola de fogo no rastro, explosão e chão em brasa no impacto. Coluna de Fogo e Pilar Azul: tornado de fogo. Vento: tornado. Raio: raio desenhado e marca no chão. Gelo, Sombra e Energia: chão rachado na cor do poder.
- Também em: Trovão Violeta, Inferno Cerúleo, Mar de Chamas e na flecha de fogo. Usar em outro golpe: `kit.pack("Tornado", lugar, { Scale = 1, Color = cor, Hot = corClara })`.

### 4.4d Fogo do jogo (Fogo)

`Fogo` guarda o fogo oficial: as chamas animadas do arquivo "5 vfxs". Usam estas imagens as habilidades e explosões de fogo (`kit.puffs`, `kit.blaze`, `kit.tongue`, `kit.fireRing`), a flecha de fogo, o Mar de Chamas, a Muralha, o sopro, a raposa, a queimadura, os braseiros, as fogueiras e o chefe enfurecido. `kit.emitter` troca sozinho a textura de energia pela chama quando a cor é de fogo. Para fogo de outra cor, basta passar a cor: `kit.blaze(chao, raio, altura, cor, corClara, segundos)`. No cenário: `Fogo.burn(peca, tamanho, cor)`. A batida do meteoro continua só com poeira.

### 4.4c Pacote de combate (VfxCombate, VfxCombateDados)

13 dos 96 efeitos do arquivo "100+ Combat VFX Pack", escolhidos pela beleza e pelo peso, com as imagens e os números do arquivo. Mudanças: a cor é a do golpe, o tamanho é pedido em studs e o brilho tem limite. Há um teto de 110 emissores ao mesmo tempo (26 no modo leve); acima dele o golpe usa o clarão simples.

- `Golpe` socos e defesa; `Forte` ascendente, guarda quebrada e acerto do Golpe Final; `Critico` defesa perfeita, finalização e gelo; `Corte` e `Giro` espada e vento; `Impacto` punho no chão; `Vento` queda; `Cratera` golpe do chefe; `Clarao` Golpe Final; `Faisca`, `Sombra`, `Energia` elementos; `Supremo` raio e energia grandes.
- Usar em outro golpe: `kit.combat("Golpe", CFrame.new(lugar), { Size = 6, Color = cor, Hot = corClara })`.

### 4.5 Nível, atributos e gráficos (LevelConfig, LevelService, LevelClient, Graphics)

- Derrotar inimigos e completar missões dá XP. Cada nível: +1% de dano e 3 pontos para Força, Espírito, Vitalidade ou Fôlego (tecla **K** ou a plaquinha "Nv"). O Rebirth não zera o nível.
- **Menu > Ajustes** (`Ajustes`, `Graphics`): gráficos (o Automático mede os quadros por segundo e ajusta), partículas, música, efeitos sonoros, tremor, clarões, câmera dos golpes, tamanho da interface e sensibilidade do mouse. Tudo fica salvo.
- "Câmera dos golpes: Simples" tira as cenas de câmera e os zooms; "Clarões: Zero" tira os clarões que cobrem a tela.
- Os números de dano são reaproveitados (`DamageNumbers`, object pooling).

### 4.6 Som, música e câmera (AudioConfig, Audio, MusicClient)

- Cada golpe toca em camadas: conjuração, impacto e um grave com eco. O som vem do lugar do golpe e some com a distância.
- Uma música por ilha, uma no mar e duas de boss (troca com metade da vida). Todas são da APM Music ou da própria Roblox.
- Volumes e tremor ficam em **Menu > Ajustes**.

### 4.7 Praia e mar (SandConfig, BeachClient, OceanClient, ReefClient)

- Areia seca dourada, areia molhada escura e grama entrando em línguas irregulares. O raso é turquesa; o mar aberto continua azul-escuro.
- Água do Terrain (LightingSetup): `WaterReflectance = 0.35`, `WaterTransparency = 0.05`, `WaterWaveSpeed = 12`; a cor vem de `SeaConfig` e o raso de `SandConfig.Shallow`.
- **Areia PBR própria (opcional)**: um script do jogo não pode criar isso, é preciso fazer no Studio.
  1. Envie três imagens 1024x1024 que se repetem sem emenda: cor, normal (padrão OpenGL) e rugosidade (branco = fosco, preto = molhado).
  2. Em **Material Manager**, crie um `MaterialVariant` com base `Sand` (rugosidade média 0,9) e outro com base `Mud` (0,35), ambos com `StudsPerTile = 14` e padrão `Organic`.
  3. Marque **Set as Override** nos dois.

### 4.8 Natação livre (NadoConfig, Nado, NadoService, NadoClient)
Mecânica adaptada do pacote "FREE Swim System" (@skaterstudios / @momentumcash), enviado pelo dono do projeto.
- **Como nada**: vai para onde a câmera olha (para baixo, mergulha). Segurar o pulo sobe; dois toques rápidos dão um giro com impulso; pular
  na superfície salta para fora da água. Parado perto da superfície, o corpo boia. No raso, volta a andar.
- **Fôlego**: 24 s embaixo d'água, 4,5 s para encher na superfície. Barra ao lado da cabeça e borda vermelha quando falta. Sem ar perde 15% da
  vida por segundo; quem solta os controles sobe sozinho. O ar (atributo `Ar`) e o dano são contados no **servidor**.
- **Visual e som**: bolhas (no máximo 64), rastro nas mãos e nos pés de todos os nadadores por perto, som abafado, câmera que inclina.
- **Integração**: montaria, barco, voo e cenas mandam no corpo e desligam o nado; gelo, veneno e atordoamento valem na água; a esquiva segue a
  direção do nado; o teto de velocidade (24,5) fica abaixo do tubarão (25). Todos os números ficam em `NadoConfig`.
- **O que mudou do pacote**: era R15 e pedia para publicar 3 animações; aqui elas foram refeitas para o R6 (`tools/anim/nado.py`) e já funcionam.
  O afogamento era decidido pelo jogador; agora é pelo servidor.
- **Teste**: `python3 tools/run_sim.py luau tools/sim_nado.luau` (simulador, não é o Roblox Studio).

## Golpes: variação e peso na luta cheia

- **Acerto que varia** (`VfxVaria`, malhas `Estouro` feitas por `tools/fauna/estouros.py`): cada lutador tem duas ou três formas 3D próprias
  para o momento do acerto. Elas se revezam sem repetir a última, com ângulo e tom um pouco diferentes.
- **Raio 3D em todo o jogo** (`VfxFaisca`): qualquer poder que usa `kit.bolt` ganhou o raio em malha, com até 56 ao mesmo tempo.
- **Válvula** (`Graphics.watch`): com muita gente soltando poder junto, os golpes novos levam menos enfeite; a tela esvazia e volta tudo.
- **Animação R6**: poses em `tools/anim/clipes.py`; `python r6.py video pasta 0 120` grava os bonecos em movimento.

| Objetos de efeito na tela ao mesmo tempo | Antes | Agora |
|---|---|---|
| Luta com 8 pessoas soltando golpes pesados (pico) | 2633 | 1030 |
| O golpe mais pesado do jogo (pico) | 1723 | 891 |

Contado no simulador com `tools/medir_golpes.luau`: não é FPS.

## Desempenho na placa de vídeo: menos peças, sombras e triângulos

O desenho pesava bem mais que os scripts. O que mudou:

| O que o jogo mandava desenhar com você na Vila | Antes | Agora |
|---|---|---|
| Peças | 23 800 | 14 900 |
| Peças com sombra | 14 200 | 6 700 |
| Triângulos | 1 013 mil | 514 mil |
| Placas de nome ligadas | 197 | 22 |

Contado no simulador, sem descontar o que está atrás da câmera: não é FPS.

- **Árvores e moitas** (`Foliage.distant`, malhas `Longe`, feitas por `tools/fauna/longe.py`): a mais de 210 studs trocam por outra do mesmo formato com um quinto dos triângulos.
- **Horizonte** (`Horizonte`): cidade, cais e pousadas; a peça que ocuparia uns 3 pontinhos da tela não é desenhada. As paredes ficam.
- **Inimigos** (`EnemyLod`, `EnemySkin.doze`): o comum a mais de 520 studs não é desenhado; sem ninguém por perto a animação de parado descansa.
- **Sombras** (`World/Sombra`): janela, friso, fileira de telha, vareta fina e miudeza ficam sem.
- **Mar** (`OceanClient`): no meio da ilha a malha é refeita 4 a 8 vezes mais devagar que o quadro, em vez de a cada 2.
- **Travadinhas**: a troca de enfeites ao andar (`SceneryLod`) passou de 300 para 60 peças por quadro, e as malhas do começo são montadas em pedaços menores.
- **Gráficos no Automático**: desce um nível quando o jogo fica abaixo de 45 quadros por segundo (era 34), medindo a cada 3 s depois dos primeiros 25 s.
- **F8**: mostra quadros por segundo e o que está pesando (`Medidor`). Testes: `tools/sim_leve.luau`.

## Desempenho: só se conta o que aparece na tela

`Visao` (ReplicatedStorage > Modules) responde se uma coisa pode aparecer na tela, com 15 a 35 graus de folga de cada lado. Quem anima o
mundo pergunta antes de mexer. O que está atrás da câmera espera parado e volta no lugar certo antes de entrar na tela. Nada foi
tirado, nenhuma distância diminuiu e a qualidade gráfica é a mesma.

| O que | Antes | Agora |
| --- | --- | --- |
| Bichos do mar: peças movidas por quadro, em mar aberto | 1132 | 160 |
| Inimigos por perto: juntas movidas por quadro, na Vila | 114 | 54 |
| Rostos: mudanças por quadro, na Vila | 64 | 1,4 |
| Bandeiras, carpas, dragão e barcos: peças por quadro, na Vila | 93 | 37 |
| Guardião de ossos: transparências reescritas por quadro | 226 | 0 |
| Conta das ondas (OceanClient `compute`) | 1453 ms | 947 ms |
| Ler as malhas ao entrar (`CarMesh.decode`) | 10,1 ms | 3,3 ms |

- São medidas do simulador, com uma câmera parada olhando para o norte: servem para comparar antes e depois, **não são FPS**. O ganho muda
  conforme para onde se olha.
- Os 224 studs em volta da câmera têm a onda sempre contada. Quando a malha do mar pula de lugar, tudo é contado de novo.
- Medir de novo: `python3 tools/medir_quadros.py <luau> ilha|mar|gigante` (com `perfil` no fim, mostra o tempo por função).

## Testes fora do Studio

Ferramentas em [`tools/`](tools):

- `python3 tools/lint.py <luau-analyze>`: roda o analisador oficial do Luau. Os avisos que só aparecem por faltarem
  as definições do Roblox são filtrados.
- `python3 tools/api_check.py <API-Dump.json>`: confere Enums, propriedades e métodos contra o dump da API
  ([Roblox-Client-Tracker](https://github.com/MaximumADHD/Roblox-Client-Tracker)).
- `python3 tools/run_sim.py <luau>`: roda os scripts **reais** de `src/` num simulador com relógio virtual, com
  DataStore em memória e física mínima. Executa os cenários de [`tools/sim_scenarios.luau`](tools/sim_scenarios.luau):
  - treino e autoclicker;
  - golpe de longe e alvos falsos;
  - recompensas e renascimento;
  - recarga da Skill e Auto-Farm;
  - combo, críticos e a taxa de crítico em 400 golpes;
  - Despertar: recusado sem energia, dano x2, Ki x2 e fim no tempo certo;
  - Golpe Final:
    - acerta só quem está dentro do raio;
    - respeita a recarga;
    - não quebra com uma direção inválida (texto ou NaN);
  - boss: pancada com aviso e fúria abaixo de 50%;
  - Gacha: cobrança, cooldown e a distribuição de 3000 giros contra as chances;
  - Rebirth;
  - ilhas e portais;
  - salvamento, e o DataStore fora do ar;
  - a HUD do cliente.
- `python3 tools/run_sim.py <luau> tools/sim_skins.luau`: skins com um catálogo **simulado** (itens pedidos, item
  removido, catálogo fora do ar ou travado), animação, rosto e efeitos que somem sozinhos.
- `python3 tools/run_sim.py <luau> tools/sim_map.luau`: caminho e pontos de inimigos livres, Spawn, Portais, limite de peças
  do mapa, SceneryLod e SceneryLife (dragão, roda d'água, clima).
- `python3 tools/run_sim.py <luau> tools/sim_combate.luau`: sequência no clique, golpe final, ritmo, fôlego, corrida, barras,
  poses e câmera de cinema.
- `python3 tools/run_sim.py <luau> tools/sim_infinito.luau`: véu, atração, repulsão, Vazio Roxo, domínio, recargas e
  pedidos inválidos.
- `python3 tools/run_sim.py <luau> tools/sim_city.luau`: cidade (pastas, peças presas, ruas livres), portões, física dos carros, quem dirige e CityLod
- `python3 tools/run_sim.py <luau> tools/sim_waves.luau`: tamanho das ondas, malha do mar, barco andando e parado
  sobre as ondas (o convés tem de ficar seco), rastro de espuma, tempestade e nado em mar aberto.
- `python3 tools/run_sim.py <luau> tools/sim_weather.luau`: sorteio do clima, chuva e telhados, neve, areia, raios, e as
  poses dos bandidos.
- `python3 tools/run_sim.py <luau> tools/sim_sea.luau`: terreno, ilhas, caminhos dos cais, vagas e saída dos barcos,
  pilotagem (com motores **simplificados**), ilha bloqueada, elevador, inimigos que dormem longe e o menu ADM (permissões, valores inválidos e botões).
- `python3 tools/run_sim.py <luau> tools/sim_raposa.luau`: todos os golpes da Enko, dano, fúria, divisão do prêmio, desistência, desenho, folhas e rostos.
- `python3 tools/run_sim.py <luau> tools/sim_ceifa.luau`: os quatro golpes da Rei das Maldições, recargas, pedidos inválidos e limpeza dos efeitos.
- `python3 tools/run_sim.py <luau> tools/sim_guerra_tela.luau`: efeitos das artes, barra de ícones, passos sem deslizar e golpes emendados do Colosso no cliente.
- `python3 tools/run_sim.py <luau> tools/sim_regente.luau` e `tools/sim_regente_tela.luau`: Regente do Crepúsculo: regras no servidor, e corpos, golpes, traje e domínio no cliente.
- `python3 tools/run_sim.py <luau> tools/sim_guerra.luau`: os golpes da Madaro Utchira, o Colosso (cortes, alcance, autoclicker, fim) e a limpeza dos efeitos.
- `python3 tools/place/build_place.py <luau> <rojo>`: refaz o `AnimeLegacySimulator.rbxl` com o
  [Rojo](https://rojo.space) e confere se os scripts e o mapa dentro dele são os mesmos de `src/`. Rode depois de
  mudar qualquer script.
- `python3 tools/run_sim.py <luau> tools/sim_fauna.luau`: tubarões, Kraken (subir, os cinco golpes, desviar de cada um, dormir, morrer) e chamar barco, com pedidos inválidos.
- `python3 tools/run_sim.py <luau> tools/sim_lobby.luau`: a tela inicial: todos os botões, câmera, animação, tamanhos de tela e a entrada pelo portal.
- `python3 tools/run_sim.py <luau> tools/sim_aura.luau`: a aura só no Despertar, os oito desenhos, primeira pessoa e limpeza.
- `python3 tools/run_sim.py <luau> tools/sim_fauna_tela.luau`: o que o cliente desenha: Kraken (boca, piscada, golpes, limpeza), animais e menu Barcos.
- `python3 tools/run_sim.py <luau> tools/sim_vento.luau`: velas com física, nuvens de cada tempo e o tombo da baleia.
- `python3 tools/run_sim.py <luau> tools/sim_montarias.luau`: comprar, salvar, montar, descer, combate, limites, voo do dragão e desenho das feras.
- `python3 tools/run_sim.py <luau> tools/sim_cratera.luau`: buraco do meteoro só onde ele cai, o que fica protegido e a volta do chão.
- `python3 tools/run_sim.py <luau> tools/sim_grama.luau`: a grama cobre a ilha inteira de uma vez (`GrassClient`, `Grama`) e nada nasce ao longe.
- `python3 tools/run_sim.py <luau> tools/sim_pousadas.luau`: uma pousada livre em cada ilha, porta aberta, dono de pé e descanso conferido.
- `python3 tools/run_sim.py <luau> tools/sim_missoes.luau`: NPCs em todas as ilhas, aceitar, contar, pagar, pedidos inválidos e a tela.
- `tools/fauna/kraken.py`, `bichos.py`, `facetados.py`, `corais.py`, `dedos.py`, `rochas.py`, `energia.py`, `glaciar.py`, `colosso.py` e `samurai.py`: esculpem os animais, os corais, as mãos, as pedras, as formas de energia, o gelo e o colosso no Blender e escrevem `Modules/SeaMeshes`.
- `CENA=cidade`, `mar`, `ondas`, `tempestade`, `bandido` ou `fauna` antes do comando abaixo exporta só aquela cena.
- `REUSAR=1` antes do comando abaixo tira fotos sem exportar as cenas de novo.
- `python3 tools/preview/make_preview.py <luau> <node_modules>`: gera as imagens de `preview/`. Precisa de
  three.js, das fontes do @fontsource e do Playwright.

O simulador **não é o Roblox**: não tem renderização, colisão de verdade, rede, replicação nem o motor de física.
Ainda é preciso testar no Studio, de preferência com **Test > Start** usando 2 jogadores.

## Peso dos golpes

- `ImpactFrames`: por até três quadros (cerca de 0,2 s) o cenário vira um desenho chapado com riscos, na cor do golpe, e os corpos viram silhueta. Só quem usou o golpe vê, com descanso de 0,9 s entre um e outro. Quem põe o tremor em Zero ou pede menos movimento no aparelho não vê.
- `HitStop`: quem bate e quem apanha param por até 0,16 s e o corpo atingido vibra. É só visual; o dano continua no servidor.
- `VfxFlip` + `VfxFolhas`: estouro, fumaça, fogo e faísca desenhados em 16 quadros (`tools/vfx/flipbook.py`), montados na hora com EditableImage. No máximo 44 na tela (16 em aparelho fraco). No jogo publicado, precisa de "Allow Mesh / Image APIs" ligado; sem isso, valem as partículas antigas.
- `RastroMaos`: rastro de luz nas mãos, na cor do poder.
- Teste: `tools/sim_impacto.luau`. Fotos: `CENA=combate PARTES=quadro`.

## Jornada, queda e finalização

- **Jornada (tecla O)** — `JornadaConfig` (números e textos), `JornadaService` (servidor) e `Janelas > Jornada` (tela).
  - Presente diário: sete dias seguidos; o dia vira à meia-noite UTC pelo relógio do servidor. Faltar um dia recomeça do primeiro.
  - Desafios: três por dia, iguais para todos. Conquistas: 17. Os prêmios em Ienes sobem 5% por nível.
  - Títulos aparecem em cima da cabeça e são só enfeite: não mudam dano, vida nem ganho.
  - Outros scripts contam acontecimentos com `DataManager.record(player, "Chave", quantidade)`. Tudo é salvo em `Journey`.
- **Queda** (`GameConfig.Aerial`): clicar no ar, a partir de 4 studs de altura, mergulha até o chão. O servidor mede a altura, a área, o dano e a recarga.
- **Finalização** (`GameConfig.Finisher`): do terceiro golpe em diante, inimigo comum com até 20% da vida cai num golpe só. Não vale para chefe nem jogador, nem no Auto-Farm.
- **Música de combate** (`AudioConfig.Fight`): entra depois de 3 s de luta e sai 7 s depois do último golpe que acertou. A de chefe continua com prioridade.
- Teste: `python3 tools/run_sim.py <luau> tools/sim_jornada.luau`.
- **Vitória e derrota** (`DesfechoClient`): derrotar um chefe mostra os ganhos e a pose de vitória; perder faz o corpo cair inteiro (`BreakJointsOnDeath` desligado no `LevelService`) e conta o tempo para voltar.

## Animações dos golpes e da derrota

- `PosePoderes`: cada golpe tem as suas chaves `{ quando, pose, corte }`. De 0 a 1 é a preparação (1 = o golpe sai, na hora do dano); acima de 1, segundos depois. Golpe novo sem animação usa a pose do formato (`MovePose`).
- `Queda`: o servidor escolhe a queda dos inimigos pelo lado e pela força do último golpe (atributo `Fall`) e prende o corpo no chão; o `QuedaClient` anima, levanta poeira e desfaz o corpo em luz. O corpo do inimigo fica 2,7 s na tela e o do chefe 4,4 s. No ar, no mar ou no barco, quem cuida da queda é a física.
- Vale em R6 e em R15. Teste: `tools/sim_queda.luau`. Folha de poses: `CENA=combate PARTES=poses-<poder>` (ou `poses-Queda`).

## Battlegrounds: combate aéreo, espada, energia sombria e Despertar
- **Combate aéreo** (`Combat/Aereo`, `Combat/Reacoes`, `Modules/Reacao`, `ReacaoClient`): o 5º golpe da sequência lança o inimigo; pule, acerte até 3 golpes no ar e o seguinte o crava no chão. Limites em `GameConfig.Aereo`. Bosses e bichos não são lançados.
- **Impacto no chão** (`Modules/ImpactoSolo`): `play({ Position, Normal, Intensity, Radius, Material, Duration, Quality, Glow })` levanta placas do material do chão, com rachaduras e poeira. Some sozinho, sem colisão, no máximo 130 placas.
- **Despertar (Ctrl)**: Z, X, C e V viram quatro especiais (`Modules/Habilidades/Despertar`). O servidor recusa especial sem Despertar e normal durante ele. Infinito Celeste, Rei das Maldições, Madaro Utchira e Regente mantêm as próprias artes.
- **Lâmina da Ventania** (Lendário, 1,5%): katana na mão, seis cortes próprios, rastro preso à lâmina e faíscas em parede (`Modules/Espada`). **Coração Sombrio** (Mítico, 0,9%): energia sombria. A Aura Iniciante passou de 47,8% para 45,4% para a soma continuar 100%.
- **Quebra-guarda**: campo `Breaks` da habilidade; aparece um escudo vermelho partido em cima de quem usa. **Paredes**: `Combat/Linha` impede que golpes atravessem paredes. Golpe forte quebra as caixas do cenário, que voltam em 26 s.
- **Janela Poderes** (L > Ver golpes): boneco, estilo, habilidades explicadas, especiais e o botão Escolher.
- **Gráficos Ultra** e sons novos em `sons/` (Sombra, Vento, Lamina, Chute), que precisam ser enviados ao Roblox e colados em `AudioConfig.Proprios`; sem isso tocam camadas prontas do Roblox.
- As animações são poses feitas em código: nenhum AnimationId é necessário.
- Testes: `tools/sim_aereo.luau` e `tools/sim_despertar.luau`.

## Explosões que evaporam, domínios inteiros e ataque carregado

- **VfxResto**: a nuvem da explosão fica no ar, encolhe, sobe e fica transparente até sumir. Vermelho e Azul: 13 s. Vazio Roxo: 15 s (o máximo). Fuga: 11 s. Explosões grandes dos poderes de elemento: 4 a 10 s. No máximo 6 restos ao mesmo tempo (3 na qualidade baixa, onde também duram menos).
- **VfxCupula**: a casca preta dos domínios. Fica inteira o tempo todo, racha no último meio segundo e quebra em 32 cacos no mesmo instante.
- **Causa do sumiço da esfera**: o serviço `Debris` do Roblox guarda no máximo 1.000 objetos e apaga os mais antigos. Os efeitos não o usam mais (`Vfx.kit.expire`).
- **Domínios**: Vazio Infindo 16 s; Santuário Malevolente 47 s, com pulsos de 1,3x. O céu é de `tools/fauna/santuario.py` (a lua e os juncos saíram do domínio a pedido do dono); o templo é o modelo do dono do jogo (veja "Sukuna").
- **Ataque carregado** (`CargaConfig`, `Combat/Carga`, `CargaClient`): segurar a tecla ou o botão por até 1,6 s aumenta o golpe até 2x no tamanho e 1,5x no dano. Toque rápido = golpe normal. O servidor mede o tempo. Quem carrega anda mais devagar e perde a carga se for atordoado. Avanço, teleporte, escudo, voo, raio em cadeia, domínios, gigante, meteoro e as artes do Regente não carregam.
- Malhas novas: `tools/fauna/cupula.py`, `santuario.py` e `nuvem.py`. Teste: `tools/sim_carga.luau`.

## Laboratório de VFX

Em `vfx-lab/` há um lugar separado do jogo para criar e testar efeitos: seis efeitos prontos, painel, guia do zero ao mestre e o método para fazer um novo a partir de uma frase. Comece por [vfx-lab/README.md](vfx-lab/README.md).

## Modelos enviados pelo dono (`tools/modelos`)
`converter.py` lê um arquivo do Roblox (`.rbxm`/`.rbxl`), escolhe as peças, acerta tamanho e centro e grava um `.rbxmx` que o Rojo põe em
`ReplicatedStorage.Modelos`. Nenhum script do arquivo entra no jogo: só peças, partículas, feixes e luzes. O módulo `Modelos` entrega a cópia.
Modelo novo precisa de uma linha em `default.project.json`; sem ela, a montagem do jogo para com erro.
As malhas e texturas são carregadas pelo Roblox pelos números do próprio arquivo; as fotos do simulador usam uma forma aproximada (`cascos.json`).

### O feixe do Goku (`VfxKame`)
**Energy Wave** (V) e, no Despertar, **Ultimate Energy Wave** (Z) usam as peças do arquivo do Goku enviado pelo dono (20 feixes e as partículas) e a
animação de `kamehameha.rbxm` (`GolpePack`, feita por `converter_movimento.py <arquivo> <saída> golpes`). A energia junta entre as mãos, sai aos
1,6 s (`CastTime`), cresce na velocidade do golpe, para em parede e apaga. `Firma` = segundos plantado depois de soltar. O dano, o alcance e os
nomes não mudaram. Teste: `python3 tools/run_sim.py <luau> tools/sim_goku.luau`.

### O modelo do Goku (`RoupaModelo`)
Com o Goku equipado, o corpo R6 veste o modelo `R6Goku` enviado pelo dono (`tools/modelos/Goku.rbxmx`, 19 peças soldadas nos membros; refazer com
`converter.py goku <arquivo>`). A roupa, o cabelo e os braços do avatar somem e voltam ao trocar de personagem; o rosto continua sendo o do jogador,
porque o modelo não traz rosto. Para outro personagem: um modelo em `Modelos` com uma pasta por membro, uma linha em `SUITS` e `Modelo = "Nome"` na ficha.

### A água (WaterSystemV5)
O mar usa as três ondas de Gerstner, as cores e as imagens da água do arquivo do dono (`SeaWaves`, `SeaConfig`, `tools/modelos/Agua.rbxmx`; refazer com
`converter.py agua <arquivo>`), dentro do mar que o jogo já tinha: por isso barcos, bichos, nado, tempestade e rastro continuam na mesma água que se vê.
Para ondas maiores ou menores: `SETTINGS` no começo de `SeaWaves`. Ficaram de fora do arquivo o nado, o mergulho, a corrida, o voo, a luz, o barco e os
bichos dele, que brigariam com os do jogo, e o redemoinho. Teste: `tools/sim_waves.luau`.

### As esferas do Naruto e do Gojo
O Rasengan usa a esfera de `RasenganOS.rbxm` e o Azul, o Vermelho e o Vazio Roxo usam as de `gojo.rbxm` (`Orbe*.rbxmx`; refazer com `converter.py esferas`).
Só a aparência mudou: nomes, dano, alcance e tempos são os de antes.

### Sukuna: chute, cleave, desmantelar, fuga e domínio
Refeito com seis arquivos do dono do jogo (`VfxSukuna`, `SukunaPack`, `QuadrosDominio`; modelos `SukunaChute`, `SukunaCleave`, `SukunaFuga` e `SukunaPilar`). Ele luta de mãos vazias.
- **Clique**: dois socos, corte com cada mão, rajada de cortes e, no sexto, o chute giratório (`Sukuna_Spin_kick_OS_.rbxm`), com o calcanhar descendo aos 0,5 s, na hora do dano.
- **Todos os cortes** (clique, Dismantle, Cleave, Cursed Combo, Enhanced Cleave, Cursed Barrage e os do domínio) são só as partículas de `SukunaCleaveVFX.rbxm`, com cor, imagem, brilho e tempos do arquivo; nada é desenhado por cima (`VfxSukuna.slash` = os cortes finos, `VfxSukuna.release` = o estouro). Nas habilidades saem no tamanho do arquivo; no clique e no meio dos combos, menores. As imagens são baixadas antes, porque várias duram menos de 0,1 s.
- **Dismantle (Z)**: o salto de `dismantlejump.rbxm` (que veio sem efeito); da mão sai o estouro do arquivo, os cortes finos correm pela faixa a cada 9 studs e outro estouro fecha no fim.
- **Flame Arrow (V)** e **Infernal Arrow (C desperto)**: a flecha de `bigfugaboi.rbxm`, das mãos até o alvo. A explosão é o **pilar de fogo** de `FlameImpactPillar.rbxm` (`SukunaPilar`), 1,7 vez o que o raio do golpe pediria (`GROW`), por 3 s.
  O arquivo traz duas cortinas iguais no mesmo lugar e centenas de partículas repetidas: aqui vai uma cortina, com menos partículas e menos brilho (cheio, virava um tubo branco). As cúpulas que crescem junto são feitas no código.
- **Domínio de 47 segundos** (`RupturaAltaV` e `Colheita` do Rei das Maldições): um corte por segundo do começo ao fim, recarga de 75 s e 90 s. Outro jogador só fica preso nos 6 primeiros segundos (`Preso`); inimigos, o tempo todo. **Piso de água** (`VfxAgua`): tampa o chão do jogo e reflete o templo conforme a câmera (malha `Reflexo`, `tools/fauna/reflexo_templo.py`), com anéis em volta de quem anda. **Música** (`AudioConfig.Dominio`): toca só para quem está dentro e cala a música do lugar; `Id` espera o número do áudio enviado pelo dono; sem ele, o Studio toca o `Arquivo` (o MP3 do dono copiado para `content/sounds` do Studio, que não vai no repositório) e, se faltar, a `Reserva`, uma música pública da loja. Teste: `tools/sim_sukunadominio.luau`.
- **Roupa**: no lugar das espadas nas costas e dos anéis, o kimono do Sukuna com itens da loja do Roblox (`GameConfig.RoupaLutadores`): robe e mangas 3D "Sukuna Robe" (jjk base) sobre camisa e calça "Sukuna Kimono" (lnfinity Community). `Social/RoupaLoja` traz as peças para `ReplicatedStorage.RoupaLoja` e `RoupaModelo.shop` veste no cliente; ao trocar de lutador a roupa do jogador volta. Teste: `tools/sim_kimono.luau`.
- **Malevolent Domain (V desperto)**: agora é expansão de domínio de verdade (47 segundos), com o santuário do arquivo `Santuario_Malevolente_V2.blend` do dono do jogo (forma e cores do arquivo; 297 mil triângulos viraram 170 mil, `tools/fauna/templo_dono.py`, malha `Templo`, posto pelo `VfxCeifa`) e os 18 quadros de `Frames.rbxm`
  em tela cheia para quem abre e quem fica dentro. Vale também para o poder Rei das Maldições. Com clarões, tremor ou câmera reduzidos nos Ajustes, a tela só escurece uma vez.
- Tempos que mudaram para a animação caber: Dismantle 0,21 → 0,55 s (sem ser interrompido), Cleave 0,3 → 0,45 s, Enhanced Cleave 0,21 → 0,35 s. Dano, alcance e recarga ficaram iguais.
- Refazer: `converter.py sukuna <chute> <cleave> <fuga> <pilar>` e `converter_movimento.py <chute> <saída> sukuna <cleave> <desmantelar>`. Teste: `tools/sim_sukuna.luau`.

### O clique das espadas e os cortes do Zoro
Quem luta de espada usa os golpes de `katanashit2.rbxm` (`KatanaPack`; antes era o `Sword_combo.rbxm`, `EspadaPack`). O Zoro usa os três golpes e os três cortes verdes de `greenslashos.rbxm`
(`ZoroPack`, `VfxZoro`, `CorteZoro1/2/3.rbxmx`; refazer com `converter.py cortes`). Ficaram de fora as malhas de vento (a imagem delas só existe dentro do
plugin em que foram feitas) e a aura em volta do corpo. Teste: `tools/sim_espada.luau`.

### A explosão da Bijudama
Vem de `JaxelosOSExplosion.rbxm`, enviado pelo dono (`ExplosaoRosa.rbxmx`; refazer com `converter.py explosao <arquivo>`). Entram só as três partes da explosão: `Toque`, `Orbe` e `Coluna`.
Ficam de fora a carga, o projétil, o som e os filtros de cor da tela. As cores são as da cena do anime: miolo branco, borda amarelo bem claro e brilho dourado em volta (função `dourada`, no conversor; o nome `ExplosaoRosa` ficou de quando ela era rosa); as pedras continuam da cor delas.
O arquivo não traz script: a ordem, o crescimento e os giros estão nas tabelas `PHASE` e `MOVE` do `VfxExplosaoRosa`. Para ela ficar maior ou menor, `Wide`; para a coluna subir antes ou depois, `Beam`.
Na coluna saem 45% das partículas pedidas pelo arquivo, menos transparentes, e ela tem 60% da altura. Teste: `tools/sim_explosao.luau`.

### Ichigo sem a Bankai (`VfxShikai`)

Kit normal azul, com desenho próprio: Z Getsuga Tensho (lua esculpida em `tools/fauna/rastro.py`), X Zangetsu Combo (animação `skill1` do arquivo do dono, em `ZangetsuPack.ZangetsuGiro`), C Flash Step, V Great Getsuga e F Zangetsu Guard. Riscos, cortes e estilhaços vêm do pacote do dono, pintados de azul. O grito e o Cero existem só na Bankai. A cor de antes do Despertar fica em `PowerConfig` (`CorNormal`) e é lida por `GameConfig.cores`. Teste: `tools/sim_ichigo.luau`; fotos: `PARTES=zangetsu-Z` (ou X, C, V, F).

### Ichigo: Getsuga, Scream, Cero e a cena da Bankai

- **Falas** (`AudioConfig.Falas`): a voz do personagem por cima do som do golpe (`Audio.say`), no volume `VolumeFala`. Todo golpe tem som próprio em `AudioConfig.Jutsus`. Um áudio que ainda está baixando começa assim mesmo e, se não chegar em 0,35 s, toca a reserva. Foram escolhidos pelo nome e pela duração: ouvir no Studio.
- **Áudios do dono** (`getsugatensho`, `ichigoscreamNX`, `ichigocero`): importar os MP3 na conta que publica o jogo e colar cada número no `SoundId` do objeto de mesmo nome em `ReplicatedStorage > SonsDoIchigo`. Os três números já estão no projeto (`default.project.json`); vazio ou bloqueado, toca um som público do Ichigo (`AudioConfig.Jutsus`).
Refeito com três arquivos do dono do jogo: `IchigomovesetNXmesis.rbxm` (golpes e sons), `IchigoAnims.rbxm` (animações) e `Bankai_OS.rbxl` (cena). Saíram os golpes antigos das teclas Z, X e V.
- **Teclas**: Z Getsuga, X Scream, C Flash Step (no Despertar, Flash Assault), V Cero, F Parada longa (no Despertar, Manto lunar). O dano é do servidor e sai na marca do arquivo: 0,98 s, 1,15 s e 1,82 s. O Cero usa o campo `Reto` do `PowerConfig`: em vez de um círculo, uma faixa de 260 studs para a frente.
- **Efeitos**: `VfxArquivo` toca qualquer efeito com os tempos do arquivo (tamanho, giro, transparência, faixas e estouros, guardados em `IchigoDados`), e `VfxIchigo` diz qual em cada golpe. Nada é desenhado por cima. As cópias ficam guardadas 25 s para o golpe seguinte.
- **Segurando a Zangetsu** (só fora do Bankai): parado e em guarda, andar, correr e sacar vêm do `ichigo_stuff.rbxm` do dono do jogo (`ZangetsuPack`, gerado por `converter_movimento.py … zangetsu`), com o punho no lugar exato do arquivo. Liga em `AnimationConfig.Estilos`. De lado e de costas, os pés são os de todos e o braço da espada é o dele. Teste: `sim_zangetsu.luau`; fotos: `PARTES=luta-Umbral-zangetsu`.
- **Bankai (Ctrl)**: `CenaBankai` toca os 9,92 s do arquivo: corpo (`BankaiPack`, 60 quadros por segundo), câmera, efeitos e a troca da espada selada pela da Bankai aos 3,43 s. Nenhum título na tela. O corpo fica parado e protegido, e os inimigos de perto somem só na tela de quem despertou. O Despertar dele dura 60 s. O arquivo da cena não tem som: os que tocam são os do jogo.
- **Espadas na mão**: a selada no normal e a da Bankai no Despertar (`Espada.Skins`).
- **Roupa**: itens 3D da loja do Roblox (`GameConfig.RoupaLutadores.Umbral`). No normal, uniforme de shinigami; na Bankai, o casaco preto rasgado "Ichigo Bankai Cloak" (Debi Anime), que entra junto com a espada. Cabelo "Ichigo Hair" (Face Emporium) nas duas. Quem escolheu cabelo ou camisa na página APARÊNCIA fica com o dele.
- Refazer: `converter.py ichigo <golpes> <animações> <cena>` e os modos `ichigo` e `bankai` de `converter_movimento.py`. Testes: `tools/sim_ichigo.luau` e `tools/sim_bankai_roupa.luau`.

### Efeitos do pacote nos ataques

Os ataques de Naruto, Sasuke, Ichigo, Zoro, Luffy (sem o despertar), Shinra, Benimaru, Goku, Tanjiro, Gojo, Sukuna, Sung Jinwoo, Kakashi, Shisui e Ituchi usam 24 efeitos do `VFXPack.rbxl` do dono do jogo
(`tools/modelos/Golpes.rbxmx`; refazer com `converter.py golpes <arquivo>`). A tabela `PLANO`, no `VfxGolpes`, diz qual efeito aparece em cada golpe: `voa` (junto do que anda), `bate` (em cada acerto) e `fim`.
Para trocar um efeito, basta mudar o nome, o tamanho (em raios do golpe) ou a cor na tabela. A **Bola de Fogo** do Sasuke é o efeito 77 voando e o 11 com o 67 na explosão.
No Gojo, o Azul, o Vermelho e o Vazio Roxo chamam o pacote de dentro da própria cena (`VfxInfinito` e `VfxVazio`, opção `pack`); as esferas continuam as do `gojo.rbxm` e o domínio não mudou.
Ficam de fora o Gear 5, o Madara, os lutadores de nome próprio e os golpes que já têm efeito próprio (Chidori, Kirin, Susanoo, Rasengan, Bijudama, Kamehameha).
É só desenho: o dano continua no servidor. No máximo 16 desses efeitos ao mesmo tempo. Teste: `python3 tools/run_sim.py <luau> tools/sim_golpes.luau`.

![Efeitos do pacote nos ataques](preview/golpes_pacote.png)

### Personalizar o personagem (`AparenciaConfig`)
Tela inicial > PERSONALIZAR > **APARÊNCIA**: cabelo, barba, cor do cabelo, olhos, boca, nariz, camisa, calça, capa, cor da pele, raça (orelhas e chifres) e gola,
com as peças de `Character_Customization.rbxl` (`Aparencia.rbxmx`; refazer com `converter.py aparencia <arquivo>`). É de graça e só muda o visual.
- **Servidor**: `AparenciaService` confere cada pedido, `DataManager` guarda junto com o resto do progresso e `Aparencia` veste o corpo R6: todos veem.
- **0 = o que é do avatar**. O que sai do corpo fica guardado e volta igual. Durante um modo do Naruto a escolha fica travada.
- **Com os lutadores**: cabelo, camisa e calça escolhidos valem mais que a roupa simples do lutador. O modelo do Goku cobre tudo.
- **Cabelos**: os 4 do arquivo e mais 57 da loja do Roblox, nenhum com bandana. `Catalogo` pede cada um ao Roblox uma vez por servidor; se ele não vier, fica
  o do avatar e o jogador é avisado. Em "Natural" vale a cor da loja; com uma cor escolhida, `Catalogo.paint` tira a imagem e pinta o cabelo inteiro.
- **Camisas e calças**: as 4 camisas e 2 calças 3D do arquivo e mais 68 camisas e 51 calças da loja (Naruto, Sasuke, Akatsuki, Kakashi, Minato, Goku, quimonos...). As da loja são a
  roupa comum do Roblox (`Shirt` e `Pants`), uma só de cada por corpo: a do avatar fica guardada e volta.
- **Extras**: capas, mantos, leque, cabaça e espadas nas costas (36), máscaras e vendas (31), bandanas, chapéus e chifres (32) e, na aba CAMISA, cachecóis e colares (14), todos
  acessórios da loja. Cada um tira só o do mesmo tipo do avatar. A capa some nos modos do Naruto, e o chapéu no Modo Rikudou, até o modo acabar; a máscara some enquanto um olhar está aceso.
- **Rosto em partes**: 60 olhos, 34 bocas, 12 sobrancelhas e 10 narizes, cada um escolhido sozinho. 12 olhos, 22 bocas e as sobrancelhas são desenhos
  próprios (`tools/fauna/rosto.py`, espécie `Rosto` em `SeaMeshes`): malhas lisas, coladas na cabeça, sem relevo. Os outros são imagens. A sobrancelha segue a cor do cabelo e o olho desenhado tem cor própria.
- **Junto com o olhar que acende** (`OlharTempestade`, Modo Sábio): o olho desenhado usa o mesmo contorno e a mesma íris. Só o olho troca; a boca e a sobrancelha do
  jogador ficam, e o desenho do olhar entra sem as dele.
- **Olhos vivos**: `Palpebra` põe a piscada, também lisa (o olho achata e vira um traço), e `PiscaClient` pisca, aperta quando apanha e fecha quando cai. Olho desenhado traz a dele pronta; imagem de
  olhos diz em `Lids` onde eles ficam. O rosto que já vem no avatar ("Meu") não pisca: o jogo não sabe onde estão os olhos dele.
- **Sem malhas liberadas** (*Game Settings > Security > Allow Mesh / Image APIs*) os olhos desenhados viram uma imagem, e as bocas novas e a sobrancelha não aparecem.
- **Opção nova** entra no fim da lista (o que está salvo é a posição). Cabelo da loja: o número em `Items`. Desenho: um `@style` em `rosto.py` e o nome em
  `Meshes`. Imagem: o número em `Icons` (muda a posição dos `Meshes`) e os olhos em `Lids`.
- **Peça nova**: o modelo na pasta do tipo em `Modelos.Aparencia`, medido a partir do membro, e o nome e a imagem em `AparenciaConfig`.
- Ficaram de fora do arquivo: o salvamento, os três personagens, os nomes e o sorteio de classe e raça com atributos (o jogo já tem os seus), a raça anão
  e um nariz cuja imagem o Roblox bloqueou.
Teste: `tools/sim_aparencia.luau`, `tools/sim_rosto.luau` e a parte da página em `tools/sim_lobby.luau`.

## Animações R6

O **jogador** agora é R6 (o arquivo do jogo já vem com `StarterPlayer.GameSettingsAvatar = R6`). Inimigos e moradores continuam R15.
Se o personagem aparecer em R15, no Studio: *Home > Game Settings > Avatar > R6*. O jogo avisa isso no Output.

- **41 clipes** (nado, boiar e mergulho vêm do pacote de natação do dono; os outros são originais), desenhados no Blender (`tools/anim`): parado com dois gestos raros, guarda de luta, caminhada, corrida ninja,
  arrancada, freada, laterais, de costas, pulo, subida, alto, queda, mergulho, pouso leve e forte, cambalhota, quatro esquivas, bloqueio
  (entra, segura, treme, solta), defesa perfeita, três reações de dano, quatro golpes, nado, escada, sentado e montado.
- **Estados** no `AnimationStateMachine`; camadas de golpe, esquiva e habilidade pelo `HeroMoves`; tudo escrito nas juntas uma vez por
  quadro, em `Motor6D.Transform`, pelo `R6AnimationController`. C0 e C1 nunca mudam.
- **O corpo responde**: deita na curva, pesa ao arrancar e frear, a cabeça olha para onde vira, respira. O pé apoiado acompanha o chão.
- **Poses antigas valem no R6**: combos, sinais, habilidades, ultimates, espada e derrota são convertidos para as seis peças. Mãos e pés
  invisíveis nas pontas seguram a espada, os rastros e os dedos dos sinais.
- **Vários jogadores**: cada computador anima todos a partir do que o Roblox já replica. Nada vai pela rede a cada quadro.
- **Animação padrão**: o script `Animate` é só desligado. `AnimationConfig.Ativo = false` volta para ela.
- **Modo de combate**: `R6AnimationController.combat(modelo, segundos)` liga a guarda (0 desliga). Bater, apanhar e bloquear já ligam.
- **Publicar**: `ServerStorage/AnimacoesR6` tem os clipes como `KeyframeSequence`. O jogo não usa; servem para salvar no Roblox com a conta
  dona do jogo e receber IDs de verdade. Nenhum ID foi inventado e nada foi publicado.
- **Fazer ou mudar animações**: skill `animacao-r6-blender` (`.claude/skills`), ou `tools/anim/AnimacoesR6.blend` para olhar no Blender.
- Teste: `tools/sim_animacao.luau`. Fotos: `python tools/anim/r6.py foto saida.png Run` ou `CENA=combate PARTES=poses-Animacao`.

## Pacote de movimento (a animação atual do jogador)

O pacote "35+ General Movement Animations" enviado pelo dono (33 animações R6, sem scripts dentro) é a animação do jogador. Não precisa publicar nada nem de
AnimationId: os quadros estão em `MovimentoPack`. Neste pacote braços e pernas saem do lugar da junta, então cada quadro guarda a posição e o giro das seis
peças; a pose montada no jogo difere menos de 0,01 stud da do arquivo.

| No jogo | No pacote |
| --- | --- |
| Parado | a pose em pé em que o Walk Stop termina (o pacote não traz um parado próprio); a respiração é do jogo |
| Em guarda, depois de lutar | Crouch Idle |
| Andar devagar (até 8 studs/s) | Walk2 |
| Velocidade normal (16) | Run4 |
| Corrida (Shift) | Run3 |
| De lado | Walk Left, Walk Right |
| Parar | Walk Stop |
| Pulo, escalar | Jump, Climb |
| Pouso leve | Land1 e Land3, alternados |
| Pouso forte | Land2 parado; Land Roll Left/Right, alternados, em movimento |
| Esquivas | agora são as do sistema de dash (`DashPack`); as deste pacote voltam com `AnimationConfig.DashPack = false` |

- **O pacote não tem**: andar de costas, arrancada, freada da corrida, queda, pulo no ar, bloqueio, dano, golpes, nado e sentar.
  Nesses o jogo usa as poses anteriores.
- **Guardadas no `MovimentoPack` para trocar em `AnimationConfig.Troca`**: Walk1, Run1 e Run2.
- **Fora do jogo, porque não existe o movimento**: Crouch Walk, saltar obstáculo (2), mergulho no chão (3) e DashSwing. RightDash3 é igual a RightDash1.
- **Voltar como era**: `AnimationConfig.MovimentoPack = false`.
- **Gerar de novo**: `python -I tools/anim/converter_movimento.py pacote.rbxm src/ReplicatedStorage/Modules/AnimationSystem/MovimentoPack.luau`.

## Pacote de animações R6 (anterior)

- Continua guardado; hoje só o gesto de apontar é dele. As animações do pacote R6 do dono (`R6_PACK_v2.rbxm`) entravam em parado, olhar em volta, andar, correr, andar de costas, parar, pular e cair. Não precisa publicar
  nada nem de AnimationId: os quadros estão em `AnimationDefinitions` (nomes `Pack...`).
- **Ligar e desligar**: `AnimationConfig.Pacote`. `AnimationConfig.Troca` diz qual animação toca em cada estado; apagar uma linha devolve a antiga, que continua no jogo.
- **Ajustes feitos**: na passada, o pé fica preso ao chão no apoio, no passo da velocidade do jogo. `Config.EstiloBracos` leva os braços para trás nos personagens rápidos.
  Os pulos alternam a perna (`Config.Espelha`).
- **Gesto**: escreva `/apontar` (ou `/point`) no chat. O servidor confere e todos veem.
- **Trocar o pacote**: `tools/anim/converter_pacote.py` e depois `tools/anim/r6.py exportar`.

## Personagens novos, Gear 5, guardião de ossos e pack de sons

- **Nomes**: os 12 personagens e os 120 ataques têm exatamente os nomes do arquivo do dono (`PowerConfig.Expansao`).
- **Desenho dos golpes** (`LutasMarcas`): cada personagem tem um tema próprio deste jogo (cata-ventos, agulhas de tempestade, eclipse e penas, leque de lâminas,
  molas e bolhas, rastro de sol, forja, constelação, rio, lentes, ar rachado e sombra). Dano, alcance e tempos continuam na ficha.
- **Chão de borracha** (`R6AnimationController`): no Gear 5 o piso afunda numa cova redonda de 30 studs, sobe e se acalma; o pulo sai mais alto. Só o desenho mexe, a
  colisão fica no lugar. Usa malha editável; onde ela não é permitida, monta a mesma cova com peças. Ajustes: `RUBBER` (raio), `DEEP` (força) e `WAVE` (duração).
- **Cena do Gear 5** (`CenaGear5`, 8,4 s, sem texto na tela): o coração bate, a nuvem engole o corpo, estoura com a skin nova, ele sobe numa nuvem, desce num raio e estica o braço para o céu. Cena original deste jogo.
- **Forma imperfeita do Vigia** (`GuardiaoOsso`, malha `SeaMeshes/Imperfeito`, feita por `tools/fauna/imperfeito.py`): meio corpo de ossos roxos acesos, crânio de chifres com olhos amarelos, costelas atrás de quem chama, braço direito já com carne protegendo a frente e esquerdo só de osso. Oito peças, 54 539 triângulos. Aparece na chegada do Vigia da Tempestade, antes do gigante: sobe do chão, abre os braços, fecha a guarda e grita. Só desenho, sem dano nem colisão. O Vigia de Marfim, abaixo, virou a reserva de aparelhos que não montam malhas.
- **Vigia de Marfim** (`GuardiaoOsso`): guardião original feito só de ossos, marfim com luz lilás, na especial C do Despertar de `ArcoVoltaico`. Cada osso é uma peça com
  nome e grupo: para continuar o modelo, acrescente linhas `rod(...)` ou `knob(...)` em `bones()`.
- **Poderes fora do jogo**: `InfinitoCeleste`, `CeifaLunar` e `RegenteCrepusculo` ficam em `GameConfig.Retired`. Quem os tinha salvo continua com o resto. O código não foi
  apagado: para voltar, tire o Id de `RETIRED`. Os testes deles ligam os três de novo só no simulador (`-- COM PODERES APOSENTADOS`).
- **Pack de SFX** (`AudioConfig`): 30 e poucos sons do pack do dono, todos públicos e de ProSoundEffects, APMOfficial ou Roblox, ligados pelo número. `Alt` sorteia variações e
  `From` pula o silêncio do começo.
- **Teste**: `tools/sim_gear5.luau`.

## Segurar o golpe: um efeito para cada personagem

- `SegurarPoder` (cliente): pose e desenho de quem segura, presos na mão do corpo R6 (a posição vem das juntas, `LutaKit.limb`). `BY_MARK` diz o estilo de cada personagem e `BY_ID` os golpes com estilo só deles. Quem não tem estilo continua com a esfera antiga do `CargaClient`.
- Azul do Gojo (`Arrasta` na ficha): enquanto é segurado, a esfera vai com a pessoa, puxa quem está perto, dá dano pequeno e arranca árvores, pedras e enfeites. Tudo é decidido no servidor (`Carga` -> `Elementos.drag` -> `Crateras.sweep`); as medidas estão em `CargaConfig.Drag`. Desistir depois de arrastar gasta a recarga. Casas, lojas e chão ficam de pé, e o cenário volta sozinho depois de `Cratera.Life` + `Cratera.Close`.
- `Arrasa` na ficha: o golpe também arranca o cenário quando acerta (azul, vermelho e roxo do Gojo).
- `Segura` na ficha: deixa um avanço ser segurado (a mão de raios do Sasuke).
- Sasuke e Gojo (`Bare`) não vestem roupa (aparece o avatar do jogador) e voltaram ao desenho original da ficha (`LutasMarcas.ORIGINAL`), com reforços em `EXTRA` e cenas próprias em `SPECIAL`.
- Som `RaioPassaro`: canto agudo dos raios, feito com sons públicos do Roblox. Há uma versão própria em `sons/RaioPassaro.ogg`; para usá-la, envie o arquivo ao Roblox e ponha o id em `AudioConfig.Proprios.RaioPassaro`.
- Teste: `tools/sim_segurar.luau`. Fotos: `CENA=combate PARTES=segurar-<Id>`.

## Cenas grandes, corpo de borracha e postura ninja

**Kirin** (`VfxFera`, tecla V do ArcoVoltaico no Despertar): cena de 20 segundos. O céu do próprio jogo fecha (objeto `Clouds`, por `Scenery.hold`), os raios acendem
por dentro das nuvens, elas se abrem em roda e por esse buraco desce o Kirin: dá a volta no céu, para no alto, mergulha e vira uma explosão de energia. Um golpe só, no
fim (`Cena` na ficha: `After` = quanto a pessoa fica presa depois, `Evade` = não apanha durante a cena, `Rivals` = outro jogador só é preso nos últimos segundos). Os
momentos da cena ficam em `VfxFera.Marks`. O modelo é original, um qilin, feito em `tools/fauna/fera.py`:
o corpo são fios de raio trançados em volta de um miolo azul-escuro, e 13 vezes por segundo cada gomo troca de desenho (gira de 60 em 60 graus), para estalar como raio.

**Sons do Sasuke** (`AudioConfig.Jutsus`): um som diferente para cada jutsu, todos públicos na loja do Roblox e com um som de reserva se o arquivo não carregar.
Para trocar um, mude só o número. Foram conferidos o número, o nome e o acesso; ouvir e acertar volume é no Studio.

**Sasuke novo** (`ArcoArtes`: desenho, poses e luta):
- **Chidori (Z)**: junta os raios e corre com eles por até 4 s, para onde a pessoa guiar; o golpe estoura no primeiro alvo ou parede que tocar (`Corre` na ficha; quem
  decide é o servidor, em `Elementos`). O som contínuo é `AudioConfig.Loops.Chidori` (id 4669616835, público na loja do Roblox); se não carregar, toca o som de raio do jogo.
- **Clique**: espada reta de saque (`Saque = true`), com bainha nas costas; só vai para a mão enquanto corta e volta depois de 2,4 s.
- **C** corrente pelo chão · **V** passo sombrio com cortes atrasados · **F** contra-golpe em roda · Despertar **Z** lança que sai da palma · **F** gaiola de raios.
- `Espada.build` agora aceita o corpo R6 (a mão é a ponta do braço): antes a espada do clique não aparecia em jogadores R6.

**Bola de fogo** (tecla X do ArcoVoltaico): quatro sinais de mão com dedos (`HeroPose.fireSeals`), o ar entrando e o sopro. A preparação passou de 0,3 s para 0,85 s.

**Vazio roxo e domínio** (teclas C e V do Paralaxe no Despertar): o C usa a cena de `VfxVazio` e apaga o cenário no caminho (preparação 2 s, recarga 16 s).
O V abre uma cúpula de 5 s (`Dominio` na ficha): quem está dentro fica preso e leva um pulso a cada 0,6 s. Cai antes se o dono morrer ou sair.

**Corpo de borracha** (`Borracha`, MolaRubra): braço, mão e pé esticam até onde o golpe acerta. O braço é um tubo liso, de uma cor só, com o punho fechado na
ponta; quando a mão cresce ele engrossa aos poucos (peça `Funil`). O cabelo do Despertar foi separado em mechas que balançam (`Borracha.sway`). Só desenho: o alcance e o dano continuam os do servidor.

**Golpes do Gear 5** (`VfxNika`; desenho próprio, dano sempre no servidor). Z Catavento: soco girado e, depois, um pé gigante cai da nuvem. X Tempestade de Punhos: 8 socos de dentro de um anel de nuvem. C Estilingue: agarra longe e se atira. V Trovão Gigante: sobe na nuvem, pega um raio e desce o punho gigante. F Corpo de Nuvem: defesa; ao quebrar, os braços varrem em volta. O clique também muda.

**Nuvem e cabelo com física** (`NuvemGear5`): corrente de 14 elos por integração de Verlet, em passo fixo de 1/60 s, que fica para trás na corrida, sobe na queda, não entra no tronco nem no chão e vai junto no teleporte; 10 mechas presas à cabeça balançam com mola. Testes: `tools/sim_nika.luau`.
V e a descida do Z (`Queda` na ficha) seguem com o dano calculado no servidor, que cancela tudo se o dono morrer ou trocar de poder. As malhas novas saem de `tools/fauna/nika.py` e as de borracha de `tools/fauna/borracha.py`.

**Roupas da loja nos lutadores de anime** (`GameConfig.RoupaLutadores`): Zoro, Luffy, Shinra, Benimaru, Tanjiro e Sung Jinwoo não usam mais a roupa feita à
mão neste projeto. Vestem itens 3D da loja do Roblox (cabelo, peito ou casaco e mangas) sobre camisa e calça comuns; para trocar uma peça basta mudar o número.
O servidor pede as peças uma por vez (`Social/RoupaLoja`, `GAP`) e repete as que falharem. No Gear 5 o Luffy troca para os itens da loja com
`Forma = "Desperto"` e no fim volta ao casaco vermelho. O desenho antigo (`RoupaVento`) continua no projeto, sem uso. Teste: `tools/sim_roupas_loja.luau`; o encaixe das malhas só se vê no Roblox.

**Ichigo: clique e ataque da Bankai** (`Umbral`): o clique usa os cortes vermelhos e pretos do Crimson String (`VfxRubro`, animação `RubroPack`, peças `CortesRubros.rbxmx`), nas duas formas. As marcas no inimigo só aparecem quando o servidor diz que acertou.
Na Bankai, a tecla **G** (`GameConfig.GetsugaFinal`) toca a cena do osichigo (14 s, `CenaIchigoFinal`, sem texto) e termina num corte que atravessa tudo na frente. O arquivo não traz efeito nem som: a energia e a onda são as do outro arquivo dele.
Pede pelo menos 14 s de Bankai restando e recarrega em 45 s. Os inimigos comuns na frente ficam presos até o corte; os jogadores podem desviar. Para gerar de novo: `converter_movimento.py` (modos `crimson` e `osichigo`) e `pecas.py` (`crimson` e `ichigo`). Teste: `tools/sim_ichigofinal.luau`.

**Sukuna: Dismantle Duplo** (tecla **G**, `GameConfig.CorteDuplo`, nas duas formas): os dois cortes de `sukuna_sigma_slash.blend`, no tempo do arquivo. Aos 0,53 s um corte desce e corre 62 studs para a frente; aos 1,83 s ele gira e abre um leque de 34 studs. O dano é do servidor (`ArtesGuerra`, tipo `Cuts`) e quem fica no meio dos dois pode sair antes do segundo.
O arquivo só traz o corpo: os cortes na tela são os do `SukunaCleaveVFX` que o Sukuna já usa. Conversor: `tools/anim/converter_blend.py`. Teste: `tools/sim_sukunaduplo.luau`.

**Tanjiro: cena do Despertar** (`Estuario`): `CenaTanjiro` toca a cena do arquivo do dono do jogo (3,85 s, sem texto): olhos fechados no escuro, os olhos abrem com a marca na testa, a aura sobe e sai o corte de fogo. O rosto com a marca fica até o Despertar acabar (60 s).
As peças são de `tools/modelos/pecas.py tanjiro` (`Tanjiro.rbxmx` e `TanjiroDados`) e o corpo, de `converter_movimento.py` (modo `tanjiro`). O plugin de efeitos que vem no arquivo não entra: as filas de desenhos do corte são tocadas aqui. O arquivo não tem som: os sons são públicos. Teste: `tools/sim_tanjiro.luau`.

**Guts** (`Berserque`): o espadão, a pancada do supremo e a cena do Despertar vêm dos arquivos do dono do jogo (Dragonslayer, GutsSlam e guts place), sem os scripts deles.
`tools/modelos/converter.py guts` gera os modelos `Guts*.rbxmx` e o `GutsDados`; `tools/anim/converter_movimento.py` (modos `guts`, `guts-cena` e `katana`) gera `GutsPack`, `GutsCenaPack` e os cortes `Pesado1` e `Pesado3`.
O V é o golpe do arquivo nos segundos dele; Z, X, C e F são deste jogo e usam as mesmas peças (`VfxGuts`). Dano, alcance e a fúria são do servidor (`Elementos` forma `Coreo`, `Combat/Bencao`).
A cena (`CenaGuts`, 6,25 s, sem título) usa a câmera e o capacete do arquivo; o capacete fica até o Despertar acabar (60 s). O que as cenas de arquivo têm em comum está em `CenaArquivo`,
e quanto cada uma dura no servidor está em `GameConfig.Awakening.Cenas`. Os arquivos vieram sem som: os sons são públicos (`AudioConfig.Jutsus`, `Guts*`). Teste: `tools/sim_guts.luau`.

**Aizen** (`Hipnose`): lutador novo. A cena do Despertar (`CenaAizen`, 7,45 s, sem título nem fala) é a do arquivo do dono do jogo, sem os scripts, a roupa e o boneco dele.
`tools/anim/converter_movimento.py` (modo `aizen`) gera `AizenCenaPack` (o corpo) e `tools/modelos/pecas.py aizen` gera `tools/modelos/Aizen.rbxmx` (luz, folhas, estrelas, cacos, Hogyoku) e `AizenDados` (câmera e óculos).
A roupa é da loja (`GameConfig.RoupaLutadores.Hipnose`): de óculos antes; na cena ele tira os óculos, eles somem, e no escuro (`Awakening.AizenSwap`) entra a roupa branca, até o Despertar acabar (60 s).
As pedras da cena são deste jogo: no arquivo são uniões, que não dá para extrair. Os cinco golpes têm desenho próprio (`VfxAizen`) e dano no servidor (forma `Coreo`). Sons públicos (`Aizen*`). Teste: `tools/sim_aizen.luau`.

**Toji** (`Algoz`): por enquanto só o personagem e a roupa da loja, sem habilidades (`SemGolpes` em `PowerConfig.Expansao`).
O clique é a luta comum; os botões de golpe e o Despertar ficam escondidos e o servidor recusa. Para ligar: preencher `Abilities`, `Awake`, `Texts` e `Base` e apagar
o `SemGolpes`. Teste: `tools/sim_novos.luau`.

**Saber** (`Cavaleira`): golpes, efeitos, animações e a Excalibur vêm dos arquivos day1 a day4 do dono do jogo (LightAxes, FlameGrant, GoldenVow, Dragonwound, LightThrust),
com as cores e texturas de lá. `tools/modelos/pecas.py` tira as peças para `tools/modelos/Saber.rbxmx`; `VfxPecas` cria, segue e apaga essas peças; `VfxSaber` monta cada golpe.
Os scripts dos arquivos não entram. O caminho e as batidas de cada golpe estão em `PowerConfig` (`Passos`, `Batidas`; conta em `Coreo`), e o dano sai do servidor (`Elementos`, forma `Coreo`).
As bênçãos (Chama da Força, Voto Dourado) são do servidor (`Combat/Bencao`). Os sons dos arquivos são privados: no lugar há sons públicos (`AudioConfig.Jutsus`, `Saber*`). Teste: `tools/sim_saber.luau`.

**Clique de espada**: quem luta de espada sem animação própria usa o `katanashit2.rbxm` (`AnimationSystem/KatanaPack`, gerado por `tools/anim/converter_movimento.py … katana`), um pedaço
do arquivo por golpe da sequência. Os cortes de antes (`EspadaPack`) continuam no projeto; para voltar, trocar os nomes em `Espada.Clips`.

**Shinra (RastroSolar): dois Despertares** (golpes em `VfxRastro`, malhas de `tools/fauna/rastro.py`). Kit normal de fogo laranja; o 1º Despertar troca para as
chamas azuis (`CenaBansho.azul`, 2,1 s); com a barra cheia de novo, a mesma tecla faz o 2º, Shinra Banshoman (`CenaBansho.play`, 17,6 s, sem texto na tela; a ordem está no fim desta seção), que troca os
golpes por `PowerConfig.BanshoKits.RastroSolar` e veste os itens da loja listados com `Forma = "Desperto"` em `GameConfig.RoupaLutadores`. O servidor decide a troca
(atributos `Banshoman` e `BanshomanAt`). As quatro fitas têm física própria (`FitasBansho`: vento, peso, corpo e chão). A boca que mexe é `RostoBansho`: quatro desenhos em cima do
rosto da loja; com voz ela segue o volume do som, sem voz segue o tempo da fala. **Falta o áudio da voz**: ponha o Id no Sound `SoundService.SonsDoShinra.VozTransformacao`.
Teste: `tools/sim_shinra.luau`. Fotos: `CENA=combate PARTES=shinra-base` (ou `alta`, `bansho`, `azul`, `cena`, `fitas`).

**Ordem da cena do 2º Despertar:** a mãe e o Sho dão as mãos para ele → coluna dourada → tinta e tela dividida com o rosto dos três modelos → as três almas giram (ressonância) → a esfera de três cores
tomba, cresce e racha → ele nasce de dentro, já com a roupa da loja (9,8 s) → fala, com o sorriso aceso entre um corte e outro → a câmera sobe pelo corpo → ele cai de pé. Arquivos: `AtoresBansho` (o Sho, com itens da loja,
e a mãe), `MaeBansho` (as malhas dela), `TelaBansho` (tela dividida, sorriso e tinta; os três rostos são modelos em `ViewportFrame`), `OvoBansho` (almas, esfera, arcos e fumaça) e `CeuBansho` (os céus). Quem desliga a câmera de cinema vê
a cena sem a tela dividida e sem os céus. **Jogo publicado:** ligue *Security > Allow Mesh / Image APIs* e *Avatar > R6* nas configurações da experiência; `AvisoDono` avisa só o dono quando falta uma delas.

**Vigia da Tempestade** (`VigiaAlado`, malhas de `tools/fauna/vigia.py`; tecla C, Spectral Warrior, do ArcoVoltaico no Despertar): o guardião de corpo inteiro,
esculpido pela folha de referência do dono do jogo: dois braços, rosto pela imagem do dono (testa lisa com a pedra de cinco lados, sobrancelha pesada em V, chaminhas na testa, focinho em quina, três furos em pé de cada lado e um no queixo, `rosto` em `vigia.py`), sem dentes,
e olhos pretos bravos, cabelo em labaredas, quimono com faixa e saia de pregas, ombreiras, duas asas de demônio, duas katanas de energia com guarda em estrela calça fofa presa no joelho, barra em sino e sapatos de bico virado. O corpo
inteiro é energia acesa (material Neon, os olhos são pretos com uma brasa alaranjada no meio): roxo claro, dobras escuras e quinas claras e nuvens roxas pintadas na malha
(`acesa` em `vigia.py`), pele lisa de energia, asas quase brancas com escamas de beira roxa (imagem `Escama` do `SkinTexture`) e um halo de luz em volta das asas e do corpo. Tem **45 metros**, pernas compridas (`PERNA` em `vigia.py`) e a cabeça em 86% da escultura (`HEAD` em `VigiaAlado`).

- **Tempo**: fica em campo 2 min 30 (`GameConfig.Vigia.Time`). O Despertar deste poder também dura 2 min 30 (`Awakening.Long`). O primeiro C de cada Despertar chama o
  gigante e acerta o relógio do Despertar para os dois acabarem juntos. Quem cai e chama de novo fica só com o tempo que restava.
- **Olhar da Tempestade** (tecla Y, `GameConfig.OlharTempestade`, módulos `OlharCena` e `OlharTempestade`): habilidade separada, usada **antes** do gigante. Sem ela a tecla C avisa e não
  gasta nada. Funciona por **fases** (`GameConfig.OlharFases`): cada toque no Y acende mais uma gota em volta da pupila (1, 2 e 3, com 4%, 8% e 11% a mais de dano; 1,5 s entre um toque
  e outro, sem prender o jogador). O **quarto toque** desperta a estrela (15% a mais) e é ela que libera o guardião imperfeito (G) e o gigante (C). O quinto apaga tudo.
  A cena da estrela dura 8,8 s: olhos fechados, as mãos no rosto com fumaça preta e vermelha, o corpo se torce, a fumaça estoura em duas asas, os traços de dois olhos se desenham dos
  lados da tela, eles abrem com três gotas que disparam e se fundem na estrela (três elipses cruzadas, vermelhas no fundo preto, com anel e pupila), e a câmera corre para o rosto com o
  sangue descendo. O sangue pinga do queixo e mancha o chão (até 12 manchas; somem em 14 s). Os olhos ficam acesos no rosto para todos verem, girando em arrancos que vão freando, e apagam
  ao cair ou ao trocar de poder. O servidor decide (atributos `Gotas` e `Olho`) e protege quem usa durante a cena. O que é pintado na tela só quem usou vê; a opção de câmera calma pula essa parte.
- O Despertar não pinta mais uma moldura colorida (azul, no ArcoVoltaico) em volta da tela.
- **Guardião Imperfeito** (tecla G, `GameConfig.Imperfeito`, módulos `ImperfeitoCampo` no servidor e `ImperfeitoCliente` no desenho): a forma que vem **antes** da tecla C, separada dela.
  Precisa só dos olhos acesos, não do Despertar. As costelas fecham em volta e os braços batem em quem está perto; ele acompanha o dono por 25 s, segura metade do dano recebido e o clique
  vira o soco dele (um braço de cada vez, 30 studs). Some no tempo, ao apagar os olhos, ao cair ou quando o gigante inteiro chega. Recarga 34 s.
- **Movimento dos guardiões da tecla G** (`GuardiaoAnima`, usado pelo `GuardiaoOsso`): cada junta segue seu alvo por uma mola, com atraso do tronco até a ponta dos dedos, e um golpe sai de onde o anterior parou. Cada guardião tem movimento próprio:
  - **Ossos** (`wild`): fera curvada e ofegante, cabeça que se torce, anda se puxando pelas mãos. Sequência: rasgo de cima, garra de baixo, martelo com as duas mãos, agarrar e morder. Chega saindo do chão pelas mãos e urra.
  - **Armadura** (`proud`), no jeito do vídeo mandado pelo dono: guarda firme, escudo alto na frente e braço do fogo caído atrás; andando, os braços ficam **parados na guarda** (no esqueleto também) e ele **nunca pula**. Tem a tinta e o brilho do gigante perfeito. Nos golpes o escudo se desfaz e nascem armas de fogo negro: flecha, giro com a espada, três flechas com o arco deitado e corte de cima que abre o chão (`Clip.tool` diz a arma e quando a flecha sai). Um golpe por segundo, batida em 0,5 s, alcance 50; o dano por segundo é o mesmo de antes.
  - **Pisada do perfeito** (`VigiaArtes.tread`): cada passo afunda, racha e queima o chão (fogo roxo por uns 3 s, marca por uns 6 s) e treme a tela do dono sempre e a dos outros até 700 studs.
  - As poses saem de `tools/fauna/poses_armadura.py` (diz onde a mão e a arma devem estar e calcula as juntas). Arco, espada, flecha e antebraço esquerdo são feitos em `armadura.py`.
  - As mãos têm pulso, dedos e pontas separados nas duas malhas (Imperfeito 66 840 triângulos, Armadura 87 220 com as armas). Rastro na garra, na palma e no escudo só durante a batida. Vídeo: `tools/preview/guardiao_video.py <luau> <node_modules> saida.mp4 ossos|armadura`.
- **Guardião de Armadura** (segundo toque da tecla G, `GameConfig.ImperfeitoArmadura`): a forma **do meio**, entre os ossos e o Vigia inteiro. Com os ossos em campo há 2,5 s, a tecla volta a valer e veste a armadura: 30 s, 35% do dano
  recebido, chegada em círculo de 30 studs, clique alternando a palma do fogo negro e a batida do escudo (alcance 38). A recarga inteira começa aí; sair só com os ossos cobra o que falta da recarga deles. Atributo `ImperfeitoFase` (1 = ossos, 2 = armadura).
  O modelo é do dono do jogo (`tools/fauna/fontes/SuzanoArmadura.blend`); `tools/fauna/armadura.py` reduz, junta as armas e o antebraço esquerdo (87 220 triângulos ao todo), pinta e separa em quinze peças. A câmera de quem usa abre e sobe para ver por cima dos ombros. Sem a malha (Mesh API desligada), aparecem os ossos no lugar.
  Teste: `tools/sim_imperfeito.luau`.
- **Chegada** (`GameConfig.Vigia.Arrive`, 5,6 s, só na primeira vez de cada Despertar; módulo `VigiaChegada`): a energia sai do chão, costelas fecham em volta, o mundo fica escuro e
  violeta e o gigante se forma como um vulto de luz roxa (`Highlight`), o rosto aparece de perto, as asas abrem, as cores voltam e as espadas acendem para o primeiro corte. Quem chamou
  não leva dano durante a cena.
- **Katanas nas asas**: guardadas, as duas ficam presas na beira de cada asa, com o cabo perto da ponta. Na tecla 7 as mãos sobem até os cabos, puxam as duas e descem em guarda; na tecla 7 de
  novo elas voltam para as asas. Nos golpes que precisam de lâmina, elas voam da asa para a mão e depois voltam.
- **Parado**: pernas bem abertas, joelhos dobrados, tronco quase reto e o peso passando de uma perna para a outra (inspirado no vídeo de referência do dono). Para andar, as pernas fecham.
- **Quem chamou fica na testa** dele e acompanha a cabeça (`VigiaAlado.Core`); a câmera olha para o alto do corpo (`VigiaAlado.Focus`).
- **Postura** (`VigiaAlado`): com as espadas, a mesma guarda baixa com as lâminas para a frente; segurando a defesa, uma espada em pé e a outra atravessada (só desenho, a regra da defesa não muda). No
  clique, dois cortes com o corpo torcendo e um giro completo com as lâminas abertas. "Giro" nas poses = graus que o corpo inteiro roda; "Voo" = quanto ele sai do chão.
- **Espadas** (tecla 7, `GameConfig.VigiaLaminas`): ele fica de mãos vazias e o clique é soco (`Vigia.Fist`: alcança menos e empurra mais). O 7 pega ou guarda as espadas; com elas o clique é
  corte. Os golpes que usam espada acendem as lâminas só naquele momento. O servidor guarda o estado (atributo `VigiaLaminas`).
- **Golpes próprios** (`GameConfig.VigiaArsenal`, teclas 1 a 6 ou a barra, só com ele em campo; regras no `VigiaCampo.art`, desenho no `VigiaArtes`): Cruz da Tormenta
  (junta raio nas lâminas, gira inteiro e avança com as duas em cruz), Pisada do Trovão (onda em volta do pé), Vendaval das Asas (empurra longe), Lança Relâmpago (salta, para no ar e atira; atravessa 450 studs), Mergulho Alado (sobe girando,
  junta energia escura e cai; duas explosões) e Juízo da Tempestade (no ar, uma espada para o céu chama os raios; recarga de 60 s). Os impactos soltam aros brancos, bolas de luz,
  pétalas de energia, tinta azul-escura e um núcleo escuro; no Juízo dois feixes descem cruzados do céu. Dano, área e recarga são conferidos no servidor; só um teto protege.
- **Em campo**: ele segue o jogador, pisa no chão e vira junto. O avatar flutua diante do peito (só o desenho; no servidor o corpo continua no chão). Clique = corte de
  espada (três cortes em sequência, a cada 1,25 s); C de novo = golpe duplo; os outros golpes continuam. A roda do mouse aproxima e afasta a câmera.
- **Área**: do corpo até a ponta das espadas, 110 studs à frente e 16 para cada lado, também contra jogadores (`Reach`, `Half`, `Damage` em `GameConfig.Vigia`). Não dá
  proteção extra contra dano.
- **Servidor** (`Combat/VigiaCampo`): decide quando entra, quando sai (tempo, queda, fim do Despertar, troca de poder) e confere cada corte. O cliente (`VigiaCliente`)
  só desenha. Sem as malhas, o guardião de ossos aparece no lugar e também acompanha o jogador.
- **Olhos em qualquer skin**: os olhos entram no lugar do rosto do Roblox. Se a cabeça da skin tem o rosto dentro da textura, ela é escondida enquanto os olhos estão
  acesos e entra uma cabeça padrão na mesma cor de pele; máscaras, óculos e sobrancelhas saem da frente. Ao apagar, a skin volta inteira. Cabelo e chapéu ficam. O rosto é uma casca de 16 tiras
  finas (SurfaceGui) rente à cabeça, e não mais um Decal, que não aparecia no jogo.
- **Os olhos do GuerraIndigo** (tecla Y, `OlhoEterno`) usam a mesma cena, com outro final (`OlharTempestade.War`): a roda de três furos num olho e os anéis lilases no outro, na tela e no
  rosto. Um clique leva 8,8 s de cena e a recarga é de 12 s. O módulo antigo `OlhoEterno` saiu. Sons: `AudioConfig.Jutsus.MangekyouMadara` e `Rinnegan`.
- **Desenho do rosto**: `Acesos` é o olho sem íris; a íris de cada lado é uma imagem própria, mais fina, que gira por cima. O nariz e os riscos da pele saíram. O sangue tem oito fios, gotas que
  escorrem, um jato quando os olhos rompem, respingos e uma poça que cresce se o dono ficar parado (até `OlharCena.Pool` studs, no máximo `Stains` manchas, some em `Dry` s).
- **A espada de saque** (`Espada`, `Saque = true`): malhas `Sabre` (lâmina, cabo e bainha) feitas por `tools/fauna/sabre.py`. Se a malha não chegar, fica a versão de peças.
- **Ícones coloridos dos golpes**: 155 desenhos em `HudArt/Cores1` a `Cores8`, feitos por `tools/hud/icones_cor.py`; os dos gigantes saem de fotos dos modelos do próprio jogo
  (`tools/hud/retratos`). `HudArte.color` acha o desenho de um golpe; os poderes sem desenho continuam com o sinal branco.
- **Testes**: `tools/sim_vigia.luau` (regras e tempo), `tools/sim_vigia_golpes.luau` (olhos, chegada e golpes próprios) e `tools/sim_vigia_anda.luau` (passos, cortes e câmera).

**Postura ninja**: parado, guarda, andar, correr, arrancar e frear foram redesenhados em `tools/anim/clipes.py`. Andar (velocidade normal, 16) é de corpo reto, com o braço balançando ao contrário
da perna, e parar é só assentar os pés; o tronco inclinado com os braços para trás aparece só na corrida (de 17,5 a 24 studs/s). O pacote R6 continua guardado;
`CorridaDoPacote = true` em `AnimationConfig` volta a usar as animações dele.

Teste: `python3 tools/run_sim.py luau tools/sim_cenas.luau`.

## A ilha inicial de 5000 x 5000

A Vila continua inteira, no meio de uma terra de 5000 x 5000 studs (`Modules/Terras`: planta, estradas, lagos, montanhas e relevo; `World/Sea/TerraBuilder` e `TerraPecas`: construções).
São 21 lugares com nome (castelo no lago, santuário, mercado, termas, arrozais, academia, bambuzal, portos, forte e outros), ligados por estradas, com mata própria em cada canto. Porto Aurora fica dentro da ilha
e dá para ir de carro. Um canal leva os barcos até o porto da Vila. Floresta, Templo, Naufrágio, Bosque, Selva, Arena, Dunas e a toca do Kraken foram afastados para caber.

- O mapa (tecla M) mostra estradas e regiões; o nome da região aparece ao entrar nela. Para mudar uma região de lugar, mexa em `Terras.Places` e `Terras.Roads`.
- São cerca de 60 mil peças no servidor; cada tela recebe só o que está perto (StreamingEnabled). `STEP`, em `TerraBuilder`, deixa a mata mais aberta ou mais fechada.
- As moitas 3D (`Grama.Village`) ficam só na vila, para não pesar.

## Guardião do Arco Voltaico: quatro formas

A forma desenhada segue o atributo `ImperfeitoFase`: se o aviso do golpe chega antes dele ou se perde, o corpo troca do mesmo jeito. O corpo só some da tela do dono quando a câmera está dentro dele, e a roda do mouse para em 30 studs. Teste: `tools/sim_formas.luau`.

**Guardiões se formando peça a peça** (`GuardiaoForma`): uma labareda sobe atrás do dono, as peças surgem de baixo para cima em brasa e esfriam para a cor delas, e os olhos acendem por último. Vale para os ossos, o Desperto e os guardiões do Despertar (`GuardiaoDono`), menos o sapo e a raposa, que têm a chegada deles. O tempo é o `Charge` de `GameConfig.Imperfeito` (1,6 s) e `GameConfig.ImperfeitoDesperto` (1,7 s): o golpe da chegada sai quando ele termina de se formar.

Também vale para o Vigia (na chegada do Despertar) e para o Colosso (tecla G). Todas as formas se montam dentro do **casulo de luz**: 9 fitas (5 no gráfico baixo) sobem torcendo, fecham em cima do guardião e abrem como uma flor quando ele fica pronto.

**Queda do Eclipse** (tecla 8 do GuerraIndigo; regras em `ArtesGuerra`, desenho em `VfxEclipse`): fios de luz agarram o alvo da mira, um eclipse o ergue e os dois caem juntos. O servidor escolhe o alvo, carrega o inimigo (`carry`), confere a recarga e dá o dano; quem está em volta leva metade. Chefes são pesados demais para sair do lugar, mas levam o golpe. Sem alvo, a recarga não é gasta.

**Poeira e destruição dos gigantes** (`VfxDestroco` na tela, `Crateras.trample` no servidor): soco, corte e chegada dos guardiões, do Vigia, do Colosso e da raposa Enko levantam uma parede de poeira da cor do chão, arrancam lajes e soltam pedaços que quicam e afundam em 6 s. No servidor, árvores e pedras em volta caem e voltam depois (`Cratera.Life`); lojas, missões e prédios grandes ficam. Limites: 3 estragos na tela ao mesmo tempo, uma busca de peças a cada 0,8 s no servidor inteiro. Teste: `tools/sim_destroco.luau`.

**Vento de neve** (`WeatherClient`): no pico gelado, riscos de neve correm rente ao chão em rajadas (a mesma para todos os jogadores) com um véu branco atrás. O `BeachClient` deixa pegadas e levanta neve de quem anda.

**Teste mais rígido**: o simulador agora acusa erro quando o código põe `nil` em cor, tamanho ou texto, como o Roblox faz, e `python3 tools/campos.py` procura campos de módulo usados e nunca criados.


Com os olhos acesos (tecla Y até o fim): **G** traz os ossos, **G** de novo traz o **Desperto** (o modelo do arquivo .blend do dono do jogo), **G** mais uma vez veste a armadura e **C** chama o guardião inteiro.
Tempo, defesa e dano do Desperto ficam em `GameConfig.ImperfeitoDesperto`; o desenho, em `Modules/GuardiaoDesperto`. Para trocar o modelo:
`python -I tools/fauna/guardiao_dono.py arquivo.blend src/ReplicatedStorage/Modules/SeaMeshes`.

## Lutadores

Os lutadores de anime são livres para todos (não saem no gacha e não mudam as chances).

- **Escolher**: tecla **L > Ver golpes**, aba **Lutadores**. Um por vez; trocar tira a roupa e os golpes do anterior.
- **Cada um tem**: cinco golpes (Z X C V F), quatro especiais no Despertar, seis golpes de clique próprios, roupa, poses R6, ícones e cor.
- **Onde fica**: a ficha (nomes, dano, recarga, alcance, textos) em `PowerConfig`, o jeito de lutar no clique em `Modules/EstilosLuta/<Id>` e o
  desenho dos golpes em `LutasMarcas`, `LutasTemas` e nos módulos `Vfx*`.
- **O dano** é calculado no servidor (`Combat/Elementos`), igual ao dos outros poderes. A tela só desenha.
- **Cena do golpe final**: `CameraCine.final`. Não prende quem joga; a câmera volta sozinha.
- **Kirin do Sasuke**: `VfxKirin` (cena, nuvens, fera de raio). O `VfxFera` é só dos golpes das Quatro Caudas.
- **Sons**: usam as camadas que já existiam no jogo (campo `Sound` da ficha). Nenhum Id foi inventado; para sons próprios, `AudioConfig.Proprios`.
- **Placa** em cima dos golpes (`PlacaLutador`): nome do lutador e estado (Desperto, Na guarda, Guarda fraca, Protegido, Atordoado).
- **Equilíbrio**: `python3 tools/run_sim.py <luau> tools/balanco.luau` imprime a tabela. Teste: `tools/sim_lutadores.luau`. Malhas: `tools/fauna/lutas.py`.
