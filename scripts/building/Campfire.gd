class_name Campfire
extends Node3D
## Fogueira posicionada pelo jogador: fogo e fumaça (partículas leves), luz tremulante,
## aquece quem está perto e assa alimentos (um por vez).

const COOK_TIME := 5.0
const WARM_RADIUS := 6.0

signal cooked(item_id: String)

var structure_type := "campfire"
var body: StaticBody3D
var _light: OmniLight3D
var _cooking := ""
var _cook_left := 0.0
var _time := 0.0


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = PropLibrary.get_mesh("campfire.glb")
	add_child(mi)

	body = StaticBody3D.new()
	body.collision_layer = ResourceChunk.LAYER_SOLID
	body.collision_mask = 0
	body.set_meta("structure", self)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.6
	shape.height = 0.5
	col.shape = shape
	col.position.y = 0.25
	body.add_child(col)
	add_child(body)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.58, 0.28)
	_light.light_energy = 2.2
	_light.omni_range = 9.0
	_light.position = Vector3(0.0, 0.6, 0.0)
	add_child(_light)

	add_child(_make_flames())
	add_child(_make_smoke())


func _process(delta: float) -> void:
	_time += delta
	# tremulação barata da luz
	_light.light_energy = 2.0 + sin(_time * 11.0) * 0.25 + sin(_time * 23.7) * 0.15
	if _cooking != "":
		_cook_left -= delta
		if _cook_left <= 0.0:
			var done := str(ItemDB.get_item(_cooking).get("cooks_into", ""))
			_cooking = ""
			if done != "":
				cooked.emit(done)


func is_cooking() -> bool:
	return _cooking != ""


func cook_progress() -> float:
	return 1.0 - _cook_left / COOK_TIME if _cooking != "" else 0.0


func start_cooking(item_id: String) -> bool:
	if _cooking != "" or not ItemDB.get_item(item_id).has("cooks_into"):
		return false
	_cooking = item_id
	_cook_left = COOK_TIME
	return true


## 0..1: quanto calor chega no ponto (1 colado ao fogo, 0 fora do raio).
func warmth_at(p: Vector3) -> float:
	var d := p.distance_to(global_position)
	return clampf(1.0 - (d - 1.2) / (WARM_RADIUS - 1.2), 0.0, 1.0)


func _soft_sprite(c0: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, Color(c0.r, c0.g, c0.b, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	return tex


func _make_flames() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 28
	p.lifetime = 0.75
	p.position = Vector3(0.0, 0.12, 0.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.14
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 10.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0.0, 0.5, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.15))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 0.85, 0.4, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.6, 0.1, 0.02, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.42)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_sprite(Color(1, 1, 1, 1))
	mat.albedo_color = Color(1.6, 1.2, 0.9)
	quad.material = mat
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _make_smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 10
	p.lifetime = 3.2
	p.position = Vector3(0.0, 0.5, 0.0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 15.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0.15, 0.25, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.3))
	curve.add_point(Vector2(1.0, 1.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.45, 0.45, 0.45, 0.35))
	ramp.set_color(1, Color(0.6, 0.6, 0.6, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_sprite(Color(1, 1, 1, 1))
	quad.material = mat
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
