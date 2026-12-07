class_name ResourceDefs
## Tipos de recursos do mundo: quantos golpes aguentam, o que dropam e quais
## modelos 3D usam. Para um recurso novo: adicionar aqui (com seus modelos) e
## incluir na tabela de biomas do ResourceSpawner.
##
## hits   : golpes necessários (mão nua = 1 de dano por golpe)
## solid  : bloqueia a passagem do jogador
## far    : visível de longe (árvores/rochas) ou só de perto (itens pequenos)
## models : variantes [arquivo, escala, espécie/material, arquivo LOD (opcional)]
##          "plant:..." -> vegetação gerada (PlantLibrary), com versão LOD para longe
##          "grass:..." -> tufo de grama/flores com a textura indicada
##          .obj        -> modelo texturizado (TexturedModels, ex.: rochas)
##          .glb        -> modelo do Kenney com cores assadas (ModelLibrary)
##          vazio       -> malha procedural (ResourceMeshes)
## shape  : "trunk" (cilindro no tronco, raio trunk_r) ou "box" (caixa do tamanho do modelo)

const DEFS := {
	"tree": {"name": "Árvore", "verb": "Cortar", "hits": 7, "solid": true, "far": true, "shape": "trunk", "trunk_r": 0.3,
		"drops": {"wood": 4, "branch": 2, "leaves": 2},
		"models": [
			["plant:oak_0.glb", 1.0, "oak", "oak_0_lod.glb"], ["plant:oak_1.glb", 1.0, "maple", "oak_1_lod.glb"],
			["plant:beech_0.glb", 1.0, "ash", "beech_0_lod.glb"], ["plant:beech_1.glb", 1.0, "maple", "beech_1_lod.glb"],
			["plant:birch_0.glb", 1.0, "birch", "birch_0_lod.glb"], ["plant:birch_1.glb", 1.0, "birch", "birch_1_lod.glb"]]},
	"conifer": {"name": "Pinheiro", "verb": "Cortar", "hits": 7, "solid": true, "far": true, "shape": "trunk", "trunk_r": 0.3,
		"drops": {"wood": 4, "branch": 2},
		"models": [
			["plant:spruce_0.glb", 1.0, "fir", "spruce_0_lod.glb"], ["plant:spruce_1.glb", 1.0, "fir", "spruce_1_lod.glb"],
			["plant:pine_0.glb", 1.0, "pine", "pine_0_lod.glb"], ["plant:pine_1.glb", 1.0, "pine", "pine_1_lod.glb"]]},
	"boulder": {"name": "Rocha", "verb": "Quebrar", "hits": 7, "solid": true, "far": true, "shape": "box",
		"drops": {"stone": 4},
		"models": [["rocks/rock_02.obj", Vector3(0.022, 0.022, 0.022), "rock"],
			["rocks/rock_02.obj", Vector3(0.027, 0.016, 0.021), "rock"],
			["rocks/rock_02.obj", Vector3(0.017, 0.03, 0.019), "rock"]]},
	"bush": {"name": "Arbusto", "verb": "Colher", "hits": 1, "solid": false, "far": false, "shape": "box",
		"drops": {"leaves": 2, "branch": 1, "fiber": 1},
		"models": [["plant:bush_0.glb", 1.0, "bush"], ["plant:bush_1.glb", 1.0, "bush"]]},
	"berry_bush": {"name": "Arbusto de frutas", "verb": "Colher", "hits": 1, "solid": false, "far": false, "shape": "box",
		"drops": {"berries": 4, "leaves": 1},
		"models": [["prop:berry_bush.glb", 1.0, "bush"], ["prop:berry_bush.glb", 0.8, "bush"]]},
	"mushroom": {"name": "Cogumelos", "verb": "Pegar", "hits": 1, "solid": false, "far": false, "shape": "box",
		"drops": {"mushroom": 2},
		"models": [["prop:mushroom_0.glb", 1.2, "bush"], ["prop:mushroom_1.glb", 1.2, "bush"]]},
	"fern": {"name": "Samambaia", "verb": "Colher", "hits": 1, "solid": false, "far": false, "shape": "box",
		"drops": {"fiber": 2, "leaves": 1},
		"models": [["plant:fern_0.glb", 1.0, "fern"], ["plant:fern_1.glb", 1.0, "fern"]]},
	"branch": {"name": "Galho", "verb": "Pegar", "hits": 1, "solid": false, "far": false, "shape": "box",
		"drops": {"branch": 1},
		"models": [["plant:branch.glb", 1.0, "oak"]]},
	"log": {"name": "Tronco caído", "verb": "Cortar", "hits": 4, "solid": true, "far": true, "shape": "box",
		"drops": {"wood": 3, "branch": 1},
		"models": [["plant:log_fallen.glb", 1.0, "oak"], ["plant:log_fallen.glb", 0.8, "beech"]]},
	"stone": {"name": "Pedra", "verb": "Pegar", "hits": 1, "solid": false, "far": false, "shape": "box",
		"drops": {"stone": 1},
		"models": [["rocks/rock_02.obj", Vector3(0.0045, 0.004, 0.0045), "rock"],
			["rocks/rock_02.obj", Vector3(0.005, 0.003, 0.004), "rock"]]},
	"coconut": {"name": "Coco", "verb": "Pegar", "hits": 1, "solid": false, "far": false, "shape": "box",
		"drops": {"coconut": 1},
		"models": []},
}

