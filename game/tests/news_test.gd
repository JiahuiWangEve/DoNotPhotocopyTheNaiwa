extends "res://tests/history_test.gd"

func _run():
	root.always_on_top=false
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.set_process(false)
	game.cfg.mute=true
	game.cfg.windows={"size":[864,506],"panel":[.5,.5]}
	game._goto(6)
	await _settle()
	await _click("news_open")
	var n=game.news
	_check(n.opened and n.ITEMS[0].version==ProjectSettings.get_setting("application/config/version"),"latest included")
	var snail:int=-1
	for i in n.ITEMS.size():
		if n.ITEMS[i].version=="1.11.0":snail=i
	_check(snail>=0 and n.ITEMS[snail].body.contains("奶蜗"),"skipped version available")
	if snail>=0:
		for group in floori(float(snail)/n.ROWS):await _click("news_older")
		await _click("news_item"+str(snail))
		_check(n.index==snail and n.pages()>1,"selected long announcement")
		await _snap("News")
		await _key(KEY_RIGHT)
		_check(n.page==1,"continued")
		await _key(KEY_LEFT)
		_check(n.page==0,"previous page")
	await _click("news_older")
	_check(n.index>=n.ROWS,"older notices")
	await _click("news_newer")
	_check(n.index<n.ROWS,"newer notices")
	await _key(KEY_ESCAPE)
	_check(not n.opened and game.stage.is_processing_input(),"restore interaction")
	print("News UI ",checks," checks, failures ",errors)
	quit(1 if errors else 0)
