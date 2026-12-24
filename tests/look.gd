extends SceneTree
## Maakt foto's van plekken: godot -s tests/look.gd -- uitmap uur foto ...
## Een foto is "x,z,hoogte,kijkrichting,helling" of "plek:afstand:hoek:hoogte" (kijkt naar de plek).

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var w := World.new()
	w.sky.hour = float(a[1])
	root.add_child(w)
	var cam := Camera3D.new(); cam.fov = 60; cam.near = 0.2; cam.far = 9000; w.add_child(cam); cam.make_current()
	for i in range(2, a.size()):
		if ":" in a[i]:
			var q := a[i].split(":")
			var c := Vector3.ZERO
			if q[0].is_valid_int():
				var s: Dictionary = Island.stations[int(q[0])]; c = Vector3(s.x, s.y + 3, s.z)
			else:
				var p := Island.place(q[0]); c = Vector3(p.x, Island.height(p.x, p.z) + 5.0, p.z)
			var d := float(q[1]); var an := deg_to_rad(float(q[2]))
			var e := c + Vector3(sin(an) * d, 0, cos(an) * d)
			e.y = maxf(maxf(Island.height(e.x, e.z), 0.0) + float(q[3]), c.y - 3.0)
			cam.look_at_from_position(e, c + Vector3(0, float(q[4]) if q.size() > 4 else 0.0, 0))
		else:
			var v := a[i].split_floats(",")
			cam.position = Vector3(v[0], maxf(Island.ground(v[0], v[1]), 0.0) + v[2], v[1])
			cam.rotation_degrees = Vector3(v[4], v[3], 0)
		for r in 4:
			w.update(cam.position, 0.1, 100.0)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/p%d.png" % [a[0], i - 2])
		print("foto ", i - 2, " objecten ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " driehoeken ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