## Decoração (sem colisão nem interação): as camadas baixas da floresta.
const DECOR := {
	"grass": [["grass:grass_short.png", 1.0], ["grass:grass_short.png", 1.25], ["grass:grass_tall.png", 1.3]],
	"flowers": [["grass:grass_yellow.png", 1.0], ["grass:grass_white.png", 1.0], ["grass:grass_wild.png", 1.1]],
	"undergrowth": [["plant:fern_0.glb", 1.0, "fern"], ["plant:fern_1.glb", 1.0, "fern"], ["plant:bush_0.glb", 0.8, "bush"]],
}


static func get_def(type: String) -> Dictionary:
	return DEFS.get(type, {})


static func _models(type: String) -> Array:
	if DEFS.has(type):
		return DEFS[type]["models"]
	return DECOR.get(type, [])


static func variant_count(type: String) -> int:
	return maxi(_models(type).size(), 1)


## Variante estável a partir do ID do recurso (não altera a sequência aleatória).
static func variant_for(type: String, id: int) -> int:
	var count := variant_count(type)
	if count <= 1:
		return 0
	return ((id * 2654435761) >> 8) % count


## true se a variante tem uma versão simplificada para longe.
static func has_lod(type: String, variant: int) -> bool:
	var models := _models(type)
	if models.is_empty():
		return false
	var entry: Array = models[variant % models.size()]
	return entry.size() >= 4


static func mesh_for(type: String, variant: int, lod: bool = false) -> Mesh:
	var models := _models(type)
	if models.is_empty():
		return ResourceMeshes.get_mesh(type)
	var entry: Array = models[variant % models.size()]
	var path := str(entry[0])
	var mesh: Mesh = null
	if path.begins_with("plant:"):
		var file := str(entry[3]) if lod and entry.size() >= 4 else path.substr(6)
		mesh = PlantLibrary.get_mesh(file, str(entry[2]))
	elif path.begins_with("prop:"):
		mesh = PropLibrary.get_mesh(path.substr(5), str(entry[2]))
	elif path.begins_with("grass:"):
		mesh = PlantLibrary.get_grass_mesh(path.substr(6))
	else:
		var s = entry[1]
		var scale: Vector3 = s if s is Vector3 else Vector3.ONE * float(s)
		if path.ends_with(".obj"):
			mesh = TexturedModels.get_mesh(path, scale, str(entry[2]))
		else:
			mesh = ModelLibrary.get_mesh(path.get_file(), scale)
	if mesh == null:
		return ResourceMeshes.get_mesh("stone")  # reserva se o arquivo faltar
	return mesh


## Escala extra da variante (grama alta, arbusto menor...).
static func model_scale(type: String, variant: int) -> float:
	var models := _models(type)
	if models.is_empty():
		return 1.0
	var entry: Array = models[variant % models.size()]
	var path := str(entry[0])
	if entry.size() > 1 and (path.begins_with("plant:") or path.begins_with("grass:") or path.begins_with("prop:")):
		return float(entry[1])
	return 1.0
