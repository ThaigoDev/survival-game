class_name GameWorld
extends Node3D
## Cena de jogo. Gera o mundo pela Seed, aplica o save e liga os sistemas:
## WorldGenerator -> ChunkManager (terreno + recursos) -> Water -> Player -> UI,
## além de sobrevivência (SurvivalStats), fabricação (RecipeDB) e estruturas.
##
## Ações do jogador:
##   E / clique esquerdo  -> ação principal: golpear, coletar, beber, assar, posicionar
##   F / clique direito   -> usar o item da barra: comer ou entrar no modo de posicionar

const AUTOSAVE_INTERVAL := 120.0
const CHUNK_CHECK_INTERVAL := 0.25

var world_id := ""
var world_name := ""
var world_seed := 0
var generator: WorldGenerator
var chunks: ChunkManager
var structures: StructureManager
var inventory: Inventory
var survival: SurvivalStats
var harvested: Dictionary = {}
var play_time := 0.0

var player: PlayerController
var hud: GameHUD
var inventory_ui: InventoryUI
var pause_menu: PauseMenu
var environment_setup: EnvironmentSetup

var _ready_to_play := false
var _autosave_timer := 0.0
var _chunk_timer := 0.0
var _action_cd := 0.0


func _ready() -> void:
	var info: Dictionary = GameState.pending_world
	world_id = str(info.get("id", "mundo"))
	world_name = str(info.get("name", "Ilha"))
	world_seed = int(info.get("seed", 0))
	var save: Dictionary = info.get("save", {})

	inventory = Inventory.new()
	survival = SurvivalStats.new()
	if not save.is_empty():
		_apply_save_data(save)

	var loading := LoadingScreen.new()
	add_child(loading)
	loading.set_progress(0.0, "Lendo a Seed %d..." % world_seed)
	await get_tree().process_frame

	generator = WorldGenerator.new()
	generator.setup(world_seed)
	await generator.generate_async(get_tree(), func(p: float) -> void: loading.set_progress(p * 0.45, "Esculpindo relevo, lagos e biomas..."))

	environment_setup = EnvironmentSetup.new()
	add_child(environment_setup)

	chunks = ChunkManager.new()
	add_child(chunks)
	await chunks.build_all(generator, harvested, get_tree(), func(p: float) -> void: loading.set_progress(0.45 + p * 0.5, "Construindo terreno e vegetação..."))

	var water := WaterSystem.new()
	add_child(water)
	water.setup(generator)

	structures = StructureManager.new()
	add_child(structures)
	structures.cooked.connect(_on_cooked)
	structures.from_data(save.get("structures", []))
	loading.set_progress(0.97, "Acordando na praia...")

	_spawn_player(save)
	_build_ui()
	hud.select_slot(int(save.get("hotbar_index", 0)))
	_apply_settings()
	GameState.settings_changed.connect(_apply_settings)
	survival.died.connect(_on_died)
	survival.damaged.connect(func(_a: float) -> void: hud.flash_damage())

	await get_tree().process_frame
	loading.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ready_to_play = true
	if save.is_empty():
		hud.toast("Você acordou numa ilha desconhecida...")
		hud.toast("Beba água nos lagos e colete frutas para sobreviver.")
		hud.toast("Abra o inventário (Tab) para fabricar ferramentas.")
		save_game()
	else:
		hud.toast("Bem-vindo de volta a %s" % world_name)


func _spawn_player(save: Dictionary) -> void:
	player = PlayerController.new()
	var pos := generator.spawn_point
	var yaw := generator.spawn_yaw
	var pitch := 0.0
	var pdata: Dictionary = save.get("player", {})
	var arr: Array = pdata.get("pos", [])
	if arr.size() == 3:
		pos = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		yaw = float(pdata.get("yaw", yaw))
		pitch = float(pdata.get("pitch", 0.0))
		# garante que não nasça dentro do chão caso algo tenha mudado
		pos.y = maxf(pos.y, generator.height_at(pos.x, pos.z) + 0.1)
	player.position = pos
	add_child(player)
	player.setup(self, yaw, pitch)
	chunks.update_active(pos, true)


