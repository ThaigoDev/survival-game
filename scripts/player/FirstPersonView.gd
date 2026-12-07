class_name FirstPersonView
extends Node3D
## Braço e item em primeira pessoa. Mostra o item selecionado na barra de atalhos
## na mão (ferramentas, comida, pedra, galho...) e anima: balanço ao andar,
## golpe, comer/beber e posicionar.

## Braços: "Fists (2025)" de 1Matzh (CC BY 4.0), posados no Blender (tools/blender/build_fp_arms.py).
## fp_arm_idle.glb (braço direito relaxado) já está no espaço da câmera; fp_arm_grip.glb está no espaço da pegada
## (cabo no eixo Y, centro da mão fechada na origem).
## Poses no espaço da câmera (conferidas renderizando no Blender: tools/blender/render_fp.py)
const POSE_TOOL := {"pos": Vector3(0.14, -0.15, -0.30), "rot": Vector3(-25.0, 25.0, -10.0)}
const POSE_FIST := {"pos": Vector3(0.08, -0.07, -0.02), "rot": Vector3(-6.0, -15.0, 8.0)}
const POSE_ITEM := {"pos": Vector3(0.14, -0.16, -0.29), "rot": Vector3(-20.0, 30.0, -10.0)}

## item -> [arquivo/gerador, escala, deslocamento na mão, rotação (graus)]
const HELD := {
	"axe_stone": ["prop:tool_axe.glb", 1.0, Vector3.ZERO, Vector3(0.0, 50.0, 0.0)],
	"pickaxe_stone": ["prop:tool_pickaxe.glb", 1.0, Vector3.ZERO, Vector3(0.0, 50.0, 0.0)],
	"spear_stone": ["prop:tool_spear.glb", 1.0, Vector3(0.0, -0.40, 0.0), Vector3.ZERO],
	"branch": ["prop:stick.glb", 1.0, Vector3.ZERO, Vector3.ZERO],
	"wood": ["plant:log_fallen.glb", 0.045, Vector3.ZERO, Vector3(0.0, 0.0, 90.0)],
	"stone": ["res:stone", 1.0, Vector3.ZERO, Vector3.ZERO],
	"berries": ["prop:berry_bush.glb", 0.0, Vector3.ZERO, Vector3.ZERO],
	"mushroom": ["prop:mushroom_0.glb", 0.32, Vector3(0.0, 0.02, 0.0), Vector3.ZERO],
	"mushroom_cooked": ["prop:mushroom_1.glb", 0.3, Vector3(0.0, 0.02, 0.0), Vector3.ZERO],
}

var arm: Node3D
var _arm_mesh: MeshInstance3D
var _hand_grip: ArrayMesh      # braço direito, mão fechada em volta de um cabo (ferramentas e itens)
var _hand_relaxed: ArrayMesh   # braço direito relaxado, mão vazia
var _held: MeshInstance3D
var _held_id := ""
var _pose: Dictionary = POSE_FIST
var _bob_time := 0.0
var _bob := Vector3.ZERO
var _action_tween: Tween
var _action_offset := Vector3.ZERO   # deslocamento animado (golpe/comer)
var _action_rot := Vector3.ZERO


func _ready() -> void:
	arm = Node3D.new()
	add_child(arm)
	_arm_mesh = MeshInstance3D.new()
	_hand_grip = PropLibrary.get_mesh("fp_arm_grip.glb")
	_hand_relaxed = PropLibrary.get_mesh("fp_arm_idle.glb")
	if _hand_relaxed == null:
		_hand_relaxed = _hand_grip
	_arm_mesh.mesh = _hand_relaxed
	_arm_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(_arm_mesh)
	_held = MeshInstance3D.new()
	_held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(_held)
	_apply_pose()


## Troca o item mostrado na mão ("" = mão vazia).
func set_held_item(id: String) -> void:
	if id == _held_id:
		return
	_held_id = id
	_held.mesh = null
	_held.transform = Transform3D.IDENTITY
	_pose = POSE_FIST
	if HELD.has(id):
		var def: Array = HELD[id]
		var src := str(def[0])
		var scale: float = def[1]
		if src.begins_with("prop:") and scale > 0.0:
			_held.mesh = PropLibrary.get_mesh(src.substr(5))
		elif src.begins_with("plant:"):
			_held.mesh = PlantLibrary.get_mesh(src.substr(6), "oak")
		elif src == "res:stone":
			_held.mesh = TexturedModels.get_mesh("rocks/rock_02.obj", Vector3.ONE * 0.0009, "rock")
		elif id == "berries":
			_held.mesh = _berry_cluster()
			scale = 1.0
		var rot: Vector3 = def[3]
		var basis := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
		_held.transform = Transform3D(basis.scaled(Vector3.ONE * scale), def[2])
		_pose = POSE_TOOL if ItemDB.kind(id) == "tool" else POSE_ITEM
	if _arm_mesh != null:
		_arm_mesh.mesh = _hand_grip if HELD.has(id) else _hand_relaxed
	_apply_pose()


