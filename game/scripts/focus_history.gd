extends RefCounted
# View state only. Aggregates and new session details live in the save.
const ROWS:=5
var opened:=false
var months:Array=[]
var today:=""
var date:=""
var first_weekday:=0
var last_day:=0
var latest:=""
var row_page:=0
var day_count:=-1

func refresh(model,force:=false):
	var now:String=model._day(Time.get_unix_time_from_system())
	if not force and today==now and day_count==model.data.days.size():return
	var follow_today:=today==date
	today=now
	var found:={today.left(7):true}
	latest=""
	day_count=model.data.days.size()
	for key in model.data.days:
		found[key.left(7)]=true
		if key>latest:latest=key
	months=found.keys()
	months.sort()
	if force:_select(latest if not latest.is_empty() else today)
	elif follow_today and date!=today:_select(today)

func _select(key:String):
	date=key
	row_page=0
	var first:=Time.get_unix_time_from_datetime_string(date.left(7)+"-01")
	first_weekday=posmod(int(Time.get_date_dict_from_unix_time(first).weekday)-1,7)
	last_day=32-int(Time.get_date_dict_from_unix_time(first+31*86400).day)

func _select_month(model,index:int):
	if index<0 or index>=months.size():return
	var month:String=months[index]
	if month==today.left(7):
		_select(today)
		return
	for day in range(31,0,-1):
		var key:=month+"-%02d"%day
		if model.data.days.has(key):
			_select(key)
			return

func _pages(d)->int:
	return ceili(d.focus_sessions.get(date,[]).size()/float(ROWS))

func handle(model,id:String):
	if id=="history_open":
		opened=true
		by_run=false
		refresh(model,true)
		return
	if not opened:return
	match id:
		"history_runs":
			by_run=true
			chosen=0
			part_page=0
		"history_calendar":by_run=false
		"history_run_newer","history_run_older":
			chosen=clampi((floori(chosen/float(SLOTS))+(1 if id=="history_run_older" else -1))*SLOTS,0,maxi(0,_count(model.data)-1))
			part_page=0
		"history_part_prev":part_page=maxi(0,part_page-1)
		"history_part_next":part_page+=1
		"history_back":opened=false
		"history_today":_select(today)
		"history_prev":_select_month(model,months.find(date.left(7))-1)
		"history_next":_select_month(model,months.find(date.left(7))+1)
		"history_earlier":row_page=mini(row_page+1,maxi(0,_pages(model.data)-1))
		"history_later":row_page=maxi(0,row_page-1)
		_:
			if id.begins_with("history_pick_"):
				chosen=int(id.trim_prefix("history_pick_"))
				part_page=0
			if id.begins_with("history_day_"):
				var day:=int(id.trim_prefix("history_day_"))
				if day>=1 and day<=last_day:_select(date.left(7)+"-%02d"%day)

func _time(h,seconds:float)->String:
	var s:=floori(seconds+.001)
	if s<60:return h.tx("%d 秒","%d sec")%maxi(1,s)
	if s<3600:return h.tx("%d 分钟","%d min")%(s/60) if s%60==0 else h.tx("%d 分 %02d 秒","%dm %02ds")%[s/60,s%60]
	return h.tx("%d 小时 %02d 分","%dh %02dm")%[s/3600,(s/60)%60]


const SLOTS:=5
const Book=preload("res://scripts/study_book.gd")
var by_run:=false
var chosen:=0
var part_page:=0

func _count(d)->int:
	return d.studies.size()+int(not d.study.is_empty())

func _entry(d,index:int)->Dictionary:
	if not d.study.is_empty():
		if index==0:return d.study
		index-=1
	return d.studies[d.studies.size()-1-index]

