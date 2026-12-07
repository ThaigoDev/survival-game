# Ferramentas de geração de assets

Scripts Python (numpy + Pillow) que geram a vegetação usada no jogo. Não são
necessários para jogar: os resultados já estão em `assets/`.

- `textures.py` → `assets/textures/foliage/*.png` (cachos de folhas, agulhas, grama, flores, samambaia)
- `plants.py` → `assets/models/trees/*.glb` (5 espécies de árvore × 2 variações + versões LOD,
  arbustos, samambaias, tufo de grama, galho e tronco caído)

Para regerar: `pip install numpy pillow` e `python textures.py` / `python plants.py`
(ajuste as pastas `OUT` no topo de cada arquivo).
- `props.py` → `assets/models/props/*.glb` (arbusto de frutas, cogumelos; `--legacy` regera as
  ferramentas/fogueira simples antigas). `fpview.py` renderiza uma prévia da visão em primeira pessoa.

## Blender (`tools/blender/`, `pip install bpy` — Blender 5.x como módulo Python)

Modelos realistas: peças em alta resolução com materiais procedurais, assadas (cor + normal map)
numa malha leve exportada em GLB com texturas JPEG embutidas.

- `handpose.py` — esqueleto da mão (falanges, polegar) e solver da pegada em volta do cabo (raio 17,5 mm).
- `build_hand.py <saida> grip|relaxed` → `fp_hand.glb` (segurando) e `fp_hand_relaxed.glb` (mão vazia):
  falanges, nós, palma com eminências tenar/hipotenar, tendões, unhas, antebraço; remesh de voxels,
  suavização, relevo de pele; ~11k triângulos, textura 1024².
- `build_props.py <saida> axe pickaxe spear campfire` → ferramentas com pedra lascada (interseção de
  planos = facetas de lascamento), cabo de galho entalhado, amarração de corda com 3 fios torcidos;
  fogueira com pedras quebradas, lenha com casca e ponta carbonizada, cinzas, gravetos e brasas
  (superfície `ash`, emissiva no jogo).
- `bakeutil.py` — materiais procedurais (madeira, casca, sílex, pedra, corda, cinzas, carvão) e o assar alto→baixo.
- `render_fp.py` — prévia da visão em primeira pessoa com a pose do jogo; `view_sheet.py`/`view_obj.py` — folhas de contato.
