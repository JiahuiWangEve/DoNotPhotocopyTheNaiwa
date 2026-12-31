extends RefCounted
# Map the provided atlas into in-game sprites. The files on disk stay intact.
# We sample each cell inside the printed borders and resolve white as a colour key.
const CELLS = [
	Rect2i(), Rect2i(394,150,240,257), Rect2i(735,150,230,258), Rect2i(1066,152,241,258),
	Rect2i(), Rect2i(1746,150,240,259), Rect2i(49,589,255,262), Rect2i(389,589,244,262),
	Rect2i(733,591,240,260), Rect2i(1065,590,248,260), Rect2i(), Rect2i(1740,589,244,262),
	Rect2i(66,1028,210,262), Rect2i(), Rect2i(739,1032,220,259), Rect2i(1065,1036,249,258),
	Rect2i(1402,1040,244,250)
]
var pets: Array = []
var expressions: Array = []
var poses_by_name:Dictionary={}
var props: Array = []
var printer: Texture2D
var tomato: Texture2D
var tomato_paused: Texture2D
var icon: Texture2D

func _sprite(img: Image, keyed: bool, gilded: bool = false, clean_feet: bool = false) -> Texture2D:
	img.convert(Image.FORMAT_RGBA8)
	var pixels := img.get_data()
	var floor_start:=int(pixels.size()*0.865)
	for idx in range(0, pixels.size(), 4):
		var r := int(pixels[idx])
		var g := int(pixels[idx + 1])
		var b := int(pixels[idx + 2])
		if keyed:
			# The original studio floor is a warm grey, much darker than
			# pure white. Restrict its matte to the band below the ankles.
			if clean_feet and idx>floor_start:
				var coverage:=1.0-smoothstep(120.0,170.0,float(g))
				pixels[idx+3]=roundi(255.0*coverage)
				if coverage<=0.01:continue
				for channel in 3:
					pixels[idx+channel]=clampi(roundi((pixels[idx+channel]-228.0*(1.0-coverage))/coverage),0,255)
				continue
			var low := mini(r, mini(g, b))
			if low >= 246 or (low > 221 and maxi(r,maxi(g,b))-low < 14):
				pixels[idx+3] = 0
				continue
			if low > 217:
				pixels[idx+3] = clampi((246-low)*10,0,255)
		elif pixels[idx+3] < 60:
			pixels[idx+3] = 0
			continue
		if gilded and r > g and g > b:
			var t := g/255.0
			var shine := maxf(0,(t - 0.87)/0.13)
			pixels[idx] = mini(255, int(350*t))
			pixels[idx+1] = int(245.0*t*t)
			pixels[idx+2] = int(20.0*t + 193.0*shine*shine)
	img.set_data(img.get_width(),img.get_height(),false,Image.FORMAT_RGBA8,pixels)
	img = img.get_region(img.get_used_rect())
	img.fix_alpha_edges()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Reuse the same source textures for the drawn pose, click mask and physics.
# The supplied cards include a studio floor. Near the paws only saturated
# yellows and the dark edge under the feet belong to the character.
func _card(texture:Texture2D,cell:Rect2i,feet:int,soles:Array[Rect2]=[],eyes:Array[Vector2i]=[]) -> Texture2D:
	var img:=texture.get_image().get_region(cell)
	img.convert(Image.FORMAT_RGBA8)
	var rgba:=img.get_data()
	var ankles:=4*cell.size.x*(feet-cell.position.y)
	for i in range(0,rgba.size(),4):
		var r:=int(rgba[i])
		var g:=int(rgba[i+1])
		var b:=int(rgba[i+2])
		var low:=mini(r,mini(g,b))
		# Feather JPEG/WebP edges and unmix the white backing before filtering.
		var coverage:=1.-smoothstep(135.,238.,low)
		# Highlights inside the sockets must remain opaque as the lids close.
		if coverage<1. and not eyes.is_empty():
			var pos:=cell.position+Vector2i((i/4)%cell.size.x,i/(4*cell.size.x))
			for center in eyes:
				if pos.distance_squared_to(center)<=25*25: coverage=1.
		if i>=ankles-8*cell.size.x and i<ankles and not soles.is_empty():
			coverage=minf(coverage,smoothstep(55.,115.,r-b))
		if i>=ankles:
			coverage=minf(coverage,smoothstep(36.,93.,r-b))
			# The amber studio shadow is as saturated as the feet. Constrain
			# the mask below the belly to the two rounded soles in source texels.
			if coverage>0. and not soles.is_empty():
				var pixel:=i/4
				var p:=Vector2(cell.position+Vector2i(pixel%cell.size.x,pixel/cell.size.x))+Vector2(.5,.5)
				var mask:=0.
				for sole in soles:
					var x:=(p.x-sole.get_center().x)*2./sole.size.x
					var y:=maxf(0.,(p.y-sole.position.y)/sole.size.y)
					mask=maxf(mask,1.-smoothstep(.95,1.05,x*x+y*y*y))
				coverage=minf(coverage,mask)
		rgba[i+3]=roundi(255.*coverage)
		if coverage>.1 and coverage<1.:
			for ch in 3:
				rgba[i+ch]=clampi(roundi((rgba[i+ch]-(1.-coverage)*250.)/coverage),0,255)
	img.set_data(cell.size.x,cell.size.y,false,Image.FORMAT_RGBA8,rgba)
	return _sprite(img,false)