func respawn_player() -> void:
	player.global_position = generator.spawn_point
	player.velocity = Vector3.ZERO
	chunks.update_active(player.global_position, true)
	hud.toast("Você foi levado de volta à praia.")


func _build_ui() -> void:
	hud = GameHUD.new()
	add_child(hud)
	hud.setup(self)
	inventory_ui = InventoryUI.new()
	add_child(inventory_ui)
	inventory_ui.setup(self)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.setup(self)


func _process(delta: float) -> void:
	if not _ready_to_play:
		return
	play_time += delta
	_action_cd = maxf(_action_cd - delta, 0.0)
	survival.tick(delta, player.survival_context(structures.warmth_at(player.global_position)))

	# item da barra na mão e fantasma de posicionamento
	var item := selected_item_id()
	player.view.set_held_item(item)
	if structures.placing_item != "":
		if item != structures.placing_item:
			structures.cancel_placement()
		else:
			structures.update_placement(player.camera, generator)

	_chunk_timer -= delta
	if _chunk_timer <= 0.0:
		_chunk_timer = CHUNK_CHECK_INTERVAL
		chunks.update_active(player.global_position)
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_INTERVAL:
		_autosave_timer = 0.0
		if not survival.dead and save_game():
			hud.toast("Jogo salvo automaticamente")


func _unhandled_input(event: InputEvent) -> void:
	if not _ready_to_play:
		return
	if event.is_action_pressed("pause"):
		if structures.placing_item != "":
			structures.cancel_placement()
		elif inventory_ui.visible:
			inventory_ui.close()
		else:
			pause_menu.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory"):
		if not survival.dead:
			inventory_ui.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("use_item") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		use_selected_item()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("rotate_item") and structures.placing_item != "":
		structures.rotate_ghost(PI / 8.0)
	else:
		var mb := event as InputEventMouseButton
		# clicar na tela do jogo recaptura o mouse (ex.: após alt+tab)
		if mb != null and mb.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not inventory_ui.visible and not survival.dead:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _ready_to_play and not get_tree().paused:
		if not inventory_ui.visible and not survival.dead:
			pause_menu.open()


# --- Item selecionado ------------------------------------------------------------

func selected_item_id() -> String:
	var slot := inventory.get_slot(hud.selected_slot)
	return "" if slot.is_empty() else str(slot["id"])


## F / botão direito: comer o alimento ou começar a posicionar a estrutura.
func use_selected_item() -> void:
	if survival.dead or _action_cd > 0.0:
		return
	var id := selected_item_id()
	if id == "":
		return
	match ItemDB.kind(id):
		"food":
			var effects: Dictionary = ItemDB.get_item(id)["food"]
			survival.consume(effects)
			inventory.remove_at(hud.selected_slot, 1)
			player.view.eat()
			hud.toast("Você comeu: %s  (%s)" % [ItemDB.display_name(id), ItemDB.food_summary(id)])
			_action_cd = 0.8
		"placeable":
			if structures.placing_item == id:
				structures.cancel_placement()
			else:
				structures.begin_placement(id)
				hud.toast("Clique para posicionar  •  R gira  •  botão direito/Esc cancela")
		"tool":
			hud.toast("%s equipado(a). Use o clique esquerdo para golpear." % ItemDB.display_name(id))
			_action_cd = 0.6


## E / clique esquerdo (segurando repete): golpear, coletar, beber, assar ou posicionar.
func primary_action() -> void:
	if survival.dead or _action_cd > 0.0:
		return
	if structures.placing_item != "":
		_confirm_placement()
		return
	var t: Dictionary = player.interaction.target
	match str(t.get("kind", "")):
		"resource":
			_hit_resource(t["chunk"], int(t["index"]))
		"structure":
			_use_structure(t["node"])
		"water":
			_drink(bool(t["fresh"]))
		_:
			if ItemDB.kind(selected_item_id()) == "tool":
				player.view.swing()
				_action_cd = 0.5


