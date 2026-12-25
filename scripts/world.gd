class_name World
extends Node3D
## Alles wat er altijd is: het eiland, de lucht, de zee en de gebouwen.

var sky := Sky3D.new()
var terrain := Terrain.new()
var sea := Sea.new()
var road := RoadMesh.new()
var houses := Houses.new()
var flora := Flora.new()
var clutter := Clutter.new()
var landmarks := Landmarks.new()


func _init() -> void:
	Island.load_all()


func _ready() -> void:
	for n: Node in [sky, terrain, sea, road, landmarks, houses, flora, clutter]:
		add_child(n)


func update(eye: Vector3, delta: float, budget := 1.0) -> void:
	sky.refresh(delta)
	terrain.update(eye)
	flora.update(eye, budget)
	clutter.update(eye)
	landmarks.update(eye, delta, sky.night())
	houses.material.set_shader_parameter("night", sky.night())


## Duwt een cirkel uit gebouwen, bomen en bezienswaardigheden.
func block(x: float, z: float, y: float, r: float) -> Vector2:
	var out := Houses.push_out(x, z, y, r)
	x += out.x
	z += out.y
	var cx := int((x + Island.HALF) / Island.CHUNK)
	var cz := int((z + Island.HALF) / Island.CHUNK)
	for a in range(cx - 1, cx + 2):
		for b in range(cz - 1, cz + 2):
			var px := a * Island.CHUNK - Island.HALF
			var pz := b * Island.CHUNK - Island.HALF
			if x < px - 3.0 or z < pz - 3.0 or x > px + Island.CHUNK + 3.0 or z > pz + Island.CHUNK + 3.0:
				continue
			for s: Array in flora.solids.get(b * Island.CHUNKS + a, []):
				var d := Vector2(x - s[0].x, z - s[0].z)
				var need: float = r + s[1]
				if absf(d.x) < need and absf(d.y) < need and d.length_squared() < need * need and y < s[0].y + 3.0:
					var l := maxf(d.length(), 0.01)
					var m := d / l * (need - l)
					out += m
					x += m.x
					z += m.y
	return out
