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

- `strip_jpeg_meta.py <arquivos .jpg/.glb>` — remove EXIF/perfil ICC dos JPEGs (o Godot não carrega
  JPEG com o perfil ICC que o Blender grava). **Rode depois de exportar qualquer GLB/JPEG do Blender.**

## Blender (`tools/blender/`, `pip install bpy` — Blender 5.x como módulo Python)

Modelos realistas: peças em alta resolução com materiais procedurais, assadas (cor + normal map)
numa malha leve exportada em GLB com texturas JPEG embutidas.

- `handpose.py` — esqueleto da mão (falanges, polegar) e solver da pegada em volta do cabo (raio 17,5 mm).
- `build_fp_arms.py <fists.glb> <saida>` → `fp_arm_idle.glb` (braço direito relaxado, espaço da câmera) e
  `fp_arm_grip.glb` (braço direito com a mão fechada num cabo de 17,5 mm; cabo no eixo Y). Fonte:
  "Fists (2025)" de 1Matzh no Sketchfab (CC BY 4.0, baixe o GLB). O script congela a pose Idle e um
  solver gira as falanges (e o polegar) até envolverem o cabo sem atravessá-lo.
- `build_trees.py <various.glb> <models> <textures>` → árvores do jogo a partir do "Various Forest
  Assets Pack" de dariiiii (Sketchfab, CC BY 4.0): altura, base na origem, superfícies bark/leaves,
  cores de vento/oclusão, normais da copa e versão LOD.
- `build_hand.py` — mão procedural antiga (não usada mais).
- `build_props.py <saida> axe pickaxe spear campfire stick` → ferramentas com pedra lascada (interseção de
  planos = facetas de lascamento), cabo de galho entalhado, amarração de corda com 3 fios torcidos;
  fogueira com pedras quebradas, lenha com casca e ponta carbonizada, cinzas, gravetos e brasas
  (superfície `ash`, emissiva no jogo).
- `bakeutil.py` — materiais procedurais (madeira, casca, sílex, pedra, corda, cinzas, carvão) e o assar alto→baixo.
- `render_fp.py` — prévia da visão em primeira pessoa com a pose do jogo; `view_sheet.py`/`view_obj.py` — folhas de contato.