func _hit_resource(chunk: ResourceChunk, index: int) -> void:
	var entry: Dictionary = chunk.entries[index]
	var type := str(entry["type"])
	var def := ResourceDefs.get_def(type)
	var drops: Dictionary = (def["drops"] as Dictionary).duplicate()
	var tool_id := selected_item_id()
	var target_kind := _target_kind(type)
	var power := ItemDB.tool_power(tool_id, target_kind) if target_kind != "" else 1
	if type == "boulder" and ItemDB.tool_power(tool_id, "rock") > 1:
		drops["stone"] = int(drops.get("stone", 0)) + 2  # a picareta rende mais
	if not inventory.can_add_all(drops):
		hud.toast("Inventário cheio!", true)
		_action_cd = 0.8
		return
	player.view.swing()
	if bool(def["solid"]):
		survival.energy = maxf(survival.energy - 1.5, 0.0)  # golpear cansa
	if target_kind != "" and ItemDB.kind(tool_id) == "tool":
		if inventory.wear_tool(hud.selected_slot):
			hud.toast("Seu(sua) %s quebrou!" % ItemDB.display_name(tool_id), true)
	if chunk.hit(index, power):
		harvested[int(entry["id"])] = true
		for item_id in drops:
			var amount := int(drops[item_id])
			inventory.add(item_id, amount)
			hud.toast("+%d %s" % [amount, ItemDB.display_name(item_id)])
	_action_cd = 0.55 if bool(def["solid"]) else 0.25


## "tree" para árvores/troncos, "rock" para rochas, "" para o resto.
func _target_kind(type: String) -> String:
	if type == "tree" or type == "conifer" or type == "log":
		return "tree"
	if type == "boulder":
		return "rock"
	return ""


func _drink(fresh: bool) -> void:
	player.view.scoop()
	if fresh:
		survival.consume({"thirst": 18.0})
		hud.toast("Água fresca do lago  (Sede +18)")
	else:
		survival.consume({"thirst": -6.0})
		hud.toast("Água salgada! Isso só aumenta a sede.", true)
	_action_cd = 1.0


func _use_structure(node: Node3D) -> void:
	var fire := node as Campfire
	if fire == null:
		return
	if fire.is_cooking():
		hud.toast("Já tem algo assando...")
	else:
		var raw := _first_cookable()
		if raw == "":
			hud.toast("Você não tem nada para assar (cogumelos crus).")
		elif fire.start_cooking(raw):
			inventory.remove(raw, 1)
			player.view.swing()
			hud.toast("Assando %s..." % ItemDB.display_name(raw))
	_action_cd = 0.6


func _first_cookable() -> String:
	for s in inventory.slots:
		if s != null and ItemDB.get_item(str(s["id"])).has("cooks_into"):
			return str(s["id"])
	return ""


func _on_cooked(item_id: String) -> void:
	if inventory.add(item_id, 1) > 0:
		hud.toast("Inventário cheio: %s ficou perdido." % ItemDB.display_name(item_id), true)
	else:
		hud.toast("Pronto: +1 %s" % ItemDB.display_name(item_id))


func _confirm_placement() -> void:
	if not structures.placement_valid:
		hud.toast("Não dá para posicionar aqui (precisa de chão plano e livre).", true)
		_action_cd = 0.5
		return
	var id := structures.placing_item
	var xf := structures.ghost_transform()
	structures.add_structure(id, xf.origin, xf.basis.get_euler().y)
	inventory.remove_at(hud.selected_slot, 1)
	structures.cancel_placement()
	hud.toast("%s posicionada." % ItemDB.display_name(id))
	_action_cd = 0.5


