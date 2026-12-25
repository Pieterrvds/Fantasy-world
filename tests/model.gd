extends SceneTree
## Fotostudio: godot -s tests/model.gd -- uit.png soort ...
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var w := Node3D.new(); root.add_child(w)
	var sky := Sky3D.new(); sky.hour = 16.9; w.add_child(sky)
	var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(400, 400); var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.4, 0.33, 0.26); fl.material_override = fm; w.add_child(fl)
	var cam := Camera3D.new(); cam.fov = 38; w.add_child(cam); cam.make_current()
	if a[1] == "mensen":
		var x := -2.9
		for q: Array in [["pieter", 0.0, 0.0, 200.0], ["hilke", 0.0, 0.0, 160.0], ["pieter", 1.5, 0.0, 20.0], ["hilke", 6.0, 0.0, 60.0], ["pieter", 0.0, 1.0, 110.0], ["hilke", 0.0, 1.0, 200.0], ["pieter", 0.0, 1.0, 15.0], ["hilke", 1.4, 0.0, 180.0]]:
			var wk := Walker.new().setup(q[0]); w.add_child(wk); var h := wk.human; h.position.x = x; x += 0.85; h.rotation_degrees.y = q[3]; h.speed = q[1]; h.aim = q[2]
			for i in 40: h.animate(0.033)
		cam.position = Vector3(0.1, 1.25, 5.6); cam.rotation_degrees = Vector3(-4, 0, 0)
	elif a[1].ends_with(".glb"):
		# uit.png model.glb afstand draaiing hoogte [kopie met andere draaiing]
		var kind := a[1].get_file().get_basename()
		var n: Node3D
		if kind == "camper":
			var c := Camper.new(); n = c; w.add_child(n); n.rotation.y = PI
			if a.size() <= 6: c.fit({"ram": 1, "raket": 1, "pantser": 4})
			var h := Human.new().setup("hilke"); c.gunner_seat.add_child(h); h.aim = 1.0
			for i in 30: h.animate(0.05)
		else:
			n = Models.make(kind); w.add_child(n)
		var d := float(a[2]); n.position.y = float(a[5]) if a.size() > 5 else 0.0
		cam.position = Vector3(0, d * float(a[4]), d).rotated(Vector3.UP, deg_to_rad(float(a[3]))); cam.look_at(Vector3(0, d * 0.13, 0))
	elif a[1] == "gezicht":
		var x := -0.3
		for q: String in ["pieter", "hilke"]:
			for r: float in [180.0, 120.0, 0.0]:
				var h := Human.new().setup(q); w.add_child(h); h.position = Vector3(x, 0.0 if q == "pieter" else 0.13, 0); x += 0.42; h.rotation_degrees.y = r
				h.animate(0.03)
		cam.fov = 26; cam.position = Vector3(0.75, 1.68, 5.0)
	else:
		var n: Node3D = load(a[1]).new(); w.add_child(n)
		if n.has_method("showcase"): n.showcase()
		var d := float(a[2]); cam.position = Vector3(d * 0.6, d * float(a[4]) if a.size() > 4 else d * 0.35, d * 0.8).rotated(Vector3.UP, deg_to_rad(float(a[3]))); cam.look_at(Vector3(0, d * 0.14, 0))
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0]); quit()
