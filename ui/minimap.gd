extends Control

const Ground = preload("res://environment/terrain.gd").MaterialType
const COLORS = {
	Ground.LUFT: Color("#20364a"), Ground.ERDE: Color("#785439"),
	Ground.GRAS: Color("#87b855"), Ground.SAND: Color("#e6bc69"),
	Ground.SCHNEE: Color("#e4f6ff"), Ground.EIS: Color("#86d3ec")
}
const RESOLUTION := Vector2i(400, 192)
const MAP_SCALE := Vector2(0.76, 0.39)
var picture := Image.create_empty(RESOLUTION.x, RESOLUTION.y, false, Image.FORMAT_RGBA8)
var map_texture := ImageTexture.create_from_image(picture)
var refresh_in := 0.0
var has_map := false
var dirty := {}
var liquid_cells := {}
var sparse_water := {}
const Pages = preload("res://environment/terrain_pages.gd")
const STRIDE := Vector2i(Pages.WIDTH,Pages.HEIGHT) / RESOLUTION
var sample_water := false
var enabled := true
var show_buildings := true
@onready var hud = get_parent()
@onready var world = hud.get_parent()
@onready var terrain = world.get_node("Terrain")
@onready var nature = world.get_node("Nature")
@onready var water = world.get_node("Water")

func _ready():
	name = "Minimap"
	terrain.pixel_changed.connect(mark_terrain)
	water.wet_changed.connect(mark_water)
	nature.fluid_changed.connect(mark_liquid)
	nature.map_reset.connect(reset_map)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Klick · Weltkarte öffnen\nRechtsklick · Gebäude ein-/ausblenden\nGrün · Lager     Gold · Produktion     Weiß · andere Gebäude"
	gui_input.connect(func(event):
		if not event is InputEventMouseButton or not event.pressed or hud.rooms.builder.build_mode:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			show_buildings = not show_buildings
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			hud.journal.open()
	)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED

func layout(bounds: Rect2, touch: bool):
	var diameter := 164.0 if bounds.size.x >= 880 else 116.0
	size = Vector2.ONE * diameter
	var clearance := 142 if touch else (62 if bounds.size.x < 880 else 0)
	position = Vector2(bounds.position.x, bounds.end.y - diameter - clearance)
	visible = enabled

func map_point(point: Vector2) -> Vector2:
	var uv := point / Vector2(terrain.WIDTH, terrain.HEIGHT)
	return size * (Vector2(0.5, 0.5) + (uv - Vector2(0.5, 0.5)) * MAP_SCALE)

# Der Geländewert wird wie bisher am Rasterpunkt abgetastet.
# Kleine Wasserbestände und Lava/Öl belegen dagegen die ganze Kartenkachel.
func reset_map():
	has_map = false
	refresh_in = 0.0
	dirty.clear()
	liquid_cells.clear()
	sparse_water.clear()

func mark_terrain(p: Vector2i, _kind: int):
	if has_map and p.x%STRIDE.x == 0 and p.y%STRIDE.y == 0:
		dirty[p/STRIDE] = true

func mark_water(p: Vector2i, wet: bool):
	if not has_map:
		return
	if sample_water:
		if p.x%STRIDE.x == 0 and p.y%STRIDE.y == 0:
			dirty[p/STRIDE] = true
	else:
		var cell := p/STRIDE
		sparse_water[cell] = sparse_water.get(cell,0)+(1 if wet else -1)
		if sparse_water[cell] <= 0:
			sparse_water.erase(cell)
		dirty[cell] = true

func mark_liquid(p: Vector2i, kind: int):
	if not has_map:
		return
	var cell := p/STRIDE
	if kind == 0:
		if liquid_cells.has(cell):
			liquid_cells[cell].erase(p)
			if liquid_cells[cell].is_empty():
				liquid_cells.erase(cell)
	else:
		if not liquid_cells.has(cell):
			liquid_cells[cell] = {}
		liquid_cells[cell][p] = kind
	dirty[cell] = true

func paint_cell(cell: Vector2i):
	var p := cell*STRIDE
	var material: int = terrain.materials.sample(p.x,p.y)
	var color: Color = COLORS.get(material,Color("#554338"))
	if liquid_cells.has(cell):
		var group: Dictionary = liquid_cells[cell]
		color = Color("#ff6536") if group[group.keys().back()] == nature.LAVA else Color("#211935")
	elif sparse_water.has(cell) or (sample_water and material == Ground.LUFT and water.has_water(p.x,p.y)):
		color = Color("#369ee9")
	elif material == Ground.ERDE and p.y >= 2048:
		color = terrain.material_base_color(material,p.x,p.y)
		if p.y >= 5248:
			color = color.lightened(0.12)
	picture.set_pixelv(cell,color)

func refresh(limit := 0):
	var dense: bool = water.water_pixels.size() > RESOLUTION.x*RESOLUTION.y
	if not has_map or dense != sample_water:
		reset_map()
		sample_water = dense
		has_map = true
		if not dense:
			for key in water.water_pixels.counts:
				for p in water.water_pixels.positions(key):
					mark_water(p,true)
		for p in nature.fluids:
			mark_liquid(p,nature.fluids[p])
		for y in RESOLUTION.y:
			for x in RESOLUTION.x:
				paint_cell(Vector2i(x,y))
		dirty.clear()
	elif dirty.is_empty():
		return
	else:
		var batch := dirty.keys()
		if limit > 0 and batch.size() > limit:
			batch.resize(limit)
		for cell in batch:
			paint_cell(cell)
			dirty.erase(cell)
	map_texture.update(picture)

