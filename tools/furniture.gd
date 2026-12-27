extends SceneTree
## Run from the Milkyfrog project with --headless --script ../tools/furniture.gd.
## This import only reads the two 3x2 atlases. Desk and printer are separate.

const ORDER := [["0","1","2","3","4","5"], ["6","8","9","10","11","tomato"]]
const CELL := 512
const SIZE := 448
const BODY := 416
const FLOOR_Y := 425
const MIN_ALPHA := 36
const OUTPUT := "res://assets/props/"
var source: String = get_script().resource_path.get_base_dir().get_base_dir().path_join("art-source")

func _extract(tile: Image) -> Image:
	tile.convert(Image.FORMAT_RGBA8)
	var px := tile.get_data()
	var count := CELL * CELL
	var index := PackedInt32Array()
	var queue := PackedInt32Array()
	index.resize(count)
	queue.resize(count)
	var cluster := 0
	var largest := 0
	var best := 0
	# Keep the connected silhouette and reject detached alpha noise. A blind
	# centre sample would land outside the upright handle of the treadmill.
	var offsets := PackedInt32Array([1,-1,CELL,-CELL])
	for start in count:
		if index[start] or px[4*start+3] < MIN_ALPHA:
			continue
		cluster += 1
		index[start] = cluster
		queue[0] = start
		var head := 0
		var tail := 1
		while head < tail:
			var id := queue[head]
			head += 1
			for offset in offsets:
				var other: int = id + offset
				if other < 0 or other >= count or index[other] or px[4*other+3] < MIN_ALPHA:
					continue
				if offset == 1 and other % CELL == 0:
					continue
				if offset == -1 and id % CELL == 0:
					continue
				index[other] = cluster
				queue[tail] = other
				tail += 1
		if tail > largest:
			largest = tail
			best = cluster
	if largest < 20000 or largest > 220000:
		push_error("Missing or unusable alpha in furniture tile")
		return null
	for i in count:
		var a := i*4+3
		if index[i] != best:
			px.encode_u32(i*4,0)
		else:
			px[a] = roundi(255.0 * smoothstep(35.0,230.0,px[a]))
	tile.set_data(CELL,CELL,false,Image.FORMAT_RGBA8,px)
	var crop := tile.get_used_rect()
	var cutout := tile.get_region(crop)
	cutout.fix_alpha_edges()
	var ratio := float(BODY) / maxi(crop.size.x,crop.size.y)
	var fit := Vector2i((Vector2(crop.size)*ratio).round())
	cutout.resize(fit.x,fit.y,Image.INTERPOLATE_CUBIC)
	var canvas := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	var anchor := Vector2i(roundi((SIZE-fit.x)*0.5),FLOOR_Y-fit.y)
	canvas.blit_rect(cutout,Rect2i(Vector2i.ZERO,fit),anchor)
	canvas.fix_alpha_edges()
	print("  source ",crop,"  normalized ",canvas.get_used_rect(),"  foreground ",largest)
	return canvas

func _init() -> void:
	var preview := Image.create_empty(1536,1024,false,Image.FORMAT_RGBA8)
	preview.fill(Color("fcf6e8"))
	for i in 2:
		var sheet := Image.load_from_file(source.path_join("furniture%d.png" % i))
		if sheet == null or sheet.get_size() != Vector2i(3*CELL,2*CELL) or sheet.detect_alpha() == Image.ALPHA_NONE:
			push_error("The source atlas must be a transparent 1536 by 1024 image")
			quit(1)
			return
		for cell in 6:
			var id: String = ORDER[i][cell]
			var tile := sheet.get_region(Rect2i(Vector2i(cell%3,cell/3)*CELL,Vector2i(CELL,CELL)))
			print("Prop ",id)
			var img := _extract(tile)
			if img == null or img.save_png(OUTPUT+id+"3d.png") != OK:
				quit(1)
				return
			img.resize(248,248,Image.INTERPOLATE_LANCZOS)
			var xy := Vector2i(cell%3+3*i,cell/3)*256
			for dark in 2:
				var origin := xy + Vector2i(0,512*dark)
				if dark:
					preview.fill_rect(Rect2i(origin,Vector2i(256,256)),Color("2b332d"))
				preview.blend_rect(img,Rect2i(0,0,248,248),origin+Vector2i(4,4))
	preview.save_png(source.path_join("furniture-check.png"))
	quit(0)
