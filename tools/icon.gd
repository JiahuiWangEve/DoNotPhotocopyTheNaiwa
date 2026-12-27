extends SceneTree
## Run from the game project with --headless --script ../tools/icon.gd.
## The large PNG and every native Windows size come from the same alpha matte.
const SIZES := [16,20,24,32,40,48,64,96,128,256]
const OUT := "res://assets/milky-icon"
var source: String = get_script().resource_path.get_base_dir().get_base_dir().path_join("art-source")

func _master(raw: Image) -> Image:
	raw.convert(Image.FORMAT_RGBA8)
	var px := raw.get_data()
	for i in range(3,px.size(),4):
		px[i] = roundi(255.0 * smoothstep(97.0,228.0,px[i]))
	raw.set_data(raw.get_width(),raw.get_height(),false,Image.FORMAT_RGBA8,px)
	var bounds := raw.get_used_rect()
	print("Main alpha bounds ",bounds)
	var cut := raw.get_region(bounds)
	cut.fix_alpha_edges()
	var scale := 984.0 / maxi(bounds.size.x,bounds.size.y)
	var fit := Vector2i((Vector2(bounds.size)*scale).round())
	cut.resize(fit.x,fit.y,Image.INTERPOLATE_LANCZOS)
	var master := Image.create_empty(1024,1024,false,Image.FORMAT_RGBA8)
	master.blit_rect(cut,Rect2i(Vector2i.ZERO,fit),(master.get_size()-fit)/2)
	master.premultiply_alpha()
	return master

func _sample(master: Image, size: int) -> Image:
	var icon := master.duplicate() as Image
	while icon.get_width() >= size * 2:
		icon.shrink_x2()
	if icon.get_width() != size:
		icon.resize(size,size,Image.INTERPOLATE_LANCZOS)
	var px := icon.get_data()
	for i in range(0,px.size(),4):
		var alpha := px[i+3]
		if alpha < 3:
			px.encode_u32(i,0)
		elif alpha < 255:
			for j in 3:
				px[i+j] = mini(255,roundi(px[i+j]*255.0/alpha))
	icon.set_data(size,size,false,Image.FORMAT_RGBA8,px)
	icon.fix_alpha_edges()
	return icon

func _init() -> void:
	var raw := Image.load_from_file(source.path_join("icon.png"))
	if raw == null or raw.detect_alpha() == Image.ALPHA_NONE:
		push_error("Missing transparent icon source")
		quit(1)
		return
	var master := _master(raw)
	if _sample(master,512).save_png(OUT+".png") != OK:
		quit(2)
		return
	var f := FileAccess.open(OUT+".ico",FileAccess.WRITE)
	if not f:
		quit(3)
		return
	f.store_16(0)
	f.store_16(1)
	f.store_16(SIZES.size())
	var offset := 6 + SIZES.size()*16
	var pngs: Array[PackedByteArray] = []
	var preview := Image.create_empty(650,304,false,Image.FORMAT_RGBA8)
	preview.fill(Color("fff7e6"))
	preview.fill_rect(Rect2i(0,152,650,152),Color("2a2a2a"))
	var x := 26
	for s in SIZES:
		var img := _sample(master,s)
		var data := img.save_png_to_buffer()
		pngs.append(data)
		f.store_8(s%256)
		f.store_8(s%256)
		f.store_16(0)
		f.store_16(1)
		f.store_16(32)
		f.store_32(data.size())
		f.store_32(offset)
		offset += data.size()
		if s <= 128:
			for row in 2:
				preview.blend_rect(img,Rect2i(0,0,s,s),Vector2i(x,76+row*152-s/2))
			x += s+16
	for png in pngs:
		f.store_buffer(png)
	f.close()
	var cfg := ConfigFile.new()
	if cfg.load(OUT+".png.import") != OK:
		cfg.set_value("remap","importer","texture")
		cfg.set_value("remap","type","CompressedTexture2D")
	cfg.set_value("params","mipmaps/generate",true)
	cfg.set_value("params","compress/mode",0)
	cfg.set_value("params","process/fix_alpha_border",true)
	cfg.save(OUT+".png.import")
	print("Icon sizes ",SIZES)
	preview.save_png(source.path_join("icon-check.png"))
	quit(0)