var target_zoom := 0.0
var redraw_in := 0.0

func limit_zoom(value: float) -> float:
	var ratio := get_viewport_rect().size / Vector2(terrain.WIDTH,terrain.HEIGHT)
	return clampf(value, maxf(0.5, maxf(ratio.x,ratio.y)), 4.0)

func scroll_zoom(amount: float):
	var camera := get_viewport().get_camera_2d()
	if camera:
		var base := target_zoom if target_zoom > 0 else camera.zoom.x
		target_zoom = limit_zoom(base * pow(1.12, amount))

func _process(delta):
	if target_zoom > 0:
		var camera := get_viewport().get_camera_2d()
		if not camera or hud.rooms.active:
			target_zoom = 0.0
		else:
			# Gleichmäßige relative Vergrößerung in beiden Richtungen.
			var weight := 1.0 - exp(-18.0 * minf(delta, 1.0/30.0))
			var value := exp(lerpf(log(camera.zoom.x), log(target_zoom), weight))
			if absf(value - target_zoom) < target_zoom * 0.001:
				value = target_zoom
				target_zoom = 0.0
			camera.zoom = Vector2.ONE * value
	if not visible:
		return
	refresh_in -= delta
	if refresh_in <= 0:
		refresh(512)
		refresh_in = 0.25 if dirty.is_empty() else 0.05
	redraw_in -= delta
	if redraw_in <= 0.0 or target_zoom > 0.0:
		redraw_in = 1.0/20.0
		queue_redraw()

func _draw():
	var center := size * 0.5
	var radius := center.x
	var brass := Color("#ebc67b")
	var ink := Color("#11202b")
	draw_circle(center, radius, ink, true, -1, true)
	var rim := PackedVector2Array()
	var uv := PackedVector2Array()
	# Extend the sky and bedrock into the curved caps without cropping the map.
	for i in 96:
		var offset := Vector2.RIGHT.rotated(TAU * i / 96) * radius * 0.87
		rim.append(center + offset)
		uv.append(Vector2(0.5, 0.5) + offset / (size * MAP_SCALE))
	draw_polygon(rim, PackedColorArray([Color.WHITE]), uv, map_texture)
	if show_buildings:
		for building in get_tree().get_nodes_in_group("buildings"):
			var color := Color.WHITE
			if building.is_in_group("warehouses"):
				color = hud.MINT
			elif building.is_in_group("workshops") or building.is_in_group("factories"):
				color = hud.GOLD
			var marker := Rect2(map_point(building.position).round()-Vector2(1,4), Vector2(3,3))
			draw_rect(marker.grow(1), hud.TRACK)
			draw_rect(marker, color)
	for pin in hud.journal.pins:
		draw_circle(map_point(pin),3.5,hud.TRACK)
		draw_circle(map_point(pin),2.5,Color("#ff654f"))
	var camera := get_viewport().get_camera_2d()
	if camera:
		var extent := map_point(get_viewport_rect().size / camera.zoom) - map_point(Vector2.ZERO)
		draw_rect(Rect2(map_point(camera.get_screen_center_position()) - extent/2, extent), Color("#ffffffbf"), false, 1)
	for actor in [hud.player, world.get_node_or_null("Partner")]:
		if actor:
			var point := map_point(actor.position)
			draw_circle(point, 4.5, hud.TRACK)
			draw_circle(point, 2.5, Color.WHITE if actor == hud.player else Color.CYAN)
	for ring in [0.87, 0.98]:
		draw_arc(center, radius * ring, 0, TAU, 96, brass, 1.5, true)
	var ticks := PackedVector2Array()
	for i in 48:
		var axis := Vector2.UP.rotated(TAU * i / 48)
		var inner := 0.88 if i % 3 == 0 else 0.92
		ticks.append(center + axis * radius * inner)
		ticks.append(center + axis * radius * 0.96)
	draw_multiline(ticks, brass, 1, true)
	for i in 4:
		var axis := Vector2.UP.rotated(PI * i / 2)
		var base := center + axis * radius * 0.88
		var wing := axis.orthogonal() * radius * 0.075
		var tip := base + axis * radius * 0.115
		var tail := base - axis * radius * 0.1
		draw_colored_polygon([tip, base + wing, tail], Color("#eb6045") if i == 0 else brass)
		draw_colored_polygon([tip, base - wing, tail], Color("#fff1bc"))
	for i in [0, 2]:
		var label := "N" if i == 0 else "S"
		var font := ThemeDB.fallback_font
		var pos := center + Vector2(-12, radius * (i - 1) * 0.65 + 4)
		draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, 24, 12, brass)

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
	target_zoom = 0.0
	camera.zoom = Vector2.ONE * limit_zoom(zoom)
	camera.force_update_scroll()
	return true
