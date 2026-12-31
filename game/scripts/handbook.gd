extends RefCounted
## Local coordinates match the compact panel. The host owns modal focus and input.
const TOPICS := {
	"nursery":["繁育室","Nursery","fuse"], "family":["家族图鉴","Family","book"],
	"shop":["商店","Shop","shop"], "settings":["设置","Settings","settings"],
	"timer":["番茄钟","Focus","timer"], "album":["纪念册","Album","camera"],
	"desk":["桌面场景","Scenes","menu"], "play":["游乐场","Playground","play"],
	"money":["奶币","Coins","coin"], "recipe":["配方簿","Recipes","copy"],
	"furn":["家具","Furniture","move"], "trait":["性格","Traits","star"],
	"dock":["小挂件","Widget","clock"], "panel":["大面板","Panel","stretch"],
	"inbox":["消息提醒","Inbox","folder"], "touch":["角色互动","Interactions","refresh"]
}

# Illustration, title, caption and paragraph. Only the two starters are pictured
# before discovery, even if the reader opens a later chapter from the index.
const LESSONS := {
	"nursery":[
		["frog + chick","选两位亲本","Pick two parents","A + B　→　？","A + B   →   ?",
		"点 A、B 的头像换亲本，同一位也能选两次。进度走完，新成员和奖励自动到账。两位亲本都会留下来。","Click portraits A and B to change parents. You can choose the same pet twice. When the ring fills, you get the new pet and its reward. Both parents stay."],
		["coin > egg","想快一点？","In a hurry?","首轮还剩 1 分钟，花 2 枚","First minute • 2 coins",
		"第一次加急每 30 秒花 1 枚奶币，一次最多推进 15 分钟。同一轮再加急，单价翻倍。下一轮恢复原价。","The first boost costs one coin per 30 seconds and skips up to 15 minutes. The rate doubles with each boost, then resets for the next round."],
		["chick > chick","再来一只同款","Want another one?","繁育室 · 原样复印","Nursery • Clone",
		"选「原样复印」，再选想要的成员。每复印一只，就能多摆一只同款。想找新成员，点「试个新组合」。","Choose Clone and pick a pet to make another copy for your desk. To meet someone new, click Try a new pair."]],
	"family":[
		["frog > frog","怎么让它出场？","Put a pet on your desk","点一次看详情，再点出场","Select, then click again",
		"点头像选中成员，再点一次放到桌上。右键头像收回一只。同种成员同时出场只算一份陪伴时长，收进托盘后暂停累计。","Click a portrait twice to select the pet and place it. Right-click to bring one back. Time together counts once per species and stops when the game is hidden in the tray."],
		["frog + frog","同款还能再加吗？","Can I add more?","繁育室 · 原样复印","Nursery • Clone",
		"每复印一只，就能多摆一只同款。桌上满了，先收回一只，或到「商店 → 场景」调高当前场景的人数上限，再回图鉴添加。","Each clone gives you one more pet to place. If the desk is full, take a pet back or raise the current scene’s limit in Shop → Scenes. Then add it here."],
		["chick + chick","问号后面是谁？","Who’s behind the question mark?","点问号看线索","Click ? for a clue",
		"还没见过的成员会藏在问号后面。点开详情找亲本线索，或回繁育室试试自己的搭配。","Click an unknown portrait for a clue about its parents. You can also try your own pairings in the Nursery."]],
	"shop":[
		["plant + tomato","买完去哪里用？","Where do my purchases go?","场景 · 功能 · 家具 · 性格","Scenes • Tools • Furniture • Traits",
		"在「场景」切换桌面、调整人数上限或进入游乐场。番茄钟和纪念册解锁后出现在侧栏。家具在商店摆放，性格也能从图鉴调整。","Open Scenes to switch layouts, set pet limits or enter the Playground. Focus and Album join the sidebar once unlocked. Place furniture here. Manage traits here or in Family."],
		["sofa + sofa","买一次能用几次？","How many can I use?","同款家具可重复摆放","Buy once, place many",
		"每种家具只需买一次。每买一种，下一种涨 20 枚奶币。功能永久解锁，性格按角色种类单独购买。","Buy each piece of furniture once and place copies of it. The next type costs 20 coins more. Tools stay unlocked. Buy traits separately for each species."]],
	"timer":[
		["tomato > pause","点番茄就能暂停","Pause with a click","点时间展开快捷操作","Click the time for controls",
		"右键小挂件开始学习，点番茄暂停或继续。自主节奏到点后继续计时。点时间选「进入休息」或「直接下一轮」，休息结束后手动继续。","Right-click the widget to start. Click the tomato to pause or resume. Flexible mode keeps counting after the bell. Click the time to take a break or start the next round."],
		["tomato + coin","专注也有奖励","Earn while you focus","每累计 5 分钟","Every 5 minutes",
		"每专注满 5 分钟，就能得到 2 枚奶币，繁育也会快 1 分钟。繁育暂停时先存下这段时间，继续后再抵扣。","Every five minutes of focus earns two coins and advances the Nursery by a minute. If breeding is paused, the bonus waits for you to resume."],
		["tomato","查看过去的专注","Focus history","点「全部记录」","Choose All records",
		"点「结束本次学习」看总专注时长。按场次查看各段明细，休息和暂停不计入总时长。旧记录请按日期查看。","End session to see your total focus time. Sessions shows each interval, excluding breaks and pauses from the total. Choose Calendar for older records."]],
	"album":[
		["frog > chick","还没有互动照？","No photos yet?","拖到搭档身上再松手","Drag one pet onto another",
		"找两只空闲的成员，把一只拖到另一只身上松手。多试几对，有些组合才有特殊互动。新互动和小剧场首次上演时会自动抓拍。","Drag one idle pet onto another and let go. Try a few pairs. Only some have special moves. The Album takes a close-up the first time an interaction or skit plays."],
		["cat + dog","再演一次","Watch it again","选中互动照，点「重演」","Pick a photo and replay",
		"选中互动照，点「重演」，原班演员会在相框里再演一次。点列表下方的箭头翻页。手动快照无法重演。纪念册保留最近 60 张。","Pick an interaction photo and click Replay to see the original cast perform in the frame. Use the arrows to turn pages. Snapshots are still images. The Album keeps the latest 60 photos."]],
	"settings":[
		["small > frog","桌面太挤怎么办？","Need more room?","角色缩放 · 显示器","Pet size • Monitor",
		"在设置首页用「角色缩放」调节奶家人的大小。接了多块屏幕，直接在「显示器」选它们待在哪一块。点左上角的场景名，还能调整出场人数。","Use Pet size on the main Settings page to resize pets. If you have multiple screens, choose one under Monitor. Click the scene name at the top left to adjust pet limits."],
		["frog","隐藏后怎么找回来？","Where did the menu go?","右键角色打开菜单","Right-click a pet",
		"隐藏 UI 会收起菜单和小挂件，角色和家具仍然在。右键角色或双击托盘图标打开菜单。置于桌面底层后，按 Win + D 看它们。","Hiding the controls leaves pets and furniture on your desktop. Right-click a pet or double-click the tray icon to reopen the menu. Press Win + D to see pets behind windows."]],
	"desk":[
		["frog chick small","想让它们在哪儿玩？","Where can pets roam?","桌角 · 横向 · 全桌面","Corner • Row • Full desktop",
		"桌角模式只占一小块，横向散步沿一条横线走，全桌面放养可以四处跑。用每个已解锁场景旁的加减号分别调人数上限，无需先切换场景。","Corner uses a small space. Horizontal walk follows a row. Full desktop roam covers the screen. Use + and − on each unlocked desktop scene to set its pet limit without switching."],
		["chick jump","想全屏玩一会儿？","Take over the screen","商店 · 场景 · 游乐场","Shop • Scenes • Playground",
		"在「场景」里解锁并进入游乐场，就能放心拖动角色。各场景共用已购家具，摆法单独保存。","Unlock and enter the Playground from Scenes to play without clicking your desktop. Each scene remembers its own layout and shares your furniture collection."]],
	"play":[
		["frog > chick","放心甩一甩","Give them a toss","拖起角色，松手","Drag a pet and release",
		"按住角色拖动，松手就能把它甩出去。试试让两位成员碰个面。点到游乐场的空白处也不会误触桌面。","Drag and release a pet to toss it. See what happens when two pets meet. Clicking an empty spot in the Playground won’t affect the desktop behind it."],
		["B > jump","把家具搬进来","Bring in furniture","从家具栏拖到空地","Drag from the shelf",
		"移到屏幕顶端点「家具」，或按 B。拖出一件已购家具，右键点缩略图收回一件。这里能放 8 件，摆法单独保存。","Move to the top and click Furniture, or press B. Drag out an owned item. Right-click its thumbnail to put one away. This layout saves up to eight pieces separately."],
		["frog chick","怎么回到桌面？","Back to the desktop","Esc 或鼠标右键","Esc or right-click",
		"按 Esc 或点右键，先取消正在摆放的家具，再收起家具栏。场上没有打开的面板时，再按一次就能回到桌面。","Press Esc or right-click to cancel placement, then again to close the shelf. Once the shelf is closed, do it once more to return to the desktop."]],
	"money":[
		["frog + coin","奶币从哪里来？","How do I earn coins?","初见 +20　重复 +32","New +20   Repeat +32",
		"挂机每分钟得 1 枚。第一次繁育出新成员得 20 枚，重复繁育或原样复印得 32 枚。奖励都会自动到账。","Earn a coin every minute. A new species earns 20 coins. Repeat births and clones earn 32 each. The coins go straight into your balance."],
		["tomato + coin","还有哪些赚法？","Other ways to earn","专注 5 分钟　+2","5 minutes of focus   +2",
		"每种特殊互动首次触发得 10 枚，还没买纪念册也能拿到。累计专注 5 分钟再得 2 枚，繁育也会快 1 分钟。","Discover a special interaction for 10 coins, even before you own the Album. Every five minutes of focus earns two more coins and advances the Nursery by a minute."],
		["coin > sofa","花在哪儿？","Where can I spend them?","加急 · 解锁 · 添家具","Boost • Unlock • Decorate",
		"在商店解锁场景、功能、家具和性格，也能在繁育室加急。想多放几件同款家具？买一次就够了。","Unlock scenes, tools, furniture and traits in the Shop, or speed things up in the Nursery. Buy a piece of furniture once to place multiple copies."]],
	"recipe":[
		["chick + chick","找个新组合","Find a new pairing","两个位置可以选同一种","One species, two parents",
		"点一条可用的配方，两个亲本就会自动放进 A、B。试试让两只奶鸡搭配。自己搭配时，如果没有对应配方，后代会跟随其中一位亲本。","Click an available recipe to fill both parent slots. Try pairing two Milky Roosters. If your own pairing has no matching recipe, the baby takes after one parent."]],
	"furn":[
		["sofa + plant","把家具摆到场上","Place your furniture","单击查看，再点摆放","Select, then click again",
		"选中已购家具，再点一次摆出一件。右键点缩略图收回一件。每个场景可放 8 件。游乐场里按 B 打开家具栏。","Select an owned item in the Shop, then click again to place it. Right-click its thumbnail to put one away. Each scene holds eight items. Press B to decorate the Playground."],
		["chick > sofa","让角色过去玩","Invite a visitor","单击家具，最近的角色过去","Click for the nearest pet",
		"单击家具，最近的空闲成员会过来使用。家具被挡住时，按住 Shift 拖动它。用完家具后，附近同伴也可能跟着变换心情。","Click furniture to call the nearest available pet. Hold Shift to drag furniture from behind a pet. Using furniture can also change the mood of nearby friends."]],
	"trait":[
		["frog + frog","同款也能性格不同","Same pet, different traits","性格按种类解锁","Unlock traits per species",
		"先选角色种类，再解锁性格。笑点低更易进入快乐模式，暴脾气更易进入愤怒模式，瞌睡虫更易进入懒惰模式。","Pick a species, then unlock a trait. Depending on the trait, pets are more likely to become happy, angry or sleepy."],
		["chick + chick","怎么调整数量？","Adjust the group","家族图鉴 · 选性格","Family • Traits",
		"在图鉴选中角色，点「选性格」。用每行的加减号调整这种性格的出场数。点「换入」替换一只，桌上总数不变。","Select a portrait in Family and open Traits. Use the plus and minus buttons on each row to change the count. Swap in replaces one pet without changing the total."]],
	"dock":[
		["frog + tomato","挂件上能点哪里？","What can I click?","头像看繁育，时间看专注","Portrait • Time",
		"点圆形进度打开繁育室。点小番茄暂停或继续，点时间展开快捷操作。菜单键展开大面板，点信封找回先前的消息。","The progress ring opens the Nursery. Click the tomato to pause or resume, or the time for controls. The menu opens the big panel. The envelope shows past messages."],
		["small > frog","摆到顺手的位置","Make it fit","拖顶部四点移动，拉四角缩放","Move at the top • Resize at corners",
		"桌角拖四点移动整排，到屏幕边缘继续拖可换边。横向散步时，上下拖调高度，左右拖换边。全桌面放养可自由移动挂件。","In Corner, move the row and drag past an edge to switch sides. In Horizontal walk, drag up or down to move the row, left or right to switch sides. In Full desktop roam, move the widget freely."]],
	"panel":[
		["panel","把窗口摆舒服","Make the panel your own","双击标题栏放大或还原","Double-click the title bar",
		"拖标题栏移动窗口，双击最大化或还原。拖圆角内的斜线等比缩放，对角保持原位。按 F1 看当前页教程，点右上角「收起」折回挂件。","Drag the title bar to move. Double-click to maximize or restore. Drag inside any corner to resize proportionally. Press F1 for page help. Click Fold to hide the panel."]],
	"inbox":[
		["frog + coin","错过了什么？","What did I miss?","点信封看最近消息","Open the envelope",
		"新成员到来和离线收获等重要消息会留在桌面上，点 × 收起。奖励已经到账，关掉消息也不会丢。点信封能翻看最近的记录。","Important news like new arrivals and offline rewards stays on the desktop. Click × to dismiss it. Your rewards are already yours. Open the envelope to read recent messages."],
		["chick chick chick","离开很久也没关系","Away for a while?","重复打印合并计数","Repeats are grouped",
		"连续复印同一种成员，短时间内的消息会合并计数。离线收获也会汇总。专注时，新成员的消息先收进信封，休息时再看。","Quick repeats of one pet share a receipt. Offline rewards are grouped too. During focus sessions, new arrivals wait in your inbox until your break."]],
	"touch":[
		["frog > chick","试试扔给另一只","Introduce two pets","单击回应，拖动再松手","Click or toss",
		"点一下角色，看看它怎么回应。拖动后松手，甩得越快飞得越远。想触发特殊互动，找两只空闲成员，把一只轻轻放到另一只身上。","Click a pet to see its reaction. The faster you drag it before letting go, the farther it flies. For special interactions, gently lower one idle pet onto another."]]
}

