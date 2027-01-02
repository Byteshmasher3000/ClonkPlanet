extends RefCounted

# One indexed surface per drawing layer. Solid shapes sample the opaque
# centre of the optional disc texture, so soft crowns can share the mesh.
var points := PackedVector2Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var indices := PackedInt32Array()

func vertex(p: Vector2, color: Color, tex := Vector2(0.5,0.5)):
	points.append(p)
	colors.append(color)
	uv.append(tex)

func quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,color: Color, textured := false):
	var n := points.size()
	if textured:
		vertex(a,color,Vector2.ZERO)
		vertex(b,color,Vector2.RIGHT)
		vertex(c,color,Vector2.ONE)
		vertex(d,color,Vector2.DOWN)
	else:
		vertex(a,color)
		vertex(b,color)
		vertex(c,color)
		vertex(d,color)
	indices.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))

func rect(area: Rect2,color: Color,textured := false):
	var a := area.position
	var c := area.end
	quad(a,Vector2(c.x,a.y),c,Vector2(a.x,c.y),color,textured)

func disc(p: Vector2,r: float,color: Color):
	var half_size := Vector2.ONE*r
	rect(Rect2(p-half_size,2*half_size),color,true)

func line(a: Vector2,b: Vector2,color: Color,width: float):
	var offset := (b-a).orthogonal().normalized()*width*0.5
	quad(a-offset,b-offset,b+offset,a+offset,color)

func polygon(outline: PackedVector2Array,color: Color):
	var n := points.size()
	var triangles := Geometry2D.triangulate_polygon(outline)
	for point in outline:
		vertex(point,color)
	for index in triangles:
		indices.append(n+index)

func bake() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
