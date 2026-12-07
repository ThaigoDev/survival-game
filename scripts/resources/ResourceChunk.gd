class_name ResourceChunk
extends Node3D
## Recursos e decoração de um chunk.
## Visual por MultiMesh (instancing: um draw call por variante de modelo por chunk)
## e colisão por "shape owners" em dois corpos estáticos, sem criar um nó por
## árvore/pedra. A física só fica ativa perto do jogador.

const LAYER_SOLID := 2
const LAYER_PICKUP := 4
const NEAR_DISTANCE := 70.0
const DECOR_DISTANCE := 50.0
## a partir desta distância (do centro do chunk) as árvores usam a versão simplificada
const LOD_DISTANCE := 95.0
## tipos cuja malha usa a cor de vértice para vento/oclusão (sem tinta por instância)
const PLANT_TYPES := ["tree", "conifer", "bush", "fern", "branch", "log", "berry_bush", "mushroom", "grass", "flowers", "undergrowth"]

var coord := Vector2i.ZERO
var entries: Array[Dictionary] = []

var _multimeshes: Dictionary = {}   # "tipo:variante" -> Array[MultiMesh] (perto e, se houver, LOD)
var _instances: Dictionary = {}     # "tipo:variante" -> MultiMeshInstance3D (perto)
var _lod_instances: Dictionary = {} # "tipo:variante" -> MultiMeshInstance3D (longe)
var _decor_instances: Array[MultiMeshInstance3D] = []
var _solid_body: StaticBody3D
var _pickup_body: StaticBody3D
var _solid_owners: Dictionary = {}  # owner_id -> índice em entries
var _pickup_owners: Dictionary = {}
var _tweens: Dictionary = {}        # índice -> Tween
var _physics_active := false


func build(chunk_coord: Vector2i, spawns: Array[Dictionary], decor: Array[Dictionary], harvested: Dictionary) -> void:
	coord = chunk_coord
	# o nó fica no centro do chunk: as distâncias de visibilidade passam a valer por chunk
	position = Vector3(
		(chunk_coord.x + 0.5) * WorldGenerator.CHUNK_SIZE - WorldGenerator.HALF, 0.0,
		(chunk_coord.y + 0.5) * WorldGenerator.CHUNK_SIZE - WorldGenerator.HALF)
	_solid_body = _make_body(LAYER_SOLID)
	_pickup_body = _make_body(LAYER_PICKUP)
	_build_resources(spawns, harvested)
	_build_decor(decor)


