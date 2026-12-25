extends SceneTree
## Schrijft wegen en vrije cirkels weg voor tools/make_clear.py: godot --headless --path . -s tools/dump_roads.gd -- bestand.json
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var w := World.new(); root.add_child(w)
	var p := []
	for i in Island.pts.size(): p.append([Island.pts[i].x, Island.pts[i].z, Island.widths[i], Island.road_of[i], Island.bridge[i]])
	var k := []
	for q: Array in Houses.keep_out: k.append([q[0].x, q[0].y, q[1]])
	var h := []
	for g: Vector2i in Houses.grid:
		for q: Array in Houses.grid[g]: h.append([q[0].x, q[0].y, q[1], q[2], q[3]])
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify({"pts": p, "keep": k, "houses": h}))
	quit()