var topic:=""
var page:=0

func open(key:String) -> void:
	topic=key if TOPICS.has(key) else "index"
	page=0

func close() -> void:
	topic=""
	page=0

func is_open() -> bool:
	return not topic.is_empty()

func handle(id:String) -> void:
	if not is_open() or not id.begins_with("guide_"):return
	var key:=id.trim_prefix("guide_")
	match key:
		"close","done":close()
		"prev":page=maxi(page-1,0)
		"next":
			if topic!="index":page=mini(page+1,LESSONS[topic].size()-1)
		_:
			if key=="index" or TOPICS.has(key):open(key)

func draw(h) -> void:
	if not is_open():return
	h.surface(Rect2(96,68,672,370),h.PAPER,h.Finish.SHELL,23)
	h.btn("guide_close",Rect2(704,89,38,38),"",h.WHITE,h.INK,"close")
	var title:String=h.tx("玩法手册","Handbook")
	if topic!="index":title=h.local(TOPICS[topic])+h.tx(" · 玩法"," guide")
	h.label(title,124,108,22,h.INK,558,false,true)
	if topic=="index":
		_index(h)
		return
	var lessons:Array=LESSONS[topic]
	var entry:Array=lessons[page]
	h.well(Rect2(122,146,242,208),h.MILK,17)
	_diagram(h,entry[0])
	h.label(h.tx(entry[3],entry[4]),132,321,15,h.GREEN,222,true,true)
	var text:String=h.tx(entry[5],entry[6])
	var lines:=_wrap(text,h.ui_font)
	var y:=250-(lines.size()*26+13)*.5
	h.label(h.tx(entry[1],entry[2]),387,y,19,h.INK,355,false,true)
	for line in lines:
		h.label(line,387,y+37,16,h.SOFT,355)
		y+=26
	h.btn("guide_index",Rect2(122,375,120,37),h.tx("全部教程","All topics"))
	if page>0:h.btn("guide_prev",Rect2(527,375,38,37),"",h.WHITE,h.INK,"left")
	if lessons.size()>1:h.label("%d / %d"%[page+1,lessons.size()],569,393,15,h.SOFT,70,true)
	if page+1<lessons.size():
		h.btn("guide_next",Rect2(644,375,98,37),h.tx("下一页","Next"),h.MINT,h.GREEN)
	else:
		h.btn("guide_done",Rect2(644,375,98,37),h.tx("知道了","Got it"),h.MINT,h.GREEN)