func _build_resources(spawns: Array[Dictionary], harvested: Dictionary) -> void:
	# 1) conta instâncias por tipo:variante
	var counts: Dictionary = {}
	for s in spawns:
		var rid := int(s["id"])
		if harvested.has(rid):
			continue
		var t: String = s["type"]
		var key := "%s:%d" % [t, ResourceDefs.variant_for(t, rid)]
		counts[key] = int(counts.get(key, 0)) + 1

	# 2) cria um MultiMesh por chave (+ um de LOD para árvores)
	for key in counts.keys():
		var parts: PackedStringArray = str(key).split(":")
		var t := parts[0]
		var variant := int(parts[1])
		var def := ResourceDefs.get_def(t)
		var tinted := not PLANT_TYPES.has(t)
		var mmi := _make_multimesh(ResourceDefs.mesh_for(t, variant), int(counts[key]), bool(def["far"]), tinted)
		var list: Array[MultiMesh] = [mmi.multimesh]
		_instances[key] = mmi
		if ResourceDefs.has_lod(t, variant):
			var far := _make_multimesh(ResourceDefs.mesh_for(t, variant, true), int(counts[key]), true, tinted)
			list.append(far.multimesh)
			_lod_instances[key] = far
		_multimeshes[key] = list
		counts[key] = 0

	# 3) preenche instâncias e colisões
	for s in spawns:
		var rid := int(s["id"])
		if harvested.has(rid):
			continue
		var t: String = s["type"]
		var def := ResourceDefs.get_def(t)
		var key := "%s:%d" % [t, ResourceDefs.variant_for(t, rid)]
		var inst: int = counts[key]
		counts[key] = inst + 1
		var pos: Vector3 = s["pos"] - position  # coordenadas locais do chunk
		var rot: float = s["rot"]
		var variant := ResourceDefs.variant_for(t, rid)
		var scl: float = float(s["scale"]) * ResourceDefs.model_scale(t, variant)
		var basis := Basis(Vector3.UP, rot)
		var xf := Transform3D(basis.scaled(Vector3.ONE * scl), pos)
		var mms: Array[MultiMesh] = _multimeshes[key]
		for mmx in mms:
			mmx.set_instance_transform(inst, xf)
			if mmx.use_colors:
				mmx.set_instance_color(inst, _tint(rid))
		var mm: MultiMesh = mms[0]

		var solid: bool = def["solid"]
		var body := _solid_body if solid else _pickup_body
		var aabb := mm.mesh.get_aabb()
		var shape_xf := Transform3D(basis, pos)
		var owner_id := body.create_shape_owner(body)
		if str(def["shape"]) == "trunk":
			var cyl := CylinderShape3D.new()
			cyl.radius = float(def.get("trunk_r", 0.38)) * scl
			cyl.height = maxf(aabb.size.y * 0.5 * scl, 1.5)
			body.shape_owner_add_shape(owner_id, cyl)
			shape_xf.origin += Vector3(0.0, cyl.height * 0.5, 0.0)
		else:
			var box := BoxShape3D.new()
			var size := aabb.size * scl
			if solid:
				size *= 0.85
			else:
				# itens pequenos: alvo mínimo maior, mais fácil de mirar
				size = Vector3(maxf(size.x, 0.55), maxf(size.y, 0.45), maxf(size.z, 0.55))
			box.size = size
			body.shape_owner_add_shape(owner_id, box)
			shape_xf.origin += basis * (aabb.get_center() * scl)
		body.shape_owner_set_transform(owner_id, shape_xf)

		var index := entries.size()
		if solid:
			_solid_owners[owner_id] = index
		else:
			_pickup_owners[owner_id] = index
		entries.append({
			"id": rid, "type": t, "key": key, "xf": xf, "inst": inst, "owner": owner_id,
			"solid": solid, "hp": int(def["hits"]), "alive": true,
		})


func _build_decor(decor: Array[Dictionary]) -> void:
	var groups: Dictionary = {}
	for d in decor:
		var key := "%s:%d" % [d["type"], int(d["variant"])]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(d)
	for key in groups.keys():
		var parts: PackedStringArray = str(key).split(":")
		var list: Array = groups[key]
		var variant := int(parts[1])
		var extra := ResourceDefs.model_scale(parts[0], variant)
		var mmi := _make_multimesh(ResourceDefs.mesh_for(parts[0], variant), list.size(), false, false)
		for i in list.size():
			var d: Dictionary = list[i]
			var pos: Vector3 = d["pos"] - position
			var xf := Transform3D(Basis(Vector3.UP, float(d["rot"])).scaled(Vector3.ONE * float(d["scale"]) * extra), pos)
			mmi.multimesh.set_instance_transform(i, xf)
		_decor_instances.append(mmi)


