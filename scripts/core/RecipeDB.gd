class_name RecipeDB
## Receitas de fabricação. Para criar uma nova, adicione uma entrada:
## id do item resultante -> {"count": quantidade, "needs": {item: quantidade}}.
## A ordem aqui é a ordem mostrada no inventário.

const RECIPES := [
	{"item": "rope", "count": 1, "needs": {"fiber": 3}},
	{"item": "axe_stone", "count": 1, "needs": {"branch": 2, "stone": 2, "rope": 1}},
	{"item": "pickaxe_stone", "count": 1, "needs": {"branch": 2, "stone": 3, "rope": 1}},
	{"item": "spear_stone", "count": 1, "needs": {"branch": 3, "stone": 1, "rope": 1}},
	{"item": "campfire", "count": 1, "needs": {"branch": 4, "wood": 2, "stone": 4}},
]


static func can_craft(recipe: Dictionary, inventory: Inventory) -> bool:
	var needs: Dictionary = recipe["needs"]
	for id in needs:
		if inventory.count_of(str(id)) < int(needs[id]):
			return false
	return true


## Consome os materiais e entrega o item. Retorna false se faltar algo ou não couber.
static func craft(recipe: Dictionary, inventory: Inventory) -> bool:
	if not can_craft(recipe, inventory):
		return false
	var item := str(recipe["item"])
	if not inventory.can_add_all({item: int(recipe["count"])}):
		return false
	var needs: Dictionary = recipe["needs"]
	for id in needs:
		inventory.remove(str(id), int(needs[id]))
	inventory.add(item, int(recipe["count"]))
	return true


static func needs_text(recipe: Dictionary, inventory: Inventory) -> String:
	var parts := PackedStringArray()
	var needs: Dictionary = recipe["needs"]
	for id in needs:
		parts.append("%s %d/%d" % [ItemDB.display_name(str(id)), inventory.count_of(str(id)), int(needs[id])])
	return "  •  ".join(parts)
