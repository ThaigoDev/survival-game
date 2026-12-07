class_name PlayerController
extends CharacterBody3D
## Movimentação em primeira pessoa: andar, correr (gasta energia), pular, nadar,
## dano de queda e olhar com o mouse. O braço/ferramenta fica em FirstPersonView.

const WALK_SPEED := 4.5
const SPRINT_SPEED := 7.5
const SWIM_SPEED := 3.2
const JUMP_VELOCITY := 6.2        # ~1 m de altura com a gravidade do jogador
const JUMP_ENERGY := 6.0
const GRAVITY_UP := 2.0            # pulo firme (a gravidade padrão de 9,8 deixa o pulo "flutuando")
const GRAVITY_DOWN := 2.5          # desce mais rápido que sobe
const MAX_FALL_SPEED := 40.0
const COYOTE_TIME := 0.12          # ainda dá para pular logo após sair de uma borda
const JUMP_BUFFER := 0.12          # aperto do pulo um pouco antes de tocar o chão vale
const GROUND_ACCEL := 10.0
const AIR_ACCEL := 4.0
const WATER_ACCEL := 4.0
const EYE_HEIGHT := 1.62
const SWIM_DEPTH := 1.25
const FALL_SAFE_SPEED := 17.0      # ~6 m de queda sem dano
const FALL_DAMAGE_PER_MS := 4.5

const LAYER_PLAYER := 8

var world: GameWorld = null
var head: Node3D
var camera: Camera3D
var interaction: PlayerInteraction
var view: FirstPersonView
var input_enabled := true
var swimming := false
var underwater := false
var in_water := false
var sprinting := false
var moving := false

var _pitch := 0.0
var _gravity := 9.8
var _was_on_floor := true
var _fall_speed := 0.0
var _coyote := 0.0
var _jump_buffer := 0.0


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	collision_layer = LAYER_PLAYER
	collision_mask = 1 | ResourceChunk.LAYER_SOLID
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(50.0)

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = capsule
	col.position.y = 0.9
	add_child(col)

	head = Node3D.new()
	head.position.y = EYE_HEIGHT
	add_child(head)

	camera = Camera3D.new()
	camera.near = 0.04
	camera.far = 600.0
	head.add_child(camera)
	camera.make_current()

	interaction = PlayerInteraction.new()
	camera.add_child(interaction)
	interaction.add_exception(self)

	view = FirstPersonView.new()
	camera.add_child(view)


func setup(p_world: GameWorld, yaw: float, pitch: float) -> void:
	world = p_world
	interaction.world = p_world
	rotation.y = yaw
	_pitch = pitch
	head.rotation_degrees.x = _pitch


func get_pitch() -> float:
	return _pitch


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = GameState.settings["mouse_sensitivity"]
		var invert := -1.0 if bool(GameState.settings["invert_y"]) else 1.0
		rotate_y(deg_to_rad(-motion.relative.x * sens))
		_pitch = clampf(_pitch - motion.relative.y * sens * invert, -88.0, 88.0)
		head.rotation_degrees.x = _pitch


func _physics_process(delta: float) -> void:
	if world == null or world.survival == null:
		return
	var water_level := _water_level()
	var depth := water_level - global_position.y
	swimming = depth > SWIM_DEPTH
	in_water = depth > 0.6
	underwater = camera.global_position.y < water_level - 0.05

	var can_act := input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not world.survival.dead
	var input_dir := Vector2.ZERO
	if can_act:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	moving = input_dir.length() > 0.1
	sprinting = can_act and moving and Input.is_action_pressed("sprint") and world.survival.can_sprint() and is_on_floor()
	var wish := transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	wish.y = 0.0

	if swimming:
		_swim(delta, wish, water_level, can_act)
	else:
		_walk(delta, wish, depth, can_act)

	var vy_before := velocity.y
	move_and_slide()
	_check_fall(vy_before)
	_keep_inside_world()
	view.update_motion(delta, moving and is_on_floor(), sprinting)

	if can_act and Input.is_action_pressed("interact"):
		world.primary_action()


func _walk(delta: float, wish: Vector3, depth: float, can_act: bool) -> void:
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	if depth > 0.3:
		speed *= 0.65  # água rasa atrasa
	if world.survival.energy < 10.0:
		speed *= 0.8   # exausto
	if is_on_floor():
		_coyote = COYOTE_TIME
	else:
		_coyote -= delta
	if can_act and Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer -= delta
	if _jump_buffer > 0.0 and _coyote > 0.0 and world.survival.energy > JUMP_ENERGY:
		velocity.y = JUMP_VELOCITY
		world.survival.energy -= JUMP_ENERGY
		_jump_buffer = 0.0
		_coyote = 0.0
	elif not is_on_floor():
		var g_scale := GRAVITY_UP if velocity.y > 0.0 else GRAVITY_DOWN
		# soltar o botão no meio da subida encurta o pulo
		if velocity.y > 0.0 and not Input.is_action_pressed("jump"):
			g_scale = GRAVITY_DOWN * 1.3
		velocity.y = maxf(velocity.y - _gravity * g_scale * delta, -MAX_FALL_SPEED)
	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	velocity.x = move_toward(velocity.x, wish.x * speed, accel * speed * delta)
	velocity.z = move_toward(velocity.z, wish.z * speed, accel * speed * delta)


func _swim(delta: float, wish: Vector3, water_level: float, can_act: bool) -> void:
	var target_y := 0.0
	if can_act and Input.is_action_pressed("jump"):
		target_y = SWIM_SPEED * 0.8
	elif can_act and Input.is_action_pressed("dive"):
		target_y = -SWIM_SPEED * 0.8
	else:
		# flutuação: mantém os olhos um pouco acima da superfície
		var head_depth := water_level - (global_position.y + EYE_HEIGHT)
		target_y = clampf((head_depth + 0.25) * 2.0, -1.0, 1.5)
	velocity.y = move_toward(velocity.y, target_y, 6.0 * delta)
	var speed := SWIM_SPEED * (0.6 if world.survival.energy < 5.0 else 1.0)
	velocity.x = move_toward(velocity.x, wish.x * speed, WATER_ACCEL * speed * delta)
	velocity.z = move_toward(velocity.z, wish.z * speed, WATER_ACCEL * speed * delta)


## Dano de queda: ao tocar o chão vindo rápido demais.
func _check_fall(vy_before: float) -> void:
	var on_floor := is_on_floor()
	if not on_floor:
		_fall_speed = maxf(_fall_speed, -vy_before)
	elif not _was_on_floor:
		if _fall_speed > FALL_SAFE_SPEED and not in_water:
			world.survival.apply_damage((_fall_speed - FALL_SAFE_SPEED) * FALL_DAMAGE_PER_MS)
		_fall_speed = 0.0
	_was_on_floor = on_floor


func _water_level() -> float:
	if world != null and world.generator != null:
		return world.generator.water_level_at(global_position.x, global_position.z)
	return WorldGenerator.WATER_LEVEL


func _keep_inside_world() -> void:
	var limit := WorldGenerator.HALF - 4.0
	var p := global_position
	if absf(p.x) > limit or absf(p.z) > limit:
		p.x = clampf(p.x, -limit, limit)
		p.z = clampf(p.z, -limit, limit)
		global_position = p
	if p.y < -60.0 and world != null:
		world.respawn_player()


## Usado pelo sistema de sobrevivência: o que o jogador está fazendo agora.
func survival_context(near_fire: float) -> Dictionary:
	return {"sprinting": sprinting, "swimming": swimming, "moving": moving,
		"in_water": in_water, "near_fire": near_fire}