# --- Textos da mira ----------------------------------------------------------------

func describe_target(t: Dictionary) -> String:
	if structures != null and structures.placing_item != "":
		return "[Clique] Posicionar %s   [R] Girar   [Botão direito] Cancelar" % ItemDB.display_name(structures.placing_item)
	match str(t.get("kind", "")):
		"resource":
			var chunk: ResourceChunk = t["chunk"]
			var entry: Dictionary = chunk.entries[int(t["index"])]
			var type := str(entry["type"])
			var def := ResourceDefs.get_def(type)
			var text := "[E / Clique]  %s %s" % [def["verb"], def["name"]]
			var hits: int = def["hits"]
			if hits > 1:
				text += "   %s" % _progress_bar(hits - int(entry["hp"]), hits)
				var tk := _target_kind(type)
				if tk == "tree" and ItemDB.tool_power(selected_item_id(), "tree") <= 1:
					text += "   (um machado ajudaria)"
				elif tk == "rock" and ItemDB.tool_power(selected_item_id(), "rock") <= 1:
					text += "   (uma picareta ajudaria)"
			return text
		"structure":
			var fire := t["node"] as Campfire
			if fire != null:
				if fire.is_cooking():
					return "Fogueira  —  assando %s" % _progress_bar(int(fire.cook_progress() * 8.0), 8)
				return "[E] Assar na fogueira" if _first_cookable() != "" else "Fogueira (aquece • assa cogumelos)"
		"water":
			return "[E] Beber água do lago" if bool(t["fresh"]) else "[E] Beber água do mar (salgada!)"
	return ""


func _progress_bar(done: int, total: int) -> String:
	return "▮".repeat(clampi(done, 0, total)) + "▯".repeat(maxi(total - done, 0))


# --- Morte ---------------------------------------------------------------------------

func _on_died() -> void:
	structures.cancel_placement()
	inventory_ui.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_death(true)


func revive_player() -> void:
	survival.revive()
	respawn_player()
	hud.show_death(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	save_game()


# --- Pausa / controle do jogador ---------------------------------------------------

func set_player_input(enabled: bool) -> void:
	if player != null:
		player.input_enabled = enabled


# --- Configurações -----------------------------------------------------------------

func _apply_settings() -> void:
	var s: Dictionary = GameState.settings
	var view_distance := float(s["view_distance"])
	player.camera.fov = float(s["fov"])
	player.camera.far = view_distance + 250.0
	var quality := int(s.get("quality", 1))
	var grass_distance := EnvironmentSetup.grass_distance(quality)
	chunks.apply_view_distance(view_distance, grass_distance)
	environment_setup.apply_settings(view_distance, bool(s["shadows"]), quality)
	PlantLibrary.set_grass_distance(grass_distance)


# --- Save --------------------------------------------------------------------------

func build_save_data() -> Dictionary:
	var p := player.global_position
	return {
		"version": SaveSystem.VERSION,
		"id": world_id,
		"name": world_name,
		"seed": world_seed,
		"saved_at": Time.get_unix_time_from_system(),
		"play_time": play_time,
		"player": {"pos": [p.x, p.y, p.z], "yaw": player.rotation.y, "pitch": player.get_pitch()},
		"inventory": inventory.to_data(),
		"harvested": harvested.keys(),
		"hotbar_index": hud.selected_slot,
		"survival": survival.to_data(),
		"structures": structures.to_data(),
	}


func save_game() -> bool:
	if player == null:
		return false
	return SaveSystem.save_world(build_save_data())


func _apply_save_data(save: Dictionary) -> void:
	for v in save.get("harvested", []):
		harvested[int(v)] = true
	var inv_data: Array = save.get("inventory", [])
	inventory.from_data(inv_data)
	play_time = float(save.get("play_time", 0.0))
	var sv: Dictionary = save.get("survival", {})
	if not sv.is_empty():
		survival.from_data(sv)