func _index(h) -> void:
	var i:=0
	for key in TOPICS:
		var item:Array=TOPICS[key]
		var rect:=Rect2(122+(i%4)*157,149+floori(i/4.0)*68,148,54)
		var id:String="guide_"+key
		h.keycap(rect,h.WHITE,h.hover==id,12)
		var mid:=rect.get_center()
		h.ico(item[2],mid.x-53,mid.y,18,h.GREEN)
		h.label(h.local(item),mid.x-38,mid.y,15,h.INK,105,true,true)
		h.action(id,rect)
		i+=1

func _wrap(s:String,font:Font,width:=352) -> PackedStringArray:
	var paragraph:=TextParagraph.new()
	paragraph.width=width
	paragraph.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
	paragraph.add_string(s,font,16)
	var lines:=PackedStringArray()
	for i in paragraph.get_line_count():
		var span:=paragraph.get_line_range(i)
		lines.append(s.substr(span.x,span.y-span.x).strip_edges())
	return lines

func _diagram(h,s:String) -> void:
	var parts:=s.split(" ")
	var group:=parts.size()==3 and parts[1] not in ["+",">"]
	var stride:=72. if group else 68. if parts.size()==3 else 94.
	var x:=243.0-(parts.size()-1)*stride*.5
	for token in parts:
		var r:=Rect2(x-34,184,68,102) if group else Rect2(x-40,184,80,102)
		match token:
			"+",">":h.ico("plus" if token=="+" else "arrow",x,235,22,h.GREEN)
			"coin":h._coin(x,235,27.)
			"B":
				h.keycap(Rect2(x-22,213,44,44),h.WHITE)
				h.label("B",x-22,235,22,h.INK,44,true,true)
			"panel":
				h.keycap(Rect2(x-73,188,146,96),h.WHITE)
				h.box(Rect2(x-69,192,138,19),h.MINT,6)
				h.ico("move",x,202,15,h.GREEN)
				h.art(h.atlas.pets[0],Rect2(x-21,216,42,62))
				for dx in [-68,68]:
					for dy in [-43,43]:h.box(Rect2(x+dx-4,232+dy,8,8),h.GREEN,3)
			"tomato":h.art(h.atlas.tomato,r)
			"pause":h.art(h.atlas.tomato_paused,r)
			"sofa","jump","plant":h.art(h.atlas.props[{"sofa":0,"jump":1,"plant":8}[token]],r)
			_:
				var id:int={"frog":0,"small":0,"egg":2,"dog":5,"chick":9,"cat":11}[token]
				if h.d.counts[id]<=0:h._unknown_pet(x,235,53)
				else:h.art(h.atlas.pets[id],r.grow(-14) if token=="small" else r)
		x+=stride
