class_name Models
extends RefCounted
## Laadt modellen en zet hun materialen goed: de kleur zit in de hoekpunten.

const PLAIN := ["glas", "rubber", "chroom", "kunststof", "koplamp", "achterlicht", "knipper"]

static var _ready_ := {}


static func make(name: String) -> Node3D:
	var scene: PackedScene = load("res://models/%s.glb" % name)
	var n: Node3D = scene.instantiate()
	for c in n.find_children("*", "", true, false):
		c.owner = null
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if _ready_.has(mi.mesh):
			continue
		_ready_[mi.mesh] = true
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m == null or m.emission_enabled:
				continue
			m.vertex_color_use_as_albedo = true
			m.albedo_color = Color.WHITE
			match m.resource_name:
				"glas":
					m.albedo_color = Color(0.05, 0.07, 0.12)
				"rubber":
					m.albedo_color = Color(0.16, 0.16, 0.165)
					m.vertex_color_use_as_albedo = false
				"chroom":
					m.vertex_color_use_as_albedo = false
					m.albedo_color = Color(0.74, 0.74, 0.76)
				"vlies":
					m.cull_mode = BaseMaterial3D.CULL_DISABLED
					m.backlight_enabled = true
					m.backlight = Color(0.35, 0.08, 0.03)
	return n
