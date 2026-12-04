class_name StructureManager
extends Node3D
## Estruturas colocadas pelo jogador (por enquanto: fogueira) e o modo de posicionamento:
## um "fantasma" segue a mira, fica verde quando o local é válido e vermelho quando não.
## Na Fase 3 este sistema recebe abrigos, baús, bancadas etc.

signal cooked(item_id: String)

const PLACE_REACH := 5.0
const PLACEABLE := {"campfire": "campfire.glb"}

var structures: Array[Node3D] = []
var placing_item := ""
var placement_valid := false
var _ghost: MeshInstance3D
var _ghost_ok: StandardMaterial3D
var _ghost_bad: StandardMaterial3D
var _ghost_rot := 0.0


func _ready() -> void:
	_ghost_ok = _ghost_material(Color(0.3, 1.0, 0.4, 0.45))
	_ghost_bad = _ghost_material(Color(1.0, 0.25, 0.2, 0.45))


func _ghost_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	return m


func add_structure(type: String, pos: Vector3, rot: float) -> Node3D:
	var node: Node3D = null
	if type == "campfire":
		var fire := Campfire.new()
		fire.cooked.connect(func(id: String) -> void: cooked.emit(id))
		node = fire
	if node == null:
		return null
	node.position = pos
	node.rotation.y = rot
	add_child(node)
	structures.append(node)
	return node


## 0..1: calor das fogueiras no ponto.
func warmth_at(p: Vector3) -> float:
	var w := 0.0
	for s in structures:
		if s is Campfire:
			w = maxf(w, (s as Campfire).warmth_at(p))
	return w


# --- Posicionamento ---------------------------------------------------------------

func begin_placement(item_id: String) -> void:
	cancel_placement()
	if not PLACEABLE.has(item_id):
		return
	placing_item = item_id
	_ghost = MeshInstance3D.new()
	_ghost.mesh = PropLibrary.get_mesh(str(PLACEABLE[item_id]))
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.material_override = _ghost_bad
	add_child(_ghost)


func cancel_placement() -> void:
	placing_item = ""
	placement_valid = false
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null


func rotate_ghost(step: float) -> void:
	_ghost_rot = wrapf(_ghost_rot + step, 0.0, TAU)


## Atualiza o fantasma a partir da câmera. Retorna se a posição é válida.
func update_placement(camera: Camera3D, gen: WorldGenerator) -> bool:
	if _ghost == null:
		return false
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * PLACE_REACH, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_ghost.visible = false
		placement_valid = false
		return false
	var pos: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	_ghost.visible = true
	_ghost.global_position = pos
	_ghost.rotation = Vector3(0.0, _ghost_rot, 0.0)
	placement_valid = normal.y > 0.85 and pos.y > gen.water_level_at(pos.x, pos.z) + 0.1 and not _blocked(pos)
	_ghost.material_override = _ghost_ok if placement_valid else _ghost_bad
	return placement_valid


func ghost_transform() -> Transform3D:
	return _ghost.global_transform if _ghost != null else Transform3D.IDENTITY


## Algo sólido (árvore, rocha, outra estrutura) ocupa o lugar?
func _blocked(pos: Vector3) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = 0.7
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis(), pos + Vector3(0.0, 0.75, 0.0))
	params.collision_mask = ResourceChunk.LAYER_SOLID
	return not get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


# --- Save ------------------------------------------------------------------------

func to_data() -> Array:
	var out := []
	for s in structures:
		var t := "campfire" if s is Campfire else ""
		out.append({"type": t, "pos": [s.position.x, s.position.y, s.position.z], "rot": s.rotation.y})
	return out


func from_data(data: Array) -> void:
	for d in data:
		if d is Dictionary:
			var p: Array = d.get("pos", [0, 0, 0])
			if p.size() == 3:
				add_structure(str(d.get("type", "")), Vector3(float(p[0]), float(p[1]), float(p[2])), float(d.get("rot", 0.0)))
