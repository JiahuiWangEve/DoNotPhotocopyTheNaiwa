extends RefCounted
static func draw(h):
	var offer:Dictionary=h.release_info
	var tag:String=offer.get("tag","")
	var version:="v"+str(ProjectSettings.get_setting("application/config/version"))
	var busy:bool=not h.updater._state.is_empty()
	h.surface(Rect2(102,31,660,442),h.PAPER,h.Finish.SHELL,26)
	h.art(h.atlas.icon,Rect2(133,57,49,49))
	h.label(h.tx("发现新版本  ","Update available  ")+"v"+tag.trim_prefix("v"),196,69,23,h.INK,495,false,true)
	var amount:="%.1f MB"%(int(offer.get("bytes",0))/1048576.)
	h.label(h.tx("当前版本  ","Installed  ")+version+"    ·    "+amount,197,97,14,h.SOFT,490)
	h.well(Rect2(131,122,602,220),h.WHITE,15)
	var start:int=h.release_page*h.RELEASE_ROWS
	for i in mini(h.RELEASE_ROWS,h.release_lines.size()-start):
		h.label(h.release_lines[start+i],146,144+i*25,16,h.INK,574)
	var pages:int=h._release_pages()
	if pages>1:
		if h.release_page>0:h.btn("release_prev",Rect2(577,351,39,28),"",h.WHITE,h.INK,"left")
		h.label("%d / %d"%[h.release_page+1,pages],617,365,14,h.SOFT,76,true,true)
		if h.release_page+1<pages:h.btn("release_next",Rect2(694,351,39,28),"",h.WHITE,h.INK,"right")
	h.label(h.tx("更新时会自动保存进度并重启游戏。","Your game will save and restart after downloading."),135,365,14,h.GREEN,435)
	h.btn("release_later",Rect2(348,396,172,45),h.tx("后台更新","Run in background") if busy else h.tx("稍后再说","Later"),h.WHITE)
	if busy:
		h.well(Rect2(535,396,197,45),h.MINT)
		h.label(h.updater.label_text(h.d.lang=="en"),535,418,16,h.INK,197,true,true)
	else:
		h.btn("release_install",Rect2(535,396,197,45),h.tx("立即更新","Update now"),h.SUN,h.INK,"",16)
