class_name SurvivalStats
extends RefCounted
## Atributos de sobrevivência (0–100) e suas regras.
##
## Fome e sede caem com o tempo (mais rápido correndo/nadando). Energia gasta ao
## correr, pular e nadar e volta descansando. Temperatura tende ao clima do lugar:
## a água esfria, a fogueira aquece. Vida cai com fome/sede zeradas, frio/calor
## extremos e quedas; regenera devagar quando o personagem está bem alimentado.

signal changed
signal died
signal damaged(amount: float)

const MAX := 100.0
## perdas por segundo
const HUNGER_RATE := 100.0 / (32.0 * 60.0)
const THIRST_RATE := 100.0 / (22.0 * 60.0)
const STARVE_DAMAGE := 0.7
const ENERGY_SPRINT := 13.0
const ENERGY_SWIM := 6.0
const ENERGY_REGEN_MOVE := 7.0
const ENERGY_REGEN_IDLE := 14.0
const HEALTH_REGEN := 0.35
const TEMP_COMFORT := 50.0

var health := MAX
var hunger := 85.0
var thirst := 85.0
var energy := MAX
var temperature := TEMP_COMFORT
var dead := false
## para a HUD: o que está causando dano agora (texto curto) ou ""
var warning := ""

var _emit_timer := 0.0


## ctx: {"sprinting", "swimming", "moving", "near_fire"(0..1), "in_water"}
func tick(delta: float, ctx: Dictionary) -> void:
	if dead:
		return
	var sprinting: bool = ctx.get("sprinting", false)
	var swimming: bool = ctx.get("swimming", false)
	var moving: bool = ctx.get("moving", false)
	var fire: float = ctx.get("near_fire", 0.0)

	var effort := 1.0 + (0.8 if sprinting else 0.0) + (0.6 if swimming else 0.0)
	hunger = maxf(hunger - HUNGER_RATE * effort * delta, 0.0)
	thirst = maxf(thirst - THIRST_RATE * effort * delta, 0.0)

	if sprinting:
		energy -= ENERGY_SPRINT * delta
	elif swimming:
		energy -= ENERGY_SWIM * delta
	else:
		var regen := ENERGY_REGEN_MOVE if moving else ENERGY_REGEN_IDLE
		# cansaço: com fome ou sede a energia volta mais devagar
		if hunger < 20.0 or thirst < 20.0:
			regen *= 0.4
		energy += regen * delta
	energy = clampf(energy, 0.0, MAX)

	# temperatura: água esfria, fogueira aquece; caso contrário volta ao conforto
	var target := TEMP_COMFORT
	if ctx.get("in_water", false):
		target = 18.0
	if fire > 0.0:
		target = lerpf(target, 72.0, fire)
	temperature = move_toward(temperature, target, (1.6 if fire > 0.0 else 0.8) * delta)

	warning = ""
	var dmg := 0.0
	if hunger <= 0.0:
		dmg += STARVE_DAMAGE
		warning = "Faminto"
	if thirst <= 0.0:
		dmg += STARVE_DAMAGE * 1.3
		warning = "Desidratado"
	if temperature < 25.0:
		dmg += 0.5
		warning = "Congelando"
	elif temperature > 85.0:
		dmg += 0.5
		warning = "Superaquecido"
	if dmg > 0.0:
		apply_damage(dmg * delta, false)
	elif hunger > 50.0 and thirst > 50.0 and health < MAX:
		health = minf(health + HEALTH_REGEN * delta, MAX)

	_emit_timer -= delta
	if _emit_timer <= 0.0:
		_emit_timer = 0.15
		changed.emit()


func apply_damage(amount: float, notify: bool = true) -> void:
	if dead or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	if notify:
		damaged.emit(amount)
	if health <= 0.0:
		dead = true
		changed.emit()
		died.emit()


## Aplica os efeitos de um alimento ({"hunger", "thirst", "health", "energy"}).
func consume(effects: Dictionary) -> void:
	hunger = clampf(hunger + float(effects.get("hunger", 0.0)), 0.0, MAX)
	thirst = clampf(thirst + float(effects.get("thirst", 0.0)), 0.0, MAX)
	energy = clampf(energy + float(effects.get("energy", 0.0)), 0.0, MAX)
	var hp := float(effects.get("health", 0.0))
	if hp < 0.0:
		apply_damage(-hp)
	else:
		health = clampf(health + hp, 0.0, MAX)
	changed.emit()


func can_sprint() -> bool:
	return energy > 3.0


func revive() -> void:
	dead = false
	health = 70.0
	hunger = maxf(hunger, 55.0)
	thirst = maxf(thirst, 55.0)
	energy = MAX
	temperature = TEMP_COMFORT
	changed.emit()


func to_data() -> Dictionary:
	return {"health": health, "hunger": hunger, "thirst": thirst, "energy": energy, "temperature": temperature}


func from_data(d: Dictionary) -> void:
	health = clampf(float(d.get("health", MAX)), 1.0, MAX)
	hunger = clampf(float(d.get("hunger", 85.0)), 0.0, MAX)
	thirst = clampf(float(d.get("thirst", 85.0)), 0.0, MAX)
	energy = clampf(float(d.get("energy", MAX)), 0.0, MAX)
	temperature = clampf(float(d.get("temperature", TEMP_COMFORT)), 0.0, MAX)
	changed.emit()
