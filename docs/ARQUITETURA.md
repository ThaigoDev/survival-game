# Lost Island — Arquitetura e plano de desenvolvimento

## 1. Engine e tecnologias

| Decisão | Escolha | Motivo |
|---|---|---|
| Engine | Godot 4.3+ | Leve (~100 MB), gratuita, ótima para 3D low poly, sem royalties |
| Linguagem | GDScript | Iteração rápida, integrada ao editor; partes pesadas usam APIs nativas (FastNoiseLite, MultiMesh, física) |
| Renderizador | Forward+ | Qualidade baixa/média/alta nas configurações (sombras, SSAO, MSAA, distância da grama) |
| Arte | Floresta temperada estilo Rising World | Terreno com 6 materiais PBR (Poly Haven) misturados por altura/inclinação/umidade; árvores, arbustos, samambaias e grama gerados por `tools/plants.py` e `tools/textures.py` (cartões de folhas com vento, LOD para longe); céu procedural com nuvens |
| Saves | JSON em `user://saves` | Legível, fácil de versionar e depurar |

## 2. Módulos e dependências

```
GameState (autoload) ── configurações, controles, navegação
      │
Main ─┼─ MainMenu ── SettingsPanel, SaveSystem, WorldGenerator (preview)
      │
      └─ World (GameWorld, orquestrador)
           ├─ WorldGenerator ............ Seed → grade de alturas/umidade/biomas, lagos, spawn
           ├─ EnvironmentSetup .......... céu, sol, neblina  (→ TimeSystem/WeatherSystem na Fase 4)
           ├─ ChunkManager
           │    ├─ TerrainChunk ×144 .... malha + colisão (ativa só perto do jogador)
           │    └─ ResourceChunk ×N ..... MultiMesh + shape owners; usa ResourceSpawner/Defs/Meshes
           ├─ WaterSystem ............... oceano + lagos (shader)
           ├─ StructureManager .......... fogueiras (Campfire) e modo de posicionar
           ├─ SurvivalStats ............. vida, fome, sede, energia, temperatura
           ├─ PlayerController .......... movimento, natação, queda
           │    ├─ PlayerInteraction .... raycast → alvo (recurso, estrutura, água)
           │    └─ FirstPersonView ...... braço, item na mão, animações
           ├─ Inventory ................. slots/pilhas, sinal `changed`
           └─ UI: GameHUD, InventoryUI, PauseMenu, LoadingScreen
```

Regras seguidas:
- Os sistemas de dados (`WorldGenerator`, `Inventory`, `ItemDB`, `ResourceDefs`) não
  dependem de nós de cena → fáceis de testar e reaproveitar.
- A UI só **lê** o estado e escuta sinais (`Inventory.changed`, `prompt_changed`); quem altera
  o jogo é o `World`.
- Conteúdo é guiado por dados: item novo = entrada em `ItemDB`; recurso novo = entrada em
  `ResourceDefs` + malha em `ResourceMeshes` + linha na tabela de bioma do `ResourceSpawner`.

## 3. Geração procedural

Mundo de 768 × 768 m, grade de 2 m (385 × 385 pontos), 12 × 12 chunks de 64 m.

1. **Parâmetros da ilha pela Seed**: raio 165–285 m, rotação, alongamento 0,75–1,3.
2. **Forma**: distância ao centro (no espaço rotacionado/alongado) + ruído simplex de baixa
   frequência na borda → contornos irregulares, penínsulas e baías. `smoothstep` vira o
   fator "terra" (0 = oceano, 1 = interior).
3. **Relevo**: FBM (4 oitavas) + detalhe fino + 1–3 montanhas com ruído *ridged*
   (cristas). Tudo é misturado ao fundo do mar (-16 m) pelo fator terra; a faixa 0–3 m é
   achatada para formar praias.
4. **Lagos**: candidatos sorteados no interior, aceitos só em áreas planas e afastadas entre
   si; a bacia é escavada e a margem elevada até 1,5× o raio.
5. **Biomas**: altura + inclinação + umidade (ruído próprio).
6. **Recursos**: grade com jitter de 4 m por chunk, RNG derivado de `hash(Seed, chunk)`.
   Todo sorteio acontece antes de qualquer descarte → sequência estável → **IDs estáveis**
   (o save guarda só os IDs coletados).
7. **Spawn**: raio sorteado a partir do mar até achar praia; o jogador olha para o interior.

## 3b. Vegetação em camadas

| Camada | Conteúdo | Regra de distribuição |
|---|---|---|
| Superior | Carvalho, faia, bétula (baixadas úmidas); abeto e pinheiro (acima de 13 m, áreas rochosas) | Bioma + altitude + ruído de agrupamento (bosques e clareiras); 20% jovens |
| Intermediária | Arbustos, samambaias, troncos caídos | Sob os bosques (agrupamento alto) e margens de lago |
| Solo | Grama curta/alta, flores amarelas, brancas e silvestres | Peso de grama do terreno × manchas de campo; flores em clareiras |
| Base | Terra, solo úmido, cascalho, rocha, areia | Pesos de vértice no shader do terreno |

