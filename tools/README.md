# Ferramentas de geração de assets

Scripts Python (numpy + Pillow) que geram a vegetação usada no jogo. Não são
necessários para jogar: os resultados já estão em `assets/`.

- `textures.py` → `assets/textures/foliage/*.png` (cachos de folhas, agulhas, grama, flores, samambaia)
- `plants.py` → `assets/models/trees/*.glb` (5 espécies de árvore × 2 variações + versões LOD,
  arbustos, samambaias, tufo de grama, galho e tronco caído)

Para regerar: `pip install numpy pillow` e `python textures.py` / `python plants.py`
(ajuste as pastas `OUT` no topo de cada arquivo).
- `props.py` → `assets/models/props/*.glb` (braço em primeira pessoa, machado, picareta, lança,
  fogueira, arbusto de frutas, cogumelos). `fpview.py` renderiza uma prévia da visão em primeira pessoa.