func setup():
	var poses:Image = load("res://assets/poses.png").get_image()
	for i in 3:
		expressions.append(_sprite(poses.get_region(Rect2i(i*512,58,512,934)),false))
	var sheet: Image = load("res://assets/family.png").get_image()
	var body: Image = load("res://assets/full.png").get_image()
	for i in 18:
		match i:
			0: pets.append(_sprite(load("res://assets/milkyfrog.png").get_image().get_region(Rect2i(48,40,418,789)),true,false,true))
			4, 10, 13: pets.append(_sprite(body.get_region(Rect2i([4,10,13].find(i)*512,110,512,819)),false))
			5: pets.append(_sprite(load("res://assets/pup-calm.png").get_image(),false))
			17: pets.append(_sprite(sheet.get_region(CELLS[7]),true,true))
			_: pets.append(_sprite(sheet.get_region(CELLS[i]),true))
	pets.append(_sprite(load("res://assets/deepmilk.png").get_image(),false))
	# Shared poses. Keep each foot on the same baseline.
	var snails:Image=load("res://assets/milksnail.png").get_image()
	var snail_frames:=[]
	for i in 30:
		var tile_rect:=Rect2i(i%5*360,i/5*256,360,256)
		if i in [19,20]:tile_rect=Rect2i(tile_rect.position+Vector2i(98,79),Vector2i(176,176))
		var pose:=snails.get_region(tile_rect)
		pose.fix_alpha_edges()
		pose.generate_mipmaps()
		snail_frames.append(ImageTexture.create_from_image(pose))
	pets.append(snail_frames[0])
	var glance:Image=load("res://assets/glance.png").get_image()
	var half:=glance.get_width()/2
	poses_by_name={
		"mini_air":pets[1],
		"mini_heart":_card(load("res://assets/mini-heart.jpg"),Rect2i(57,26,240,303),301,
			[Rect2(101,311,59,15),Rect2(197,311,57,15)]),
		"mini_fall":_card(load("res://assets/mini-fall.jpg"),Rect2i(10,98,407,241),301),
		"mini_fury":_card(load("res://assets/mini-fury.png"),Rect2i(128,53,439,525),532,
			[Rect2(210,551,103,25.5),Rect2(379,551,101,25.5)]),
		"bean_fury":_card(load("res://assets/bean-fury.webp"),Rect2i(75,80,113,109),171),
		"frog_fury":_sprite(load("res://assets/frog-fury.png").get_image(),false),
		"glance":_sprite(glance.get_region(Rect2i(0,0,half,glance.get_height())),false),
		"lower":_sprite(glance.get_region(Rect2i(half,0,half,glance.get_height())),false),
		"screen":expressions[1]
	}
	var paws:Image=load("res://assets/paws.png").get_image()
	poses_by_name["cat_swat"]=_sprite(load("res://assets/cat-swat.png").get_image(),false)
	var actions:=["dog_swat","mouse_bite","mouse_ouch"]
	var tile:=paws.get_size()/2
	for i in actions.size():
		var cell:=i+1
		var rect:=Rect2i(Vector2i(cell%2,cell/2)*tile,tile)
		poses_by_name[actions[i]]=_sprite(paws.get_region(rect),false)
	var look:Image=load("res://assets/look.png").get_image()
	var faces:=["seated","front_frog","front_hen","front_mouse"]
	tile=look.get_size()/2
	for i in faces.size():
		var rect:=Rect2i(Vector2i(i%2,i/2)*tile,tile)
		poses_by_name[faces[i]]=_sprite(look.get_region(rect),false)
	var encounter_sheet:Image=load("res://assets/encounters.png").get_image()
	var names:=["sniff","chomp","full","gulp","nest","lift"]
	for i in names.size():
		var cell:=Rect2i((i%3)*512,(i/3)*512,512,512)
		poses_by_name[names[i]]=_sprite(encounter_sheet.get_region(cell),false)
	# Six views around a vertical axis, from the face to the back.
	var cat_sheet:Image=load("res://assets/cat-turn.png").get_image()
	var turn:Array[Texture2D]=[]
	for i in 6:
		var cell:=Rect2i((i%3)*512,(i/3)*512,512,512)
		turn.append(_sprite(cat_sheet.get_region(cell),false))
	poses_by_name["cat_turn"]=turn
	var antics:Image=load("res://assets/antics.png").get_image()
	var variants:=["bunny_base","hen_flap","cube_cat","poo_frog","poo_gulp","pup_flat"]
	tile=antics.get_size()/Vector2i(3,2)
	for i in variants.size():
		var rect:=Rect2i(Vector2i(i%3,i/3)*tile,tile)
		poses_by_name[variants[i]]=_sprite(antics.get_region(rect),false)
	pets[1]=_card(load("res://assets/mini-calm.jpg"),Rect2i(25,6,294,347),319,
		[Rect2(78,333,76,18.5),Rect2(201,333,75,18.5)],
		[Vector2i(77,115),Vector2i(166,57)])
	# A stage may also run independently, e.g. the snapshot renderer.
	poses_by_name.snail=snail_frames
	pets[0].set_meta("extra_poses",poses_by_name)
	for i in 12:
		props.append(load("res://assets/props/desk3d.png" if i==7 else "res://assets/props/%d3d.png" % i))
	printer = load("res://assets/props/printer3d.png")
	tomato = load("res://assets/props/tomato3d.png")
	tomato_paused = load("res://assets/props/tomato_paused.png")
	icon = load("res://assets/milky-icon.png")
