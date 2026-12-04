# Lost Island — Survival procedural (Godot 4)

Jogo de sobrevivência em primeira pessoa numa ilha deserta gerada proceduralmente.
Visual de **floresta temperada no estilo Rising World**: árvores de copa cheia (carvalho,
faia, bétula, abeto e pinheiro) com vento, grama e flores em tufos, samambaias, arbustos,
terreno com 6 materiais PBR (grama, terra, solo úmido, cascalho, rocha, areia) e céu com
nuvens em movimento. Vegetação gerada pelo próprio projeto (`tools/`), texturas da Poly
Haven (CC0). Renderizador Forward+ com 3 níveis de qualidade.

**Status: Fase 1 + Fase 2 (sobrevivência, fabricação, ferramentas e fogueira).**

## Como abrir e jogar

1. Baixe a **Godot 4.3 ou mais nova** (versão padrão, *não* a .NET): https://godotengine.org/download
   (é um único executável, não precisa instalar).
2. Abra a Godot → **Importar** → selecione o arquivo `project.godot` desta pasta.
3. Na primeira abertura a Godot importa o projeto (alguns segundos).
4. Aperte **F5** (ou o botão ▶) para jogar.

Para gerar um executável `.exe`: *Projeto → Exportar → Adicionar… → Windows Desktop*
(a Godot pede para baixar os "export templates" na primeira vez).

## Controles

| Ação | Tecla |
|---|---|
| Mover | W A S D (ou setas) |
| Correr (gasta energia) | Shift |
| Pular / subir nadando | Espaço |
| Mergulhar | Ctrl ou C |
| Coletar, golpear, beber água, assar, posicionar | E ou botão esquerdo (segure para repetir) |
| Usar o item da barra (comer, posicionar fogueira) | F ou botão direito |
| Girar estrutura ao posicionar | R |
| Inventário e fabricação | Tab ou I |
| Barra de atalhos | 1–6 ou roda do mouse |
| Pausa / menu | Esc |

## Sobrevivência (Fase 2)

- **Vida, fome, sede, energia e temperatura** na HUD (canto inferior esquerdo).
- **Fome/sede** caem com o tempo (mais rápido correndo/nadando); zeradas, tiram vida.
- **Beber**: mire na água de um **lago** e aperte E (água do mar é salgada e dá sede).
- **Comer**: frutas silvestres (arbustos com frutinhas vermelhas), cogumelos (melhor
  assados na fogueira). Selecione na barra e aperte F/botão direito, ou "Comer" no inventário.
- **Energia**: correr, pular, nadar e golpear cansam; recupera descansando.
- **Temperatura**: a água esfria; perto da fogueira esquenta.
- **Queda alta** causa dano. Ao morrer, você acorda de novo na praia.

## Fabricação (Tab)

| Item | Materiais |
|---|---|
| Corda | 3 fibras |
| Machado de pedra (3× mais rápido em árvores) | 2 galhos, 2 pedras, 1 corda |
| Picareta de pedra (3× mais rápida em rochas, +pedra) | 2 galhos, 3 pedras, 1 corda |
| Lança de pedra | 3 galhos, 1 pedra, 1 corda |
| Fogueira (aquece e assa) | 4 galhos, 2 madeiras, 4 pedras |

Ferramentas aparecem na mão em primeira pessoa e têm durabilidade.

## O que já funciona

- **Mundo procedural real por Seed**: forma, tamanho e proporção da ilha, relevo (FBM),
  1–3 montanhas (ruído *ridged*), 1–3 lagos de água doce escavados no terreno, umidade
  e 8 biomas (praia, campo, floresta, floresta densa, área rochosa, montanha, margem de
  lago, oceano). A mesma Seed sempre recria exatamente a mesma ilha e os mesmos recursos.
- **Tela de criação**: nome do mundo, Seed digitada (número ou texto), Seed aleatória e
  **pré-visualização do mapa da ilha** antes de criar.
- **Terreno em chunks** (12×12 chunks de 64 m): malha low poly com cor por vértice,
  sombreamento flat, encostas íngremes viram rocha, mar profundo em resolução menor.
- **Água**: oceano com ondas, cor por profundidade e espuma na costa (sem depth texture);
  lagos com água doce; natação com flutuação e efeito subaquático.
- **Modelos 3D** (Kenney Nature Kit): 5 tipos de árvore, 4 de palmeira, 4 rochas,
  3 arbustos, pedras, galhos, além de grama, flores e cogumelos decorativos.
- **Recursos coletáveis** distribuídos por bioma: árvores, palmeiras, rochas, plantas
  fibrosas, galhos, pedras e cocos. Árvores e rochas aguentam vários golpes (com indicador
  de progresso), balançam ao ser atingidas e somem ao serem derrubadas.
- **Inventário** de 24 slots com pilhas, barra de atalhos de 6 slots, descrição dos itens,
  mover/juntar/trocar itens.
- **Saves**: salvar, continuar e carregar mundos; autosave a cada 2 minutos. O terreno é
  reconstruído pela Seed e só as alterações são gravadas.
- **Configurações**: sensibilidade do mouse, FOV, distância de visão, sombras e inversão do
  eixo Y (salvas e aplicadas na hora).

## Otimizações aplicadas

- Renderizador **Forward+**, com sombras, SSAO e névoa ajustáveis nas configurações.
- **MultiMesh (instancing)**: um draw call por variante de modelo por chunk; os modelos
  do Kenney são "assados" numa superfície só, com as cores dos materiais viradas cor de vértice.
- Grama e flores decorativas somem a partir de ~55 m e não têm colisão.
- Colisões de recursos sem um nó por objeto (*shape owners*).
- **Física por chunk**: só os chunks perto do jogador têm colisão ativa.
- **Visibility range** por chunk (culling por distância) + neblina escondendo a borda.
- Itens pequenos somem antes (70 m) e não projetam sombra.
- Sombras do sol limitadas a 70 m; nenhum script pesado rodando a cada frame
  (a checagem de chunks roda 4×/s e só age quando o jogador muda de chunk).

## Estrutura

```
project.godot
scenes/Main.tscn              cena raiz (só um Node com script)
shaders/water.gdshader
assets/models/nature/        modelos .glb do Kenney Nature Kit (CC0) + CREDITS.md
scripts/
  core/            GameState (autoload), ItemDB, SeedUtil
  main/            Main — troca entre menu e mundo
  world_generation WorldGenerator — Seed → alturas, lagos, biomas, spawn
  terrain/         TerrainChunk, ChunkManager
  resources/       ResourceDefs, ModelLibrary, ResourceMeshes, ResourceSpawner, ResourceChunk
  player/          PlayerController, PlayerInteraction
  inventory/       Inventory
  save/            SaveSystem
  world/           World (orquestrador), Water, EnvironmentSetup
  ui/              MainMenu, HUD, InventoryUI, PauseMenu, SettingsPanel,
                   LoadingScreen, SlotView, ItemIcon, UITheme
docs/ARQUITETURA.md          decisões técnicas e roteiro das próximas fases
```

Os saves ficam em `%APPDATA%\Godot\app_userdata\Lost Island\saves`.

## Próximas fases

Veja `docs/ARQUITETURA.md`. Resumo: **Fase 2** sobrevivência (fome, sede, vida, energia,
temperatura, crafting, fogueira, consumir cocos/água) → **Fase 3** construção →
**Fase 4** animais, pesca, clima e dia/noite → **Fase 5** jangada, naufrágios, cavernas →
**Fase 6** polimento (sons, efeitos, animações).
