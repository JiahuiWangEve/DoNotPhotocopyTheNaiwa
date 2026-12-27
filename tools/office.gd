extends SceneTree
func _prop(sheet: Image, rect: Rect2i, start: Vector2i) -> ImageTexture:
	# Only keep the contiguous body of each object. This also excludes detached alpha specks.
	var pic := sheet.get_region(rect)
	pic.convert(Image.FORMAT_RGBA8)
	var raw := pic.get_data()
	var w := pic.get_width()
	var n := w * pic.get_height()
	var visited := PackedByteArray()
	visited.resize(n)
	var q := PackedInt32Array()
	q.resize(n)
	q[0] = start.x + start.y * w
	visited[q[0]] = 1
	var head := 0
	var tail := 1
	var offsets := PackedInt32Array([-1,1,-w,w])
	while head < tail:
		var id := q[head]
		head += 1
		for offset in offsets:
			var other: int = id + offset
			if other >= 0 and other < n and not visited[other] and raw[4*other+3] >= 123:
				visited[other] = 1
				q[tail] = other
				tail += 1
	for i in n:
		var a := i*4+3
		raw[a] = int(255.0 * smoothstep(122.0,230.0,float(raw[a]))) if visited[i] else 0
	pic.set_data(w,pic.get_height(),false,Image.FORMAT_RGBA8,raw)
	pic = pic.get_region(pic.get_used_rect())
	pic.fix_alpha_edges()
	pic.generate_mipmaps()
	print("Prop ", pic.get_size(), " body ", tail)
	return ImageTexture.create_from_image(pic)

func _init():
	var sheet:=Image.load_from_file("res://assets/office.png")
	var printer:=_prop(sheet,Rect2i(0,0,850,sheet.get_height()),Vector2i(409,491))
	var desk:=_prop(sheet,Rect2i(850,0,sheet.get_width()-850,sheet.get_height()),Vector2i(405,497))
	for pair in [[printer,"printer"],[desk,"desk"]]:
		var img:Image=pair[0].get_image()
		img.clear_mipmaps()
		img.resize(448,roundi(448.0*img.get_height()/img.get_width()),Image.INTERPOLATE_LANCZOS)
		print("Saved ",pair[1]," ",img.get_size()," ",img.save_png("res://assets/props/"+pair[1]+"3d.png"))
	quit()
