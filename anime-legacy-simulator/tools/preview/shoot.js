// Tira as fotos: cena 3D (render.html) e depois a HUD real por cima (ui.html?bg=...). Chamado por make_preview.py
const { chromium } = require('playwright');
const path = require('path');
const out = process.argv[2];
const base = process.argv[3];
const TAG = encodeURIComponent('Prévia gerada fora do Roblox Studio (simulador + three.js)');
// ilha do mar vista do lado do cais (ângulo em graus), a `far` studs do centro
const isle = (n, id, dock, far, h, look = 10, turn = 24) => { const a = (dock + turn) * Math.PI / 180;
  return [n, 'mar_' + id, `pos=${Math.cos(a) * far},${h},${Math.sin(a) * far}&look=0,${look},0&fov=50&shadow=${far}&fogn=900&fogf=5200`, null]; };
// [nome, cena 3D, parâmetros da câmera (relativos ao jogador), HUD por cima]
const shots = [
  ['01_luta', 'luta', 'pos=-17,9,13&look=10,1,-3&fov=62&shadow=70', 'hud'],
  ['hud_artes', 'gue_estrela', 'shadow=110&fogn=500&fogf=2200', 'hud_artes'],
  ...[['imperadorchamas', 6], ['zeroabsoluto', 5], ['senhortrovao', 5], ['bestainterior', 6], ['laminaventania', 4], ['coracaosombrio', 4], ['fogonovo', 2]].flatMap(([k, n]) => [...Array(n)].map((_, i) => ['elem_' + k + (i + 1), 'elem_' + k + (i + 1), 'shadow=110&fogn=500&fogf=2200', null])),
  ...require('fs').readdirSync(path.join(__dirname, 'data')).filter(f => f.startsWith('scene_aura_') || f.startsWith('scene_esfera_') || f.startsWith('scene_pacote_') || f.startsWith('scene_dash_') || f.startsWith('scene_kame') || f.startsWith('scene_orbes') || f.startsWith('scene_quadro_') || f.startsWith('scene_luta_') || f.startsWith('scene_enko_') || f.startsWith('scene_segurar_') || f.startsWith('scene_reg_') || f.startsWith('scene_poses_') || f.startsWith('scene_morte_')).map(f => f.slice(6, -5)).map(n => [n, n, 'shadow=70&fogn=500&fogf=2200', null]), // Regente do Crepúsculo (PARTES=regente-...)
  ['hud_colosso', 'gue_colosso', 'shadow=110&fogn=500&fogf=2200', 'hud_artes2'],
  ['hud_celular', 'gue_chamas', 'shadow=110&fogn=500&fogf=2200', 'hud_celular'],
  ['hud_celular_colosso', 'gue_colosso', 'shadow=110&fogn=500&fogf=2200', 'hud_celular2'],
  ...['amanhecer', 'meiodia', 'pordosol', 'noite'].flatMap(h => [['dia_' + h, 'hora_' + h, 'abs=1&pos=-46,20,86&look=14,8,-20&fov=62&shadow=160&fogn=500&fogf=3000', null], ['dia_vila_' + h, 'hora_' + h, 'abs=1&pos=-150,70,150&look=10,0,-10&fov=55&shadow=200&fogn=600&fogf=4000', null]]),
  ['09_golpe_final', 'golpe_final', 'pos=-8,26,30&look=22,-2,-2&fov=62&shadow=90', 'golpe_final'],
  ['11_raio_lateral', 'golpe_final', 'abs=1&pos=20,20,-22&look=22,2,14&fov=72&shadow=110', null],
  ['10_boss_arena', 'boss', 'pos=14,12,18&look=-22,1,-12&fov=60&shadow=90', 'boss'],
  ['02_gacha', 'gacha', 'pos=-15,7,10&look=8,2,-2&fov=60&shadow=70', 'gacha'],
  ['03_ilhas_menu', 'luta', 'pos=-17,9,13&look=10,1,-3&fov=62&shadow=70', 'ilhas'],
  ['vp_planta', 'mapa', 'abs=1&pos=0,760,1&look=0,0,0&fov=52&shadow=420&fogn=3000&fogf=9000', null],
  ['vp_centro', 'mapa', 'abs=1&pos=0,330,1&look=0,0,0&fov=50&shadow=220&fogn=3000&fogf=9000', null],
  ['05_vila', 'mapa', 'abs=1&pos=-150,70,150&look=10,0,-10&fov=55&shadow=200&fogn=600&fogf=4000', null],
  ['04_vila_aerea', 'mapa', 'abs=1&pos=-330,330,560&look=0,-20,20&fov=58&shadow=520&fogn=1200&fogf=6000', null],
  ['31_vila_porto', 'mapa', 'abs=1&pos=46,22,318&look=16,4,180&fov=66&shadow=240&fogn=700&fogf=4000', null],
  ['32_vila_colina', 'mapa', 'abs=1&pos=62,24,-86&look=150,22,-186&fov=62&shadow=220&fogn=700&fogf=4000', null],
  ['33_vila_arrozal', 'mapa', 'abs=1&pos=-150,34,-150&look=-20,-4,-226&fov=62&shadow=220&fogn=700&fogf=4000', null],
  ['34_vila_bandidos', 'mapa', 'abs=1&pos=170,22,26&look=250,2,0&fov=62&shadow=180&fogn=700&fogf=4000', null],
  ['35_vila_lago', 'mapa', 'abs=1&pos=-60,30,190&look=-150,-2,160&fov=66&shadow=180&fogn=700&fogf=4000', null],
  ['36_floresta_aerea', 'mapa', 'abs=1&pos=1800,250,60&look=2110,-10,-350&fov=56&shadow=420&fogn=1200&fogf=6000', null],
  ['37_templo_aereo', 'mapa', 'abs=1&pos=-2230,250,-2130&look=-1890,-10,-2500&fov=56&shadow=420&fogn=1200&fogf=6000', null],
  ['38_palacio_aereo', 'mapa', 'abs=1&pos=3140,260,-2980&look=3510,-10,-3300&fov=56&shadow=440&fogn=1200&fogf=6000', null],
  ['06_templo', 'mapa', 'abs=1&pos=-2010,55,-2360&look=-1874,14,-2500&fov=58&shadow=220&fogn=600&fogf=4000', null],
  ['07_floresta', 'mapa', 'abs=1&pos=1990,75,-180&look=2115,0,-360&fov=58&shadow=240&fogn=600&fogf=3500', null],
  ['08_palacio', 'mapa', 'abs=1&pos=3475,32,-3225&look=3540,9,-3300&fov=58&shadow=160&fogn=600&fogf=4000', null],
  ['91_ceu_sol', 'mapa', 'abs=1&pos=-150,40,190&look=30,62,-60&fov=70&shadow=240&fogn=700&fogf=4000', null],
  ['92_ceu_nublado', 'mapa', 'abs=1&pos=-150,40,190&look=30,62,-60&fov=70&shadow=240&fogn=700&fogf=4000&tempo=Nublado', null],
  ['93_npc', 'npc', 'pos=6.5,2,-1&look=4,1.6,9&fov=58&shadow=60&fogn=600&fogf=3500', null],
  ['94_missoes', 'npc', 'pos=6.5,2,-1&look=4,1.6,9&fov=58&shadow=60&fogn=600&fogf=3500', 'missoes'],
  ['95_missao_ativa', 'luta', 'pos=-17,9,13&look=10,1,-3&fov=62&shadow=70', 'missao_ativa'],
  ['12_vila_rua', 'mapa', 'abs=1&pos=-104,10,-6&look=-20,9,0&fov=70&shadow=130&fogn=600&fogf=3500', null],
  ['13_vila_lago', 'mapa', 'abs=1&pos=-22,20,34&look=-62,0,66&fov=65&shadow=90&fogn=600&fogf=3500', null],
  ['14_arvore_ancia', 'mapa', 'abs=1&pos=2100,12,-364&look=2064,20,-428&fov=70&shadow=110&fogn=600&fogf=3500', null],
  ['15_pagode', 'mapa', 'abs=1&pos=-1920,14,-2522&look=-1890,26,-2592&fov=72&shadow=120&fogn=600&fogf=3500', null],
  ['16_castelo', 'mapa', 'abs=1&pos=3462,16,-3330&look=3600,22,-3300&fov=66&shadow=150&fogn=600&fogf=3500', null],
  ['18_vila_vida', 'mapa', 'abs=1&pos=4,14,-18&look=0,6,-90&fov=66&shadow=110&fogn=600&fogf=3500', null],
  ['19_acampamento', 'mapa', 'abs=1&pos=2029,9,-304&look=2013,3,-289&fov=66&shadow=100&fogn=600&fogf=3500', null],
  ['20_templo_jardim', 'mapa', 'abs=1&pos=-1948,17,-2514&look=-1964,8,-2560&fov=68&shadow=110&fogn=600&fogf=3500', null],
  ['21_palacio_entrada', 'mapa', 'abs=1&pos=3408,14,-3286&look=3475,8,-3314&fov=70&shadow=120&fogn=600&fogf=3500', null],
  ['22_casa_arvore', 'mapa', 'abs=1&pos=2132,15,-308&look=2157,13,-266&fov=66&shadow=100&fogn=600&fogf=3500', null],
  ['23_vila_dojo', 'mapa', 'abs=1&pos=-20,18,34&look=36,8,78&fov=68&shadow=110&fogn=600&fogf=3500', null],
  ['24_jardim_zen', 'mapa', 'abs=1&pos=-1848,22,-2426&look=-1843,0,-2407&fov=66&shadow=100&fogn=600&fogf=3500', null],
  ['25_dragao', 'mapa', 'abs=1&pos=3522,26,-3392&look=3622,56,-3306&fov=74&shadow=170&fogn=700&fogf=4200', null],
  ['30_dragao_rosto', 'mapa', 'abs=1&pos=3632,58,-3372&look=3608,61,-3346&fov=70&shadow=100&fogn=700&fogf=4200', null],
  ['26_raposas', 'mapa', 'abs=1&pos=2006,9,-346&look=2042,12,-350&fov=74&shadow=100&fogn=600&fogf=3500', null],
  ['27_carpas_halo', 'mapa', 'abs=1&pos=-1908,16,-2456&look=-1882,27,-2560&fov=74&shadow=150&fogn=600&fogf=3500', null],
  ['28_torii_mar', 'mapa', 'abs=1&pos=-300,20,40&look=-470,16,-8&fov=74&shadow=160&fogn=700&fogf=4000', null],
  ['29_sakura', 'mapa', 'abs=1&pos=70,30,-330&look=-20,40,-465&fov=72&shadow=170&fogn=700&fogf=4000', null],
  ['17_cachoeira', 'mapa', 'abs=1&pos=-290,-6,330&look=-219,-12,256&fov=60&shadow=150&fogn=600&fogf=3500', null],
  ...['AuraIniciante', 'ChamaAzul', 'RelampagoRoxo', 'InstintoSuperior', 'EnergiaDestruidora', 'VazioCeleste'].flatMap(id => [
    [`vfx_skill_${id}`, `skill_${id}`, 'pos=2,13,-34&look=0,3,0&fov=60&shadow=60', null],
    [`vfx_skill_${id}_b`, `skillb_${id}`, 'pos=2,13,-34&look=0,3,0&fov=60&shadow=60', null],
    [`vfx_raio_${id}_b`, `raiob_${id}`, 'pos=8,16,-48&look=34,5,0&fov=70&shadow=90', null],
    [`vfx_raio_${id}`, `raio_${id}`, 'pos=8,16,-48&look=34,5,0&fov=70&shadow=90', null]]),
  ['40_cidade', 'cidade', 'pos=-330,190,400&look=20,-20,-10&fov=52&shadow=420&fogn=700&fogf=4000', null],
  ['41_avenida', 'cidade', 'pos=4,13,104&look=2,17,-60&fov=66&shadow=170&fogn=400&fogf=2600', null],
  ['42_carro', 'cidade', 'pos=-7,7,41&look=11,2.5,60&fov=52&shadow=80&fogn=400&fogf=2600', null],
  ['43_garagem', 'cidade', 'pos=48,15,-108&look=74,3,-54&fov=68&shadow=90&fogn=400&fogf=2600', null],
  ['44_praca', 'cidade', 'pos=-58,12,-38&look=-70,7,-74&fov=74&shadow=110&fogn=400&fogf=2600', null],
  ['45_casas', 'cidade', 'pos=141,20,-168&look=196,8,-206&fov=68&shadow=110&fogn=400&fogf=2600', null],
  ['46_mercado', 'cidade', 'pos=-107,9,69&look=-60,5,67&fov=70&shadow=110&fogn=400&fogf=2600', null],
  ['48_portao', 'cidade', 'abs=1&pos=-84,9,2&look=-96,8,-30&fov=66&shadow=90&fogn=600&fogf=3500', null],
  ['49_compacto', 'cidade', 'pos=-25,7,2&look=-11,2.5,-20&fov=44&shadow=80&fogn=400&fogf=2600', null],
  ['47_picape', 'cidade', 'pos=18,8,8&look=33,3,-11&fov=52&shadow=80&fogn=400&fogf=2600', null],
  ['50_mar_aereo', 'mar_aereo', 'abs=1&pos=300,5200,5600&look=250,-34,-150&fov=56&shadow=5000&far=24000&fogn=9000&fogf=26000', null],
  isle('51_naufragio', 'Naufragio', -36, 560, 150),
  ...[11, 12, 21, 22, 31, 32].map(i => ['onda_' + i, 'onda_' + i, 'shadow=80&fogn=500&fogf=2200', null]),
  ['pousada_fora', 'pousada', 'pos=20,8,46&look=-1,8,0&fov=56&shadow=90&fogn=600&fogf=3500', null],
  ['pousada_dentro', 'pousada', 'pos=-1,6.6,14&look=0,4,-9&fov=74&shadow=60&fogn=600&fogf=3500', null],
  isle('bosque_ilha', 'Bosque', 19, 600, 210, 14),
  ...[1, 2, 3].map(i => ['bosque_mata' + i, 'mata' + i, 'shadow=130&fogn=300&fogf=2400', null]),
  isle('52_selva', 'Selva', -72, 720, 200, 20),
  isle('53_arena', 'Arena', 70, 520, 160),
  isle('54_dunas', 'Dunas', -12, 800, 210, 20),
  isle('55_pico', 'Pico', 98, 860, 190, 70),
  isle('56_forte', 'Forte', -142, 620, 190),
  isle('57_jardins', 'Jardins', 47, 860, 330, 170),
  isle('58_caldeira', 'Caldeira', 176, 860, 210, 60),
  isle('5x_folhas', 'Folhas', -90, 900, 240, 40),
  ['5y_folhas_portal', 'mar_Folhas', 'pos=46,58,-338&look=0,36,-120&fov=62&shadow=260&fogn=900&fogf=4600', null],
  ['5y_folhas_muralha', 'mar_Folhas', 'pos=26,30,-668&look=0,42,-500&fov=66&shadow=260&fogn=900&fogf=4600', null],
  ['5y_folhas_praca', 'mar_Folhas', 'pos=52,56,-92&look=-8,52,70&fov=66&shadow=200&fogn=900&fogf=4600', null],
  ['5y_folhas_rostos', 'mar_Folhas', 'pos=60,120,-120&look=0,96,95&fov=62&shadow=260&fogn=900&fogf=4600', null],
  ['5y_folhas_arena', 'mar_Folhas', 'pos=170,95,-60&look=352,24,45&fov=62&shadow=260&fogn=900&fogf=4600', null],
  ...['lobos', 'tigres', 'ursos', 'boss', 'boss_pancada', 'manso_Raposinha', 'manso_Esquilo', 'manso_Coruja', 'montar_urso1', 'montar_lobo1', 'montar_dragao_chao1', 'montar_dragao1', 'montar_dragao2'].map(k => ['bq_' + k, 'bosque_' + k, 'shadow=120&fogn=700&fogf=4200', null]),
  ...['parada', 'garra1', 'garra2', 'rugido', 'carga', 'carga2', 'esfera', 'tiro', 'explosao', 'explosao2', 'explosao3', 'explosao4', 'salto'].map(k => ['rap_' + k, 'raposa_' + k, 'shadow=130&fogn=700&fogf=3600', null]),
  ['59_barco', 'mar_barco', 'pos=33,11,-3&look=-4,8,0&fov=62&shadow=160&fogn=900&fogf=5000', null],
  ['60_cais_vila', 'mar_vila', 'abs=1&pos=165,44,490&look=32,-10,385&fov=62&shadow=220&fogn=700&fogf=4000', null],
  ['61_naufragio_perto', 'mar_Naufragio', 'pos=-330,34,60&look=-205,14,112&fov=62&shadow=170&fogn=700&fogf=4000', null],
  ['66_bandido', 'bandido', 'abs=1&pos=0,9.5,20&look=0,2,-1&fov=48&shadow=40', null],
  ['67_tempestade', 'tempestade', 'frame=0&fov=66&shadow=70&fogn=160&fogf=1300', null],
  ['63_ondas', 'ondas', 'frame=60&fov=62&shadow=70&fogn=500&fogf=2600', null],
  ['64_ondas_perto', 'ondas', 'frame=101&chase=30,62,96,0,0,26&fov=60&shadow=70&fogn=500&fogf=2600', null],
  ...[1, 2, 3].map(i => ['65_ondas_video' + i, 'ondas', 'fov=62&shadow=70&fogn=500&fogf=2600', `VIDEO:${i}/3`]), // cada página filma um terço
  ['80_kraken', 'kraken_foto', 'fov=60&shadow=190&fogn=500&fogf=2600', null],
  ['81_kraken_golpe', 'kraken_golpe', 'fov=60&shadow=190&fogn=500&fogf=2600', null],
  ...['rosto', 'pisca', 'longe', 'golpe1', 'golpe2', 'varre1', 'varre2', 'tinta1', 'tinta2', 'puxa1', 'puxa2', 'morde', 'ruge'].map(n => ['82_kraken_' + n, 'kr_' + n, 'fov=55&shadow=190&fogn=500&fogf=2600', null]),
  ['82_tubarao', 'tubarao', 'fov=50&shadow=60&fogn=500&fogf=2600', null],
  ['mt1_baleia', 'montaria_baleia', 'fov=55&shadow=70&fogn=500&fogf=2600', null],
  ['mt2_sela', 'montaria_sela', 'fov=50&shadow=50&fogn=500&fogf=2600', null],
  ['mt3_salto', 'montaria_salto', 'fov=60&shadow=80&fogn=500&fogf=2600', null],
  ['82b_tubarao_aviso', 'tubarao_aviso', 'fov=58&shadow=60&fogn=500&fogf=2600', null],
  ['83_peixes', 'peixes', 'fov=50&shadow=60&fogn=500&fogf=2600', null],
  ['mn_cavalo', 'cavalo', 'fov=26&shadow=40&fogn=60&fogf=420', null],
  ['mn_golfinho', 'golfinho', 'fov=52&shadow=70&fogn=500&fogf=2600', null],
  ['mn_martelo', 'martelo', 'fov=55&shadow=70&fogn=60&fogf=420', null],
  ['88_orca', 'orca', 'fov=50&shadow=90&fogn=500&fogf=2600', null],
  ['89_arraia_manta', 'manta', 'fov=55&shadow=60&fogn=60&fogf=420', null],
  ['84_tartaruga', 'tartaruga', 'fov=50&shadow=60&fogn=500&fogf=2600', null],
  ['85_polvo', 'polvo', 'fov=50&shadow=60&fogn=500&fogf=2600', null],
  ['86_baleia', 'baleia', 'fov=55&shadow=90&fogn=500&fogf=2600', null],
  ...[1, 2, 3].map(i => ['86_baleia_tombo' + i, 'baleia_tombo' + i, 'fov=60&shadow=120&fogn=500&fogf=2600', null]),
  ...['fundo', 'lado', 'boia'].map(n => ['nd_' + n, 'nado_' + n, 'fov=52&shadow=50', null]),
  ['87_fundo', 'fundo', 'fov=62&shadow=80', null],
  ['90b_recife_longe', 'recife_longe', 'fov=70&shadow=120', null],
  ['90_recife', 'recife', 'fov=62&shadow=80', null],
  ...[1, 2, 3].map(i => ['88_kraken_video' + i, 'kraken', 'fov=60&shadow=190&fogn=500&fogf=2600', `VIDEO:${i}/3`]),
  ['01b_hud_kraken', 'kraken_foto', 'fov=60&shadow=190&fogn=500&fogf=2600', 'hud_kraken'],
  ['74_menu_barcos', 'mar_barco', 'pos=33,11,-3&look=-4,8,0&fov=62&shadow=160&fogn=900&fogf=5000', 'menu_barcos'],
  ...['Baleia', 'Urso', 'Lobo', 'Dragao'].map(k => ['mini_' + k, 'mini_' + k, 'shadow=60&fogn=900&fogf=4200', null]),
  ['mt4_menu', 'luta', 'pos=-17,9,13&look=10,1,-3&fov=62&shadow=70', 'menu_montarias'],
  ['75_menu', 'luta', 'pos=-17,9,13&look=10,1,-3&fov=62&shadow=70', 'menu'],
  ['62_mapa_mar', 'mar_barco', 'pos=33,11,-3&look=-4,8,0&fov=62&shadow=160&fogn=900&fogf=5000', 'mapa_mar'],
  ...['Jogador', 'Poderes', 'Viajar', 'Servidor'].map((t, i) => [`7${i}_adm_${t.toLowerCase()}`, 'luta', 'pos=-17,9,13&look=10,1,-3&fov=62&shadow=70', 'adm_' + t]),
  ['vfx_golpe', 'golpe', 'pos=2,2,-11&look=4,0,0&fov=55&shadow=40', null],
  ['vfx_despertar', 'despertar', 'pos=2,12,-42&look=0,11,0&fov=66&shadow=60', null],
  ['inf_1_veu', 'inf_veu', 'pos=-7,3,-13&look=5,0,0&fov=55&shadow=40', null],
  ['inf_2_azul', 'inf_azul', 'pos=-14,9,-24&look=13,3,0&fov=60&shadow=60', null],
  ['inf_3_vermelho', 'inf_vermelho', 'pos=6,8,-28&look=17,2,0&fov=60&shadow=60', null],
  ['inf_4_explosao', 'inf_vermelho_boom', 'pos=8,12,-38&look=30,3,0&fov=60&shadow=80', null],
  ...Array.from({ length: 11 }, (_, i) => [`vazio_${String(i + 1).padStart(2, '0')}`, `vazio_${i + 1}`, 'shadow=70&fogn=300&fogf=1200', null]),
  ...['1_1', '2_1', '3_1', '4_1', '4_2', '5_1', '6_1', '6_2', '6_3'].map(n => ['luta_' + n, 'golpe_' + n, 'shadow=50&fogn=300&fogf=1200', null]),
  ...['queda_9', 'queda_17', 'queda_28', 'final_13', 'final_25', 'final_36'].map(n => ['luta_' + n, n, 'shadow=50&fogn=300&fogf=1200', null]),
  ...['chamas', 'estrela', 'cratera', 'corte1', 'corte2', 'chegada', 'peito', 'colosso', 'costas', 'rosto', 'perto', 'defesa', 'golpe1', 'golpe2', 'golpe3', 'muralha0', 'muralha', 'mare', 'queda1', 'queda2', 'queda3', 'espelho1', 'espelho2', 'sombras1', 'sombras2', 'olhar', 'dreno', 'CorteColossal1', 'CorteColossal2', 'ImpactoTerrestre1', 'ImpactoTerrestre2', 'CorteHorizontal1', 'CorteHorizontal2', 'CorteVertical1', 'CorteVertical2', 'Investida1', 'Investida2', 'supremo1', 'supremo2', 'supremo3', 'supremo4', 'supremo5', 'andar1', 'andar2', 'andar3', 'andar4', 'andar5', 'andar6', 'correr1', 'correr2', 'correr3', 'correr4', 'correr5', 'correr6'].map(n => ['gue_' + n, 'gue_' + n, 'shadow=110&fogn=500&fogf=2200', null]),
  ...['e1', 'e2', 'e3', 'm1', 'm2', 't1', 'l1', 'l2', 'l3', ...[1, 2, 3, 4].map(i => 'p' + i), ...[1, 2, 3, 4, 5, 6].map(i => 'a' + i), ...[1, 2, 3].map(i => 'c' + i)].map(n => ['nov_' + n, 'nov_' + n, 'shadow=110&fogn=500&fogf=2200', null]),
  ['sinal_selo', 'sinal_Selo_1', 'shadow=30&fogn=300&fogf=1200', null],
  ...[1, 2, 3, 4, 5, 6].map(i => ['sinal_infinito_' + i, 'sinal_Cruzados_' + i, 'shadow=30&fogn=300&fogf=1200', null]),
  ['inf_7_dominio', 'inf_dominio', 'pos=-17,5,5&look=20,9,-1&fov=74&shadow=60', null],
  ['lobr_1_inicio', 'lobr_1_inicio', 'shadow=40&fogn=150&fogf=900', 'lobr_1_inicio'],
  ...['1_inicio', '2_personagem', '2b_nilo', '2c_yuna', '3_loja', '4_ajustes', '5_corrida', '6_salto'].flatMap(n => [['lob_' + n, 'lob_' + n, 'shadow=40&fogn=150&fogf=900', 'lob_' + n], ['lobc_' + n, 'lobc_' + n, 'shadow=40&fogn=150&fogf=900', 'lobc_' + n + '_celular']]),
  ...['0_personagem', '1_cabelo', '2c_olhos_abertos', '2d_olhos_meio', '2d1_olhos', '2d2_olhos', '2e_olhos_fechados', '2f_boca', '2g_sobrancelha', '2h_imagem_meio', '2i_imagem_fechado', '3_roupa', '3b_calca', '4b_extras', '4_capa', '5_corpo'].flatMap(n => [['loba_' + n, 'loba_' + n, 'shadow=40&fogn=150&fogf=900', 'loba_' + n], ['lobac_' + n, 'lobac_' + n, 'shadow=40&fogn=150&fogf=900', 'lobac_' + n + '_celular']]),
  ...['1_apagado', '2_aceso', '3_aceso', '4_aceso'].map(n => ['lobo_' + n, 'lobo_' + n, 'shadow=40&fogn=150&fogf=900', 'lobo_' + n]),
  ['cei_1_meialua', 'cei_meialua', 'pos=2,16,-38&look=0,2,0&fov=62&shadow=60', null],
  ['cei_2_lanterna', 'cei_lanterna', 'pos=6,8,-28&look=17,4,0&fov=60&shadow=60', null],
  ['cei_3_florada', 'cei_florada', 'pos=8,12,-38&look=32,4,0&fov=60&shadow=80', null],
  ['cei_3b_fumaca', 'cei_fumaca', 'pos=8,12,-38&look=32,8,0&fov=60&shadow=80', null],
  ['cei_4_eclipse', 'cei_eclipse', 'pos=4,16,-44&look=44,4,0&fov=66&shadow=110', null],
  ['cei_5_dominio', 'cei_dominio', 'pos=-22,7,6&look=20,11,-1&fov=74&shadow=60', null],
].filter(s => !process.argv[4] || new RegExp(process.argv[4]).test(s[0]));
const LENGTH = {}; // comprimento dos barcos, lido do BoatConfig
for (const m of require('fs').readFileSync(path.join(__dirname, '../../src/ReplicatedStorage/Modules/BoatConfig.luau'), 'utf8').matchAll(/Id = "(\w+)"[\s\S]*?Length = ([\d.]+)/g)) LENGTH[m[1]] = Number(m[2]);
(async () => {
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const queue = shots.slice();
  // três páginas ao mesmo tempo
  await Promise.all([0, 1, 2].map(async () => {
  const quick = process.env.RAPIDO && { width: 800, height: 450 }; // RAPIDO=1: rascunho pequeno, para conferir depressa
  const page = await browser.newPage({ viewport: quick || { width: 1600, height: 900 } });
  page.on('console', m => { if (m.type() === 'error') console.log('console:', m.text()); });
  page.on('pageerror', e => { console.log('pageerror:', e.message); if (/is not valid JSON/.test(e.message)) { console.log('cena não exportada'); process.exit(1); } if (e.message === 'Event') { console.log('faltou uma imagem'); process.exit(1); } });
  while (queue.length) {
    const [name, scene, cam, hud] = queue.shift();
    if (hud && hud.startsWith('VIDEO')) { // uma imagem por quadro em data/video; o ffmpeg junta depois
      const fs = require('fs'), dir = path.join(__dirname, 'data', 'video');
      fs.mkdirSync(dir, { recursive: true });
      await page.setViewportSize({ width: 960, height: 540 });
      await page.goto(`${base}render.html?scene=${scene}&${cam}&video=1&tag=${TAG}`);
      await page.waitForFunction(() => window.READY === true, null, { timeout: 180000 });
      const total = await page.evaluate(() => window.FRAMES);
      const [a, b] = hud.slice(6).split('/').map(Number);
      for (let i = Math.floor(total * (a - 1) / b); i < Math.floor(total * a / b); i++) {
        await page.evaluate(i => window.show(i), i);
        await page.screenshot({ path: path.join(dir, `f${String(i).padStart(4, '0')}.jpg`), type: 'jpeg', quality: 92 });
      }
      await page.setViewportSize({ width: 1600, height: 900 });
    console.log('ok', name);
      continue;
    }
    if (hud === 'menu_barcos') { // miniaturas dos barcos, no mesmo ângulo do menu
      const fs = require('fs'), dir = path.join(__dirname, 'data', 'petthumbs'); fs.mkdirSync(dir, { recursive: true });
      await page.setViewportSize({ width: 538, height: 236 });
      for (const [id, k] of [['Veleiro', LENGTH.Veleiro], ['Navio', LENGTH.Navio]]) {
        await page.goto(`${base}render.html?scene=barco_${id}&abs=1&pos=${-k * 1.5},${k * .75},${-k * 1.45}&look=0,${k * .42},0&fov=32&shadow=60&fogn=900&fogf=5000`);
        await page.waitForFunction(() => window.READY === true, null, { timeout: 60000 });
        await page.screenshot({ path: path.join(dir, `barco_${id}.png`) });
      }
      await page.setViewportSize({ width: 1600, height: 900 });
    }
    const phone = hud && hud.includes('celular');
    if (phone) await page.setViewportSize({ width: 844, height: 390 });
    const bg = path.join(out, `_${name}_3d.png`);
    await page.goto(`${base}render.html?scene=${scene}&${cam}${hud ? '' : '&tag=' + TAG}`);
    await page.waitForFunction(() => window.READY === true, null, { timeout: 180000 });
    await page.screenshot({ path: hud ? bg : path.join(out, `${name}.png`) });
    if (hud) {
      // a HUD usa o PNG 3D como fundo; o caminho é servido pela pasta preview (cópia temporária)
      const fs = require('fs');
      const tmp = path.join(__dirname, 'data', `_bg_${name}.png`);
      fs.copyFileSync(bg, tmp);
      await page.goto(`${base}ui.html?scene=${hud}&bg=data/_bg_${name}.png`);
      await page.waitForFunction(() => window.READY === true, null, { timeout: 60000 });
      await page.evaluate((t) => { const d = document.createElement('div'); d.textContent = decodeURIComponent(t);
        Object.assign(d.style, { position: 'absolute', left: '50%', transform: 'translateX(-50%)', top: '8px', font: '700 13px Montserrat, sans-serif', color: 'rgba(255,255,255,.75)', textShadow: '0 1px 2px #000', zIndex: 99999 });
        document.getElementById('stage').appendChild(d); }, TAG);
      await page.screenshot({ path: path.join(out, `${name}.png`) });
      fs.unlinkSync(tmp); fs.unlinkSync(bg);
    }
    console.log('ok', name);
  }
  }));
  await browser.close();
})();
