extends Control

const Ground = preload("res://environment/terrain.gd").MaterialType
const COLORS = {
	Ground.LUFT: Color("#20364a"), Ground.ERDE: Color("#785439"),
	Ground.GRAS: Color("#87b855"), Ground.SAND: Color("#e6bc69"),
	Ground.SCHNEE: Color("#e4f6ff"), Ground.EIS: Color("#86d3ec")
}
const RESOLUTION := Vector2i(200, 100)
var picture := Image.create_empty(200, 100, false, Image.FORMAT_RGBA8)
var map_texture := ImageTexture.create_from_image(picture)
var refresh_in := 0.0
var enabled := true
@onready var hud = get_parent()
@onready var world = hud.get_parent()
@onready var terrain = world.get_node("Terrain")
@onready var nature = world.get_node("Nature")
@onready var water = world.get_node("Water")

func _ready():
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true

func layout(bounds: Rect2):
	position = bounds.position + Vector2(0, 120)
	size = Vector2(160,80) if bounds.size.x >= 800 else Vector2(124,62)
	visible = enabled

func map_point(point: Vector2) -> Vector2:
	return point * size / Vector2(terrain.WIDTH, terrain.HEIGHT)

func refresh():
	var data: PackedByteArray = terrain.materials
	var stride := Vector2i(terrain.WIDTH, terrain.HEIGHT) / RESOLUTION
	for y in RESOLUTION.y:
		var row: int = y * stride.y * terrain.WIDTH
		for x in RESOLUTION.x:
			var material := data[row + x * stride.x]
			picture.set_pixel(x, y, COLORS.get(material, Color("#554338")))
	if terrain.profile == Worlds.OCEAN:
		for y in RESOLUTION.y:
			for x in RESOLUTION.x:
				if water.has_water(x*stride.x,y*stride.y):
					picture.set_pixel(x,y,Color("#369ee9"))
	else:
		for p in water.water_pixels:
			picture.set_pixelv(p / stride, Color("#369ee9"))
	for p in nature.fluids:
		picture.set_pixelv(p / stride, Color("#ff6536") if nature.fluids[p] == nature.LAVA else Color("#211935"))
	map_texture.update(picture)

func _process(delta):
	if not visible:
		return
	refresh_in -= delta
	if refresh_in <= 0:
		refresh()
		refresh_in = 1.0
	queue_redraw()

func _draw():
	var rect := Rect2(Vector2.ZERO, size)
	draw_texture_rect(map_texture, rect, false)
	for building in get_tree().get_nodes_in_group("buildings"):
		draw_rect(Rect2(map_point(building.position)-Vector2(1,3), Vector2(3,3)), Color("#ffca63"))
	var camera := get_viewport().get_camera_2d()
	if camera:
		var extent := map_point(get_viewport_rect().size / camera.zoom)
		draw_rect(Rect2(map_point(camera.get_screen_center_position()) - extent/2, extent), Color("#ffffffbf"), false, 1)
	for actor in [hud.player, world.get_node_or_null("Partner")]:
		if actor:
			var point := map_point(actor.position)
			draw_circle(point, 3.5, Color("#102131"))
			draw_circle(point, 2.5, Color.WHITE if actor == hud.player else Color.CYAN)
	draw_rect(rect, Color("#91b3c9"), false, 2)

func handle_key(key: int) -> bool:
	if key == KEY_0:
		enabled = not enabled
		visible = enabled
		refresh_in = 0
		return true
	var camera := get_viewport().get_camera_2d()
	if not camera:
		return false
	var zoom := camera.zoom.x
	match key:
		KEY_PAGEUP, KEY_KP_ADD, KEY_PLUS: zoom *= 1.25
		KEY_PAGEDOWN, KEY_KP_SUBTRACT, KEY_MINUS: zoom /= 1.25
		KEY_HOME: zoom = Worlds.DEFAULT_ZOOM
		_: return false
	var ratio := get_viewport_rect().size / Vector2(terrain.WIDTH,terrain.HEIGHT)
	var minimum := maxf(0.5, maxf(ratio.x,ratio.y))
	camera.zoom = Vector2.ONE * clampf(zoom, minimum, 4.0)
	camera.force_update_scroll()
	return true
