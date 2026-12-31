extends "res://tests/menu_test.gd"

class MockRelease extends "res://scripts/updater.gd":
	var accepted:=0
	var connections:=0
	var data:Dictionary
	func _supported()->bool:return true
	func _fetch(owner_node:Node,url:String,out:String="")->Array:
		connections+=1
		if url!=API or not out.is_empty():return []
		await owner_node.get_tree().process_frame
		return [HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify(data).to_utf8_buffer()]
	func _run(owner_node:Node,_exe:String,_pid:int,_asset_info:Dictionary)->String:
		accepted+=1
		await owner_node.get_tree().process_frame
		return "network"

func _run():
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.cfg.mute=true
	game.note_time=0.
	game.cfg.hide_ui=true
	game._fold()
	var mock:=MockRelease.new()
	game.updater=mock
	var tag:="v99.0.0"
	var url:="https://github.com/"+mock.REPO+"/releases/download/"+tag+"/"+mock.PACKAGE
	var asset:={"name":mock.PACKAGE,"browser_download_url":url,"id":125,"url":mock.ASSETS+"125","size":60687388,"digest":"sha256:"+"ab".repeat(32),"state":"uploaded"}
	var body:="## 游乐场开放了\n- 商店里可以解锁游乐场，全屏和奶家人玩。按 Esc 或右键返回。\n- 从第一轮繁育就能用奶币加急。还剩 1 分钟时，花 2 枚就够了。\n- 未解锁的成员会藏在问号后面，等你亲自发现。\n\n## 互动修复\n- 路过的角色会从演员身后穿过，组合动画不会再被撞断。\n- 调整了大耳奶兔的耳根颜色和阴影。"
	mock.data={"tag_name":tag,"draft":false,"prerelease":false,"assets":[asset],"body":body}
	await _settle()
	_check(mock.connections==0 and game.testing,"isolated startup")
	for state in ["network","latest","invalid"]:
		game._release_checked(state,true)
		_check(not game.release_open and not game.show_panel and game.note_time<=0,"silent "+state)
	var result:=await mock.check_release(game)
	_check(result=="available" and mock.connections==2 and mock.accepted==0,"only both metadata checks before confirmation")
	game.drag_window=true
	game._release_checked(result,true)
	_check(game._release_pending and not game.release_open,"defer while dragging")
	game.drag_window=false
	await _settle()
	_check(game.release_open and not game.cfg.panel and game.show_panel,"temporary dialog over folded desktop")
	_check(game.release_lines[0]=="游乐场开放了" and game.release_lines.size()>=7,"release title and body")
	_check(not game.stage.is_processing_input() and not game.hits.has("toggle"),"dialog isolates underlying controls")
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if not folder.is_empty():
		var img:=root.get_texture().get_image()
		var k:=Vector2(img.get_size())/Vector2(root.content_scale_size)
		var rect:=Rect2i(Vector2i(game.windows.panel.position*k),Vector2i(game.windows.panel.size*k))
		_check(img.get_region(rect).save_png(folder.path_join("Milkyfrog-Update-Example.png"))==OK,"save sample")
	await _click("release_later")
	_check(mock.accepted==0 and not game.show_panel and game.stage.is_processing_input(),"later restores folded state")
	game._goto(6)
	mock.offer.notes="更新记录中的一个很长的条目。".repeat(44)+"\n最后一句"
	await _settle()
	await _click("update")
	_check(game.release_open and game._release_pages()>1,"reopen with long notes")
	await _click("release_next")
	_check(game.release_page==1 and game.release_lines[-1]=="最后一句","full release available")
	await _click("release_prev")
	_check(game.release_page==0,"previous page")
	var esc:=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	root.push_input(esc,true)
	await _settle()
	_check(not game.release_open and game.page==6 and game.show_panel and mock.accepted==0,"Esc returns to settings")
	mock.offer.notes=""
	await _click("update")
	_check(not game.release_lines.is_empty() and game.release_lines[0].contains("公告"),"empty notes fallback")
	await _click("release_install")
	_check(mock.accepted==0 and game.update_status=="unsupported" and not game.release_open,"test session cannot install")
	_check(await mock.accept_release(game,0)=="invalid" and mock.accepted==0,"offer changed")
	_check(await mock.check_release(game)=="available","new check")
	_check(await mock.accept_release(game,0)=="network" and mock.accepted==1,"confirmed transfer failure")
	_check(await mock.accept_release(game,0)=="invalid" and mock.accepted==1,"single approval")
	print("Release dialog checks: %d, failures: %d"%[checks,errors])
	quit(errors)
