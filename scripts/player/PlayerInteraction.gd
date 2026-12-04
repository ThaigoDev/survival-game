class_name PlayerInteraction
extends RayCast3D
## Descobre para onde o jogador está mirando (um raycast por frame de física):
## - recurso (árvore, rocha, planta, item no chão)
## - estrutura (fogueira)
## - água (lago = doce, mar = salgada), quando nada sólido está mais perto.

signal prompt_changed(text: String)

const REACH := 3.2

var world: GameWorld = null
## {"kind": "resource", "chunk": ResourceChunk, "index": int}
## {"kind": "structure", "node": Node3D}
## {"kind": "water", "fresh": bool}
## {} quando não há alvo
var target: Dictionary = {}
var _last_prompt := ""


func _ready() -> void:
	target_position = Vector3(0.0, 0.0, -REACH)
	collision_mask = 1 | ResourceChunk.LAYER_SOLID | ResourceChunk.LAYER_PICKUP
	enabled = true


func _physics_process(_delta: float) -> void:
	target = {}
	var hit_dist := REACH
	if world != null and is_colliding():
		var col := get_collider()
		hit_dist = global_position.distance_to(get_collision_point())
		if col != null and col.has_meta("resource_chunk"):
			var chunk := col.get_meta("resource_chunk") as ResourceChunk
			if chunk != null:
				var idx := chunk.entry_index_from_hit(col, get_collider_shape())
				if chunk.is_alive(idx):
					target = {"kind": "resource", "chunk": chunk, "index": idx}
		elif col != null and col.has_meta("structure"):
			target = {"kind": "structure", "node": col.get_meta("structure")}
	if target.is_empty() and world != null and world.generator != null:
		_check_water(hit_dist)
	var prompt := world.describe_target(target) if world != null else ""
	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit(prompt)


## Marcha ao longo da mira procurando a superfície da água antes do chão.
func _check_water(max_dist: float) -> void:
	var gen := world.generator
	var origin := global_position
	var dir := -global_transform.basis.z
	var d := 0.3
	while d <= max_dist:
		var p := origin + dir * d
		var level := gen.water_level_at(p.x, p.z)
		if p.y <= level + 0.05:
			if gen.height_at(p.x, p.z) < level - 0.05:
				target = {"kind": "water", "fresh": gen.is_in_lake(p.x, p.z)}
			return
		d += 0.2
