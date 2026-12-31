extends RefCounted
const Book=preload("res://scripts/study_book.gd")
var opened:=false
var summary:=false
var interrupted:=false

func close():
	opened=false
	summary=false
	interrupted=false

func show_result(d):
	opened=not d.studies.is_empty()
	summary=opened
	interrupted=false

func draw(h):
	var d:Dictionary=h.d
	var result:bool=summary and not d.studies.is_empty()
	var idle:bool=d.phase=="idle"
	var ready:bool=d.phase=="ready"
	var working:bool=d.phase in ["focus","extra"]
	var extra:bool=d.phase=="extra"
	var current:Dictionary=d.studies.back() if result else d.study
	var total:=float(current.get("total",0.))
	h.surface(Rect2(0,0,320,200),h.PAPER,h.Finish.SHELL,21)
	if result:
		h.art(h.atlas.poses_by_name.mini_heart,Rect2(17,13,52,68))
	else:
		h.art(h.atlas.tomato_paused if d.paused else h.atlas.tomato,Rect2(15,17,56,56),h.timer_tint())
		if not idle and not ready:h.action("quick_pause",Rect2(12,12,62,65))
	var heading:String=h.phase_label()
	if result:heading=h.tx("本次学习结束","Study complete")
	elif interrupted and d.paused:heading=h.tx("已自动暂停","Paused while away")
	elif ready:heading=h.tx("休息结束","Break over")
	elif extra and not d.paused:heading=h.tx("到点了，继续计时中","Overtime")
	h.label(heading,80,27,15,h.GREEN,182,false,true)
	var clock:String=Book.clock(total) if result else h.watch()
	if ready:clock=h.tx("继续学习吗？","Ready to focus?")
	h.label(clock,79,57,25,h.INK,215,false,true)
	h.btn("quick_close",Rect2(270,12,35,31),"×",h.WHITE,h.SOFT,"",21)
	h.well(Rect2(15,85,290,35),h.MILK,10)
	if result:
		h.label(h.tx("完成 %d 个番茄   ·   获得 %d 奶币","%d full rounds   ·   %d coins")%[current.rounds,current.coins],20,102,14,h.GREEN,280,true,true)
	elif idle:
		h.label(h.tx("专注 %d 分钟   ·   短休 %d 分钟","Focus %d min   ·   Break %d min")%[d.focus_min,d.short_min],21,102,14,h.SOFT,278,true)
	else:
		h.label(h.tx("本次已学","Studied"),29,102,14,h.SOFT,124)
		h.label(Book.clock(total),151,102,18,h.GREEN,138,true,true)
	var left:=Rect2(15,130,140,37)
	var right:=Rect2(165,130,140,37)
	var footer:String=h.tx("结束本次学习","End session")
	if result:
		if not h.model.study_book.undo.is_empty():h.btn("quick_undo",left,h.tx("撤销结束","Undo"),h.WHITE)
		else:h.btn("quick_start",left,h.tx("新一次学习","New session"),h.WHITE)
		h.btn("quick_close_done",right,h.tx("完成","Done"),h.SUN)
		footer=h.tx("本次明细","View details")
	elif idle:
		h.btn("quick_start",left,h.tx("开始学习","Start focus"),h.SUN)
		h.btn("quick_break",right,h.tx("进入休息","Take a break"))
		footer=h.tx("番茄钟设置与记录","Timer and history")
	elif working:
		h.btn("quick_break",left,h.tx("进入休息","Take a break"),h.SUN)
		if extra:h.btn("quick_start",right,h.tx("直接下一轮","Next round"))
		else:h.btn("quick_toggle",right,h.tx("继续学习","Resume") if d.paused else h.tx("暂停计时","Pause"))
	elif ready:
		h.btn("quick_start",Rect2(15,130,290,37),h.tx("继续学习","Back to focus"),h.SUN)
	else:
		h.btn("quick_start",left,h.tx("继续学习","Back to focus"),h.SUN)
		h.btn("quick_toggle",right,h.tx("继续休息","Resume break") if d.paused else h.tx("暂停休息","Pause break"))
	var key:="quick_details" if result else ("quick_settings" if idle else "quick_end")
	h.label(footer,30,182,13,h.INK if h.hover==key else h.SOFT,260,true,true)
	h.action(key,Rect2(30,169,260,27))
