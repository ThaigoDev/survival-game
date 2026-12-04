class_name ItemDB
## Banco de dados de itens. Para adicionar um item novo basta incluir uma entrada
## aqui (e, opcionalmente, um desenho em ItemIcon e um modelo em FirstPersonView).
##
## kind: "resource" | "food" | "tool" | "placeable"
## food: {"hunger", "thirst", "health", "energy"} somados ao consumir
## tool: {"tree", "rock"} = dano por golpe em árvores/rochas; "durability" = usos

const ITEMS := {
	"wood": {"name": "Madeira", "kind": "resource", "stack": 50, "color": Color(0.56, 0.38, 0.22),
		"desc": "Toras obtidas ao derrubar árvores. Base para ferramentas, fogueiras e construções."},
	"branch": {"name": "Galho", "kind": "resource", "stack": 50, "color": Color(0.64, 0.48, 0.30),
		"desc": "Galho fino, encontrado no chão das florestas. Serve de cabo para ferramentas."},
	"stone": {"name": "Pedra", "kind": "resource", "stack": 50, "color": Color(0.62, 0.62, 0.60),
		"desc": "Pedra dura e afiável. Necessária para lâminas, pontas e para cercar fogueiras."},
	"fiber": {"name": "Fibra vegetal", "kind": "resource", "stack": 50, "color": Color(0.74, 0.76, 0.42),
		"desc": "Fios extraídos de samambaias e arbustos. Viram corda."},
	"leaves": {"name": "Folhas", "kind": "resource", "stack": 50, "color": Color(0.33, 0.62, 0.27),
		"desc": "Folhas largas, boas para coberturas e camas improvisadas."},
	"rope": {"name": "Corda", "kind": "resource", "stack": 20, "color": Color(0.78, 0.66, 0.42),
		"desc": "Fibras trançadas. Amarra a pedra no cabo das ferramentas."},
	"berries": {"name": "Frutas silvestres", "kind": "food", "stack": 30, "color": Color(0.72, 0.1, 0.18),
		"desc": "Frutinhas vermelhas e suculentas. Matam um pouco a fome e a sede.",
		"food": {"hunger": 9.0, "thirst": 6.0}},
	"mushroom": {"name": "Cogumelo", "kind": "food", "stack": 20, "color": Color(0.62, 0.44, 0.28),
		"desc": "Comestível, mas cru alimenta pouco e pesa no estômago. Melhor assado na fogueira.",
		"food": {"hunger": 6.0, "health": -3.0}, "cooks_into": "mushroom_cooked"},
	"mushroom_cooked": {"name": "Cogumelo assado", "kind": "food", "stack": 20, "color": Color(0.45, 0.28, 0.14),
		"desc": "Assado na fogueira: saboroso, sacia bem e recupera um pouco de vida.",
		"food": {"hunger": 20.0, "health": 6.0, "energy": 10.0}},
	"coconut": {"name": "Coco", "kind": "food", "stack": 20, "color": Color(0.45, 0.30, 0.16),
		"desc": "Água e polpa: mata a sede e a fome.",
		"food": {"hunger": 12.0, "thirst": 22.0}},
	"axe_stone": {"name": "Machado de pedra", "kind": "tool", "stack": 1, "color": Color(0.6, 0.6, 0.58),
		"desc": "Derruba árvores e troncos muito mais rápido. Gasta com o uso.",
		"tool": {"tree": 3, "rock": 1}, "durability": 80},
	"pickaxe_stone": {"name": "Picareta de pedra", "kind": "tool", "stack": 1, "color": Color(0.6, 0.6, 0.58),
		"desc": "Quebra rochas rapidamente e rende mais pedra. Gasta com o uso.",
		"tool": {"tree": 1, "rock": 3}, "durability": 80},
	"spear_stone": {"name": "Lança de pedra", "kind": "tool", "stack": 1, "color": Color(0.6, 0.6, 0.58),
		"desc": "Arma simples para caça e defesa (animais chegam na próxima fase).",
		"tool": {"tree": 1, "rock": 1}, "durability": 60},
	"campfire": {"name": "Fogueira", "kind": "placeable", "stack": 5, "color": Color(0.9, 0.45, 0.15),
		"desc": "Selecione na barra e clique com o botão direito para posicionar. Aquece e assa alimentos."},
}


static func exists(id: String) -> bool:
	return ITEMS.has(id)


static func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


static func display_name(id: String) -> String:
	return str(ITEMS[id]["name"]) if ITEMS.has(id) else id


static func description(id: String) -> String:
	return str(ITEMS[id]["desc"]) if ITEMS.has(id) else ""


static func max_stack(id: String) -> int:
	return int(ITEMS[id]["stack"]) if ITEMS.has(id) else 1


static func kind(id: String) -> String:
	return str(ITEMS[id]["kind"]) if ITEMS.has(id) else ""


static func color(id: String) -> Color:
	if not ITEMS.has(id):
		return Color.WHITE
	return ITEMS[id]["color"]


static func max_durability(id: String) -> int:
	return int(ITEMS[id].get("durability", 0)) if ITEMS.has(id) else 0


## Dano do item contra "tree" (árvores/troncos) ou "rock" (rochas). Mão nua = 1.
static func tool_power(id: String, target: String) -> int:
	if not ITEMS.has(id) or not ITEMS[id].has("tool"):
		return 1
	return int(ITEMS[id]["tool"].get(target, 1))


## Texto curto com os efeitos de um alimento (para o inventário).
static func food_summary(id: String) -> String:
	if not ITEMS.has(id) or not ITEMS[id].has("food"):
		return ""
	var names := {"hunger": "Fome", "thirst": "Sede", "health": "Vida", "energy": "Energia"}
	var parts := PackedStringArray()
	var food: Dictionary = ITEMS[id]["food"]
	for key in food:
		var v := float(food[key])
		parts.append("%s %s%d" % [names[key], "+" if v >= 0.0 else "", int(v)])
	return ", ".join(parts)
