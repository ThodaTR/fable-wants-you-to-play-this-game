class_name DebugTools
extends RefCounted
## Debug-only helpers: screenshot, glyph sheet, overlap report.


static func shot_and_quit(node: Node, path: String, delay: float) -> void:
	await node.get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var err: Error = node.get_viewport().get_texture().get_image().save_png(path)
	if err != OK:
		push_error("could not save screenshot: %s" % error_string(err))
	node.get_tree().quit()


## Prints every pair of groups whose letters come closer than their sizes allow.
static func report_overlaps(groups: Array[Calligram]) -> void:
	var pts: Array = []
	for gi in groups.size():
		for gp in groups[gi].glyph_points():
			pts.append([gp[0], gp[1], gi])
	var hits: Dictionary = {}
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			if pts[i][2] == pts[j][2]:
				continue
			var limit: float = (float(pts[i][1]) + float(pts[j][1])) * 0.42
			if (pts[i][0] as Vector2).distance_to(pts[j][0]) < limit:
				var key: String = "%s / %s" % [_name(groups[pts[i][2]]), _name(groups[pts[j][2]])]
				if not hits.has(key):
					hits[key] = pts[i][0]
	print("LAYOUT groups=%d glyphs=%d overlaps=%d" % [groups.size(), pts.size(), hits.size()])
	for key in hits:
		print("LAYOUT overlap %s at %s" % [key, hits[key]])


static func _name(c: Calligram) -> String:
	if c is Stranger:
		return "yabancı(%s)" % (c as Stranger).entry.thing.name
	if c.thing != null:
		return c.thing.name
	return c.words[0].text if not c.words.is_empty() else "?"


## Turkish letters hollow, filled and italic, in three sizes, around a point.
static func add_glyph_sheet(parent: Node2D, around: Vector2) -> void:
	var rows: Array[Dictionary] = [
		{"text": "çğıİöşü ÇĞÖŞÜ âîû", "size": 72, "fill": 0.0, "italic": false},
		{"text": "çğıİöşü ÇĞÖŞÜ âîû", "size": 72, "fill": 1.0, "italic": false},
		{"text": "çğıİöşü ÇĞÖŞÜ âîû", "size": 52, "fill": 0.0, "italic": true},
		{"text": "kuşçu ığdır İstanbul öğüt AVAT fi", "size": 40, "fill": 0.5, "italic": false},
	]
	for i in rows.size():
		var w: WordNode = WordNode.new()
		w.text = rows[i]["text"]
		w.font_size = rows[i]["size"]
		w.fill = rows[i]["fill"]
		w.italic = rows[i]["italic"]
		w.position = around + Vector2(0.0, -230.0 + i * 120.0)
		parent.add_child(w)