Árvores têm duas malhas (perto e LOD) com transição suave por distância; a grama some
gradualmente no shader. Tudo usa MultiMesh por chunk.

## 3c. Modelos realistas (Blender)

As ferramentas e a fogueira são gerados por scripts do Blender; braços e árvores vêm de modelos CC BY adaptados no Blender
(`tools/blender/`, Blender 5 como módulo Python): peças em alta resolução com materiais
procedurais → malha leve com **cor e normal map assadas** (GLB com JPEG embutido).

| Modelo | Triângulos | Textura | Detalhes |
|---|---|---|---|
| `fp_arms_idle.glb` / `fp_arm_grip.glb` | 10,6k / 5,3k | 2048² | Braços "Fists (2025)" (1Matzh, CC BY); pegada no cabo de 17,5 mm resolvida por solver |
| `trees/*.glb` | 2,3–8,7k (LOD 0,4–1,6k) | 1024² | "Various Forest Assets Pack" (dariiiii, CC BY): carvalho, bordo, freixo, bétulas, abetos, pinheiro |
| `tool_axe/pickaxe/spear.glb` | 3,4–3,6k | 1024² | Pedra lascada (facetas por planos), cabo de galho entalhado, corda de 3 fios torcidos |
| `campfire.glb` | ~9k | 2048² | Pedras quebradas, lenha com casca e ponta carbonizada, cinzas, gravetos; brasas em superfície `ash` emissiva |

`PropLibrary` junta todas as malhas do GLB e mantém o material importado quando ele traz
textura; superfícies sem textura recebem o material do jogo pelo nome.

## 4. Salvamento

Grava: versão, id, nome, Seed, data, tempo de jogo, posição/rotação do jogador,
inventário, IDs de recursos coletados, slot selecionado.
Ao carregar: regenera o mundo pela Seed → remove os recursos coletados → aplica o resto.
Campos das próximas fases (atributos, estruturas, exploração) entram no mesmo arquivo,
com `version` para migração.

## 5. Roteiro

**Fase 1 — Protótipo jogável ✅**
Movimento FPS, geração procedural com Seed, terreno, água, praias, árvores e pedras,
coleta, inventário (antecipado da Fase 2), saves, configurações.

**Fase 2 — Sobrevivência ✅**
- `SurvivalStats`: vida, fome, sede, energia, temperatura; dano por fome/sede/frio/queda; morte e renascer.
- Comida: frutas silvestres, cogumelos (crus/assados); água de lago (doce) x mar (salgada).
- `RecipeDB` + aba de fabricação no inventário: corda, machado, picareta, lança, fogueira.
- Ferramentas com dano por alvo e durabilidade; braço e ferramentas em primeira pessoa (`FirstPersonView`).
- `StructureManager` + `Campfire`: posicionar com fantasma, luz, partículas, calor, assar.
- Pendente para depois: cantil, vara de pesca, carne (com os animais da Fase 4).
- Visual: mão anatômica (segurando e vazia), ferramentas e fogueira realistas feitas no Blender (seção 3c).

**Fase 3 — Construção**
`BuildingSystem` com peças modulares (fundação, parede, telhado, cama, baú, bancada),
fantasma verde/vermelho para posição válida, encaixe em grade, consumo de materiais,
salvamento das estruturas.

**Fase 4 — Mundo vivo**
`TimeSystem` (ciclo dia/noite movendo o sol e cores do céu), `WeatherSystem` (chuva com
partículas leves, neblina, temperatura), `AnimalSystem` com máquinas de estados simples
(vagar, fugir, atacar) e pooling; caranguejos, javalis, pássaros, peixes; pesca.

**Fase 5 — Exploração**
Jangada, ilhotas secundárias geradas pela mesma Seed, naufrágios com loot, cavernas
pequenas em encostas, estruturas abandonadas, recursos raros por região.

**Fase 6 — Polimento**
Sons ambientes e de coleta, partículas, animações, ajustes de balanceamento,
perfilamento e correção de bugs.

## 6. Parâmetros fáceis de ajustar

| O quê | Onde |
|---|---|
| Tamanho do mundo / chunks | `WorldGenerator.CHUNKS_PER_SIDE`, `CHUNK_CELLS`, `CELL` |
| Tamanho das ilhas | `WorldGenerator.setup()` → `island_radius` |
| Densidade de cada recurso por bioma | `ResourceSpawner.table_for()` |
| Golpes e drops | `ResourceDefs.DEFS` |
| Velocidades do jogador | constantes em `PlayerController` |
| Raio de física ativa | `ChunkManager.TERRAIN_ACTIVE_RADIUS`, `RESOURCE_ACTIVE_RADIUS` |