func _runs(h):
	var d:Dictionary=h.d
	var n:=_count(d)
	h.well(Rect2(205,132,272,343),h.MILK,15)
	h.well(Rect2(489,132,339,343),h.MILK,15)
	if n==0:
		h.label(h.tx("还没有学习场次","No sessions yet"),218,260,17,h.INK,245,true,true)
		h.label(h.tx("开始学习后自动记录","Start focusing to log a session"),218,293,14,h.SOFT,245,true)
		h.label(h.tx("旧记录保留在「按日期」","Find past records under Calendar"),496,270,15,h.GREEN,322,true,true)
		return
	chosen=clampi(chosen,0,n-1)
	var page:=floori(chosen/float(SLOTS))
	for i in mini(SLOTS,n-page*SLOTS):
		var index:=page*SLOTS+i
		var row:=_entry(d,index)
		var y:=146+i*55
		var id:="history_pick_"+str(index)
		var rect:=Rect2(218,y,246,50)
		if index==chosen or h.hover==id:h.keycap(rect,h.MINT if index==chosen else h.WHITE,false,10)
		h.action(id,rect)
		var until:String=Book.stamp_text(row.end, int(row.start)/86400!=int(row.end)/86400) if row.has("end") else h.tx("进行中","Live")
		var start:=Time.get_datetime_string_from_unix_time(int(row.start),true).left(16)
		h.label(start+" – "+until,228,y+14,13,h.INK,226,false,true)
		h.label(Book.clock(row.total)+h.tx("   ·   %d 个番茄","   ·   %d rounds")%row.rounds,228,y+35,14,h.GREEN,224)
	if page>0:h.btn("history_run_newer",Rect2(222,430,36,30),"",h.WHITE,h.INK,"left")
	h.label("%d / %d"%[page+1,ceili(float(n)/SLOTS)],262,445,14,h.INK,160,true,true)
	if (page+1)*SLOTS<n:h.btn("history_run_older",Rect2(424,430,36,30),"",h.WHITE,h.INK,"right")
	var selected:=_entry(d,chosen)
	h.label(h.tx("本次已学","Studied"),509,161,14,h.GREEN,105,false,true)
	h.label(Book.clock(selected.total),628,161,23,h.INK,178,true,true)
	h.rule(507,187,300)
	for i in 4:
		h.label(h.local([["开始","Start"],["专注","Focus"],["暂停","Pause"],["休息","Break"]][i]),500+79*i,209,13,h.SOFT,78,true,true)
	var parts:Array=selected.parts
	var pages:=ceili(float(parts.size())/SLOTS)
	part_page=clampi(part_page,0,pages-1)
	for i in mini(SLOTS,parts.size()-part_page*SLOTS):
		var part:Dictionary=parts[i+part_page*SLOTS]
		var texts:=[Book.stamp_text(part.at),Book.clock(part.work),Book.clock(part.pause),Book.clock(part.rest)]
		for j in 4:
			h.label(texts[j],500+j*79,240+34*i,14,h.GREEN if j==1 else h.INK,78,true,j==1)
	h.rule(507,398,300)
	if part_page>0:h.btn("history_part_prev",Rect2(508,426,36,30),"",h.WHITE,h.INK,"left")
	if part_page+1<pages:h.btn("history_part_next",Rect2(770,426,36,30),"",h.WHITE,h.INK,"right")
	h.label(h.tx("%d 段专注   ·   %d 奶币","%d intervals   ·   %d coins")%[parts.size(),selected.coins],548,441,14,h.GREEN,218,true,true)