func _make_multimesh(mesh: Mesh, count: int, casts_shadow: bool, tinted: bool = true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = tinted
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


## Pequena variação de tom por instância (deixa florestas menos repetitivas).
static func _tint(seed_value: int) -> Color:
	var h := float(absi(seed_value * 2246822519) % 1000) / 1000.0
	var v := 0.88 + h * 0.2
	return Color(v, v + (h - 0.5) * 0.06, v * 0.97, 1.0)


func _make_body(layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	b.set_meta("resource_chunk", self)
	return b


# --- Interação ---------------------------------------------------------------

func entry_index_from_hit(body: Object, shape_index: int) -> int:
	var sb := body as StaticBody3D
	if sb == null:
		return -1
	var owner_id := sb.shape_find_owner(shape_index)
	var map := _solid_owners if sb == _solid_body else _pickup_owners
	return int(map.get(owner_id, -1))


func is_alive(index: int) -> bool:
	return index >= 0 and index < entries.size() and bool(entries[index]["alive"])


## Aplica um golpe. Retorna true se o recurso foi destruído/coletado.
func hit(index: int, power: int) -> bool:
	if not is_alive(index):
		return false
	var e: Dictionary = entries[index]
	e["hp"] = int(e["hp"]) - power
	if int(e["hp"]) <= 0:
		_remove(index)
		return true
	_animate(index, _apply_shake, 1.0, 0.0, 0.3)
	return false


func _remove(index: int) -> void:
	var e: Dictionary = entries[index]
	e["alive"] = false
	var body := _solid_body if bool(e["solid"]) else _pickup_body
	body.shape_owner_set_disabled(int(e["owner"]), true)
	_animate(index, _apply_scale, 1.0, 0.001, 0.25)


func _animate(index: int, method: Callable, from: float, to: float, duration: float) -> void:
	if _tweens.has(index):
		var old: Tween = _tweens[index]
		if old.is_valid():
			old.kill()
	var tw := create_tween()
	tw.tween_method(method.bind(index), from, to, duration)
	_tweens[index] = tw


func _apply_shake(amount: float, index: int) -> void:
	var e: Dictionary = entries[index]
	var base: Transform3D = e["xf"]
	var tilt := Basis(Vector3.RIGHT, sin(amount * 22.0) * 0.05 * amount)
	for mm in _multimeshes[e["key"]]:
		(mm as MultiMesh).set_instance_transform(int(e["inst"]), Transform3D(tilt * base.basis, base.origin))


func _apply_scale(factor: float, index: int) -> void:
	var e: Dictionary = entries[index]
	var base: Transform3D = e["xf"]
	for mm in _multimeshes[e["key"]]:
		(mm as MultiMesh).set_instance_transform(int(e["inst"]), Transform3D(base.basis.scaled(Vector3.ONE * factor), base.origin))


# --- Otimização ----------------------------------------------------------------

func set_physics_active(active: bool) -> void:
	if active == _physics_active:
		return
	_physics_active = active
	if active:
		add_child(_solid_body)
		add_child(_pickup_body)
	else:
		remove_child(_solid_body)
		remove_child(_pickup_body)


func set_view_distance(distance: float, decor_distance: float) -> void:
	for key in _instances.keys():
		var mmi: MultiMeshInstance3D = _instances[key]
		var t := str(key).split(":")[0]
		var far: bool = ResourceDefs.get_def(t)["far"]
		if _lod_instances.has(key):
			# perto: modelo completo; longe: versão simplificada, com transição suave
			mmi.visibility_range_end = LOD_DISTANCE
			mmi.visibility_range_end_margin = 12.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			var lod: MultiMeshInstance3D = _lod_instances[key]
			lod.visibility_range_begin = LOD_DISTANCE
			lod.visibility_range_begin_margin = 12.0
			lod.visibility_range_end = distance + 40.0
			lod.visibility_range_end_margin = 10.0
			lod.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		else:
			mmi.visibility_range_end = distance + 40.0 if far else minf(NEAR_DISTANCE, distance) + 40.0
			mmi.visibility_range_end_margin = 10.0
	# a grama some sozinha no shader (fade); o +45 cobre o raio do chunk
	for mmi in _decor_instances:
		mmi.visibility_range_end = minf(decor_distance, distance) + 45.0
		mmi.visibility_range_end_margin = 5.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for b in [_solid_body, _pickup_body]:
			if is_instance_valid(b) and b.get_parent() == null:
				b.free()
