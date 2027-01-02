extends RefCounted

# Kurzlebige Bestandsprüfung. Vor jeder Abbuchung neu erstellen.
var player
var depots: Array
var carts := []
var available := {}
var unlimited := false
var use_inventory: bool
const CART_RADIUS := 96

func with_carts(origin: Vector2):
	carts.clear()
	for cart in player.get_tree().get_nodes_in_group("carts"):
		if cart.is_mine_cart() and not cart.is_queued_for_deletion() and cart.global_position.distance_to(origin) <= CART_RADIUS:
			carts.append(cart)
	carts.sort_custom(func(a,b): return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	available.clear()
	return self

func _init(owner, origin: Vector2, include_inventory := true):
	use_inventory = include_inventory
	player = owner
	var world = player.get_parent()
	if world and "rules" in world:
		unlimited = world.rules.mode == world.rules.SANDBOX
		if player == world.get_node("Coop").guest:
			player = world.get_node("Player")
	depots = player.get_tree().get_nodes_in_group("warehouses").filter(func(d): return not d.is_queued_for_deletion())
	depots.sort_custom(func(a, b): return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))


func count(id: int) -> int:
	if unlimited:
		return 999999
	if not available.has(id):
		var total: int = player.count_items(id) if use_inventory else 0
		for depot in depots:
			total += depot.get_stock(id)
		for cart in carts:
			var slot: int = cart.CARGO_TYPES.find(id)
			if slot >= 0:
				total += cart.cargo[slot]
		available[id] = total
	return available[id]


func enough(recipe: Dictionary) -> bool:
	for id in recipe:
		if count(id) < recipe[id]:
			return false
	return true


func fits_after_crafting(recipe: Dictionary, output: int) -> bool:
	if player.slot_for(output) >= 0:
		return true
	if unlimited:
		return false
	# consume_items leert die Stapel in Inventarreihenfolge.
	var left := recipe.duplicate()
	for stack in player.inventory:
		if stack.item_type in left:
			left[stack.item_type] -= stack.stack_count
			if left[stack.item_type] >= 0:
				return true
	return false


func consume(recipe: Dictionary) -> bool:
	if unlimited:
		return true
	available.clear()
	if not enough(recipe):
		return false
	for id in recipe:
		var amount := 0
		if use_inventory:
			amount = mini(recipe[id], player.count_items(id))
			player.consume_items(id, amount)
		var remaining: int = recipe[id] - amount
		for cart in carts:
			if remaining == 0:
				break
			var slot: int = cart.CARGO_TYPES.find(id)
			if slot >= 0:
				amount = mini(remaining,cart.cargo[slot])
				cart.cargo[slot] -= amount
				remaining -= amount
				cart.queue_redraw()
		for depot in depots:
			if remaining == 0:
				break
			amount = mini(remaining, depot.get_stock(id))
			depot.change_stock(id, -amount)
			remaining -= amount
	available.clear()
	return true
