extends Node

const Terrain = preload("res://environment/terrain.gd")
const Treasure = preload("res://environment/treasures.gd")

# Count only seams where two mineral types actually touch.
func seams(terrain) -> Array:
	var result := []
	for i in terrain.ore_bounds.size():
		var a: Rect2i = terrain.ore_bounds[i]
		var first: int = terrain.get_terrain_material(a.get_center().x,a.get_center().y)
		if first == Terrain.MaterialType.STEIN:
			continue
		for j in i:
			var b: Rect2i = terrain.ore_bounds[j]
			if not a.intersects(b):
				continue
			var second: int = terrain.get_terrain_material(b.get_center().x,b.get_center().y)
			assert(first != second)
			var overlap := a.intersection(b)
			var touching := false
			for x in range(overlap.position.x,overlap.end.x):
				for y in range(overlap.position.y,overlap.end.y):
					if terrain.get_terrain_material(x,y) != first:
						continue
					for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
						if terrain.get_terrain_material(x+d.x,y+d.y) == second:
							touching = true
							break
					if touching:
						break
				if touching:
					break
			if touching:
				result.append(a.merge(b).get_center())
	return result

func preview(terrain, contacts: Array):
	var image := Image.create_empty(480,240,false,Image.FORMAT_RGB8)
	image.fill(Color("#241b1e"))
	for i in 4:
		for x in 236:
			for y in 116:
				var p: Vector2i = contacts[i*(contacts.size()-1)/3]+Vector2i(x-118,y-58)
				var id: int = terrain.get_terrain_material(p.x,p.y)
				image.set_pixel(i%2*240+x,i/2*120+y,terrain.get_material_color(id,p.x,p.y))
	image.resize(960,480,Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	image.save_png("res://build/veins.png")

func _ready():
	for value in [0,647,2147483647]:
		Worlds.choose(Worlds.MIXED,value)
		var terrain := Terrain.new()
		terrain.generate_terrain()
		var sites := Treasure.sites(terrain)
		var gems := 0
		for x in 34:
			for y in range(10,38):
				var p := Treasure.gem_anchor(Vector2i(x,y),value)
				if p.y >= 1250 and terrain.is_inside(p.x,p.y):
					gems += 1
		print("Seed ",value," gems ",gems," vaults ",sites.size()," iron pixels ",terrain.materials.count(Terrain.MaterialType.EISEN))
		assert(gems > 150 and gems < 300)
		assert(sites.size() >= 20 and sites.size() <= 51)
		assert(sites.values().any(func(p): return p.x > 18000 and p.y > 6144))
		assert(sites == Treasure.sites(terrain))
		var contacts := seams(terrain)
		print("Contacts ",contacts.size())
		assert(contacts.size() >= 10)
		if value == 0:
			preview(terrain,contacts)
		terrain.free()
	print("PASS geology")
	get_tree().quit()