func draw(h):
	var month:=date.left(7)
	var index:=months.find(month)
	h.label(h.tx("全部记录","Focus history"),206,99,20,h.INK,160,false,true)
	h.btn("history_runs",Rect2(363,81,108,35),h.tx("按场次","Sessions"),h.SUN if by_run else h.WHITE)
	h.btn("history_calendar",Rect2(481,81,108,35),h.tx("按日期","Calendar"),h.WHITE if by_run else h.SUN)
	if not by_run:h.btn("history_today",Rect2(622,81,78,35),h.tx("今天","Today"),h.WHITE)
	h.btn("history_back",Rect2(712,81,116,35),h.tx("返回计时","Back to timer"),h.MINT,h.GREEN)
	if by_run:
		_runs(h)
		return
	h.well(Rect2(205,132,357,343),h.MILK,15)
	if index>0:h.btn("history_prev",Rect2(222,146,39,31),"",h.WHITE,h.INK,"left")
	if index+1<months.size():h.btn("history_next",Rect2(506,146,39,31),"",h.WHITE,h.INK,"right")
	h.label(h.tx("%s 年 %d 月","%s / %02d")%[month.left(4),int(month.right(2))],270,161,18,h.INK,227,true,true)
	var headings:Array=["Mo","Tu","We","Th","Fr","Sa","Su"] if h.d.lang=="en" else ["一","二","三","四","五","六","日"]
	for i in 7:h.label(headings[i],223+46*i,197,13,h.SOFT,44,true,true)
	var sum_sec:=0.
	for i in last_day:
		var cell:=first_weekday+i
		var day:=i+1
		var key:=month+"-%02d"%day
		var seconds:=float(h.d.days.get(key,0.))
		sum_sec+=seconds
		var id:="history_day_%d"%day
		var rect:=Rect2(225+46*(cell%7),213+36*(cell/7),40,32)
		var c:=rect.get_center()
		if key==date:h.keycap(rect,h.SUN,false,10)
		elif h.hover==id:h.keycap(rect,h.WHITE,true,10)
		elif key==today:h.box(rect,h.PAPER,10,h.GREEN,1.)
		var ink:Color=h.INK if key==date or seconds>0 else h.SOFT
		h.label(str(day),rect.position.x,c.y-2,15,ink,40,true,seconds>0 or key==date)
		if seconds>0:h.draw_circle(c+Vector2(0,10),2.5,h.GREEN,true,-1.,true)
		h.action(id,rect.grow(1))
	h.rule(225,433,317)
	h.label(h.tx("当月专注","Monthly total"),226,452,14,h.SOFT,126)
	h.label(_time(h,sum_sec) if sum_sec>0 else h.tx("0 分钟","0 min"),352,452,15,h.GREEN,185,true,true)
	_draw_day(h)

func _draw_day(h):
	var total:=float(h.d.days.get(date,0.))
	var rows:Array=h.d.focus_sessions.get(date,[])
	var pages:=_pages(h.d)
	h.well(Rect2(575,132,254,343),h.MILK,15)
	h.label(date,594,160,16,h.INK,156,false,true)
	if date==today:h.label(h.tx("今天","Today"),751,160,14,h.GREEN,58,true,true)
	h.label(_time(h,total) if total>0 else h.tx("0 分钟","0 min"),593,193,23,h.GREEN,218,false,true)
	h.rule(592,216,219)
	if rows.is_empty():
		h.art(h.atlas.tomato,Rect2(669,271,66,66))
		var caption:String=h.tx("这天还没有专注记录","No focus recorded this day")
		if total>0:caption=h.tx("旧记录仅保留当日合计","Only the daily total was saved")
		h.label(caption,589,364,14,h.SOFT,226,true)
		return
	h.label(h.tx("开始时间","Start time"),594,236,13,h.SOFT,88)
	h.label(h.tx("专注时长","Focused"),697,236,13,h.SOFT,113,true)
	for i in ROWS:
		var j:=rows.size()-1-(row_page*ROWS+i)
		if j<0:break
		var row:Array=rows[j]
		var y:=265+i*32
		var at:=int(row[0])
		var active:bool=j==rows.size()-1 and date==h.d.focus_day
		h.label("%02d:%02d"%[at/3600,(at/60)%60],595,y,15,h.INK,77,false,true)
		if active:h.ico("pause" if h.d.paused else "play",667,y,14,h.GREEN)
		h.label(_time(h,row[1]),688,y,15,h.GREEN,130,true,true)
	var legacy:=total
	for row in rows:legacy-=row[1]
	if legacy>.01:h.label(h.tx("另有旧记录  %s","Previous total  %s")%_time(h,legacy),591,416,12,h.SOFT,222,true)
	if pages>1:
		if row_page>0:h.btn("history_later",Rect2(592,433,38,29),"",h.WHITE,h.INK,"left")
		h.label("%d / %d"%[row_page+1,pages],631,447,14,h.INK,142,true,true)
		if row_page+1<pages:h.btn("history_earlier",Rect2(774,433,38,29),"",h.WHITE,h.INK,"right")