func update_motion(delta: float, walking: bool, sprinting: bool) -> void:
	if walking:
		_bob_time += delta * (10.0 if sprinting else 7.0)
		var amp := 1.6 if sprinting else 1.0
		_bob = Vector3(cos(_bob_time) * 0.008 * amp, absf(sin(_bob_time)) * 0.012 * amp, 0.0)
	else:
		_bob_time += delta * 1.2
		_bob = _bob.lerp(Vector3(0.0, sin(_bob_time) * 0.003, 0.0), minf(delta * 5.0, 1.0))
	_apply_pose()


func _apply_pose() -> void:
	if arm == null:
		return
	var r: Vector3 = _pose["rot"] + _action_rot
	# mesma ordem da prévia: Y * X * Z
	var basis := Basis(Vector3.UP, deg_to_rad(r.y)) * Basis(Vector3.RIGHT, deg_to_rad(r.x)) * Basis(Vector3.BACK, deg_to_rad(r.z))
	arm.transform = Transform3D(basis, _pose["pos"] + _bob + _action_offset)


# --- Animações -----------------------------------------------------------------

## Golpe com ferramenta (ou soco/coleta com a mão).
func swing() -> void:
	var tool := ItemDB.kind(_held_id) == "tool"
	_animate([
		[Vector3(0.0, 0.03, 0.04), Vector3(28.0, 0.0, 8.0) if tool else Vector3(15.0, 0.0, 0.0), 0.09],
		[Vector3(-0.03, -0.05, -0.08), Vector3(-55.0, -10.0, -10.0) if tool else Vector3(-25.0, 0.0, 0.0), 0.1],
		[Vector3.ZERO, Vector3.ZERO, 0.22],
	])


## Levar à boca (comer/beber).
func eat() -> void:
	_animate([
		[Vector3(-0.12, 0.08, 0.06), Vector3(30.0, -25.0, 10.0), 0.2],
		[Vector3(-0.12, 0.09, 0.07), Vector3(36.0, -25.0, 14.0), 0.35],
		[Vector3.ZERO, Vector3.ZERO, 0.25],
	])


## Beber água com a mão (abaixa o braço em concha).
func scoop() -> void:
	_animate([
		[Vector3(-0.05, -0.12, -0.05), Vector3(-40.0, 0.0, 0.0), 0.2],
		[Vector3(-0.1, 0.06, 0.05), Vector3(30.0, -20.0, 10.0), 0.25],
		[Vector3.ZERO, Vector3.ZERO, 0.3],
	])


func _animate(keys: Array) -> void:
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	_action_tween = create_tween()
	var prev_pos := _action_offset
	var prev_rot := _action_rot
	for k in keys:
		var to_pos: Vector3 = k[0]
		var to_rot: Vector3 = k[1]
		_action_tween.tween_method(_set_action.bind(prev_pos, prev_rot, to_pos, to_rot), 0.0, 1.0, float(k[2])) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		prev_pos = to_pos
		prev_rot = to_rot


func _set_action(t: float, from_pos: Vector3, from_rot: Vector3, to_pos: Vector3, to_rot: Vector3) -> void:
	_action_offset = from_pos.lerp(to_pos, t)
	_action_rot = from_rot.lerp(to_rot, t)
	_apply_pose()


## Cacho de frutinhas vermelhas (malha simples gerada aqui).
func _berry_cluster() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var sphere := SphereMesh.new()
	sphere.radius = 0.012
	sphere.height = 0.024
	sphere.radial_segments = 8
	sphere.rings = 4
	for i in 9:
		var p := Vector3(rng.randf_range(-0.018, 0.018), 0.035 + rng.randf_range(0.0, 0.02), rng.randf_range(-0.03, -0.005))
		st.append_from(sphere, 0, Transform3D(Basis(), p))
	var mesh := st.commit()
	mesh.surface_set_material(0, PropLibrary.material_for("berries"))
	return mesh
