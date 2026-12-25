extends Node
## Writes the lie of each place to files, for tools/make_maps.py to draw as ink on parchment.
## godot --headless --path . res://tools/map_dump.tscn -- --test --out=DIR --only=village,shore

const Dunmarrow := preload("res://scripts/world/dunmarrow.gd")
const Hollow := preload("res://scripts/world/hollow.gd")
const Greatwood := preload("res://scripts/world/greatwood.gd")
const Cult := preload("res://scripts/world/cult.gd")
const PLACES := {"cult": Rect2(560, -80, 74, 86), "hollow": Rect2(270, -104, 60, 122), "burrow": Rect2(282, -438, 36, 44), "shore": Rect2(-42, -120, 84, 150), "lair": Rect2(-22, -480, 44, 84), "village": Rect2(-62, -46, 146, 106), "greatwood": Rect2(850, -126, 290, 232)}
const STEP := 0.25


func _ready() -> void:
	var out := "/tmp/maps"
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(out)
	for id in PLACES:
		if only != "" and not id in only.split(","):
			continue
		var stag: bool = id in ["hollow", "burrow"]
		var big: bool = id == "greatwood"
		var land: Wilds = Greatwood.new() if big else (Dunmarrow.new() if id == "village" else (Hollow.new() if stag else (Cult.new() if id == "cult" else Wilds.new())))
		var step := 0.5 if big else STEP
		add_child(land)
		land.build(not id in ["lair", "burrow", "cult"])
		if id == "cult":        # every door open: the sheet shows all of it
			for c in Cult.CELLS:
				land.open_cell(c, true)
			land.roll_slab(true)
		var r: Rect2 = PLACES[id]
		var w := int(r.size.x / step)
		var h := int(r.size.y / step)
		var high := PackedFloat32Array()   # height, then distance to the nearest path
		var lane := PackedFloat32Array()
		var shut := PackedFloat32Array()   # how far outside the walkable ground
		for iz in h:
			for ix in w:
				var p := r.position + Vector2(ix + 0.5, iz + 0.5) * step
				high.append(land.height(p.x, p.y))
				lane.append(land.wild_d(p) if big else Dunmarrow.lane_d(p) if id == "village" else (Hollow.way_d(p) if stag else (99.0 if id == "cult" else Wilds.path_d(p))))
				shut.append(Greatwood.room(p) if big else Dunmarrow.walk_d(p) if id == "village" else (Hollow.room(p) if stag else (land.room(p) if id == "cult" else Wilds.open_d(p))))
		var f := FileAccess.open(out.path_join(id + ".bin"), FileAccess.WRITE)
		f.store_buffer(high.to_byte_array())
		f.store_buffer(lane.to_byte_array())
		f.store_buffer(shut.to_byte_array())
		f.close()
		var o := {"rect": [r.position.x, r.position.y, r.size.x, r.size.y], "w": w, "h": h, "blocks": land.blocks.map(func(b): return [b[0].x, b[0].y, b[1]] if b is Array else [b.x, b.y, b.z])}
		if id == "village":
			o["props"] = _props(land)
			o["rects"] = land.rects.map(func(q): return [q[0].x, q[0].y, q[1].x, q[1].y, q[2]])
			o["house"] = Dunmarrow.HOUSES.map(func(q): return [q["at"].x, q["at"].y, q["yaw"], q["w"], q["d"]]) + [[Dunmarrow.LONG.x, Dunmarrow.LONG.y, Dunmarrow.LONG_YAW, Dunmarrow.LONG_W, Dunmarrow.LONG_D], [Dunmarrow.MILL.x, Dunmarrow.MILL.y, PI, 6.6, 5.0], [Dunmarrow.BARN.x, Dunmarrow.BARN.y, PI, 8.0, 6.0], [Dunmarrow.STABLE.x, Dunmarrow.STABLE.y, 0.0, 10.5, 4.4]] + Dunmarrow.EXTRA.map(func(q): return [q[1].x, q[1].y, q[2], q[3], q[4]])
			o["chapel"] = [Dunmarrow.CHAPEL.x, Dunmarrow.CHAPEL.y]
			o["fence"] = Dunmarrow.FENCE.map(func(p): return [p.x, p.y])
			o["gaps"] = Dunmarrow.GAPS
			o["stream"] = range(int(r.position.y), int(r.end.y) + 1).map(func(z): return [Dunmarrow.stream_x(z), z])
		if big:
			o["props"] = _props(land)
			o["walls"] = Greatwood.RUIN_WALLS.map(func(q): return [Greatwood.RUIN.x + q[0].x, Greatwood.RUIN.y + q[0].y, Greatwood.RUIN.x + q[1].x, Greatwood.RUIN.y + q[1].y, q[2]])
			o["stream"] = range(int(r.position.y), int(r.end.y) + 1).map(func(z): return [Greatwood.brook_x(z), z])
		var j := FileAccess.open(out.path_join(id + ".json"), FileAccess.WRITE)
		j.store_string(JSON.stringify(o))
		j.close()
		print("MAP ", id, " ", w, "x", h, " blocks=", land.blocks.size())
		land.queue_free()
	get_tree().quit()


## The small things worth a mark on the map: [name, x, z, yaw, stretch].
func _props(land: Node) -> Array:
	var got := []
	var names := {}
	var models: Dictionary = land.get("_models") if land.get("_models") != null else {}
	for k in models:
		names[models[k]] = k
	for n in land.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if names.has(m.mesh) and String(names[m.mesh]).begins_with("p_"):
			got.append([names[m.mesh], m.global_position.x, m.global_position.z, m.global_rotation.y, m.scale.x])
	return got
