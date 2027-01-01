extends RefCounted
## One entry per stable album ID. The two untimed mood chains are replayed
## by ReplaySetup rather than the timed choreography clock.
const Duets = preload("res://scripts/duets.gd")
const Chase = preload("res://scripts/chase.gd")
const Meals = preload("res://scripts/meals.gd")
const Heaven = preload("res://scripts/heaven.gd")
const Whale = preload("res://scripts/whale.gd")
const CatPlay = preload("res://scripts/catplay.gd")
const OddPairs = preload("res://scripts/oddpairs.gd")
const Pile = preload("res://scripts/pile.gd")
const Groups = preload("res://scripts/groups.gd")
const Reactions = preload("res://scripts/reactions.gd")
const Comedy = preload("res://scripts/comedy.gd")
const Sequels = preload("res://scripts/sequels.gd")
const Spectacle = preload("res://scripts/spectacle.gd")
const Gestures = preload("res://scripts/gestures.gd")
const Snail = preload("res://scripts/snail.gd")

# title, performer, [duration, photo cue], optional pair, minimum actors,
# full-floor replay, minimum framing height. Never renumber existing IDs.
const DATA:={
	"race":[["龟兔赛跑","Slow and steady"], Snail, [7.00,4.38], [19,13], 2, false, 0.],
	"waitup":[["稍等一下","Wait up!"], Snail, [5.80,3.28], [19,16], 2, false, 0.],
	"belt":[["反向跑步机","In reverse"], Snail, [5.40,3.6], [], 1, false, 0.],
	"tenant":[["借住一下","Room to spare"], Snail, [6.10,3.35], [19,3], 2, false, 0.],
	"knock":[["敲门","Knock knock"], Snail, [5.70,3.18], [19,11], 2, false, 0.],
	"stolen":[["空壳","Shell thief"], Snail, [6.40,3.55], [19,5], 2, false, 0.],
	"kin":[["认亲","Long lost family"], Snail, [5.55,3.13], [19,7], 2, false, 0.],
	"villa":[["豪宅","Penthouse"], Snail, [6.60,3.74], [19,17], 2, false, 0.],
	"wrongegg":[["孵错了","Wrong egg"], Snail, [5.95,3.3], [19,9], 2, false, 0.],
	"peek":[["你也在看？","Watching too?"], Snail, [6.00,3.23], [19,0], 2, false, 0.],
	"ping":[["服务器响应中","Awaiting response"], Snail, [6.45,3.65], [19,18], 2, false, 0.],
	"lightspeed":[["光速","Light speed"], Snail, [6.10,3.32], [19,14], 2, false, 0.],
	"parcel":[["蜗牛快递","Snail mail"], Snail, [6.00,3.55], [19,1], 2, false, 0.],
	"castle":[["移动城堡","Moving castle"], Snail, [7.00,4.05], [19,15], 2, false, 0.],
	"rearend":[["追尾","Fender bender"], Snail, [5.85,3.22], [19,19], 2, false, 0.],
	"snack":[["很稳定，能吃","Stable diet"], Meals, [5.35,1.87], [5,7], 2, false, 132.],
	"gold":[["这口太硬了","Solid gold"], Meals, [3.85,1.89], [5,17], 2, false, 156.],
	"gulp":[["生吞奶蛋","Egg gulp"], Meals, [4.95,1.83], [0,2], 2, false, 186.],
	"nest":[["孵了个寂寞","Empty nest"], Meals, [4.9,2.70], [9,2], 2, false, 156.],
	"hunt":[["鼠呢？","Where'd it go?"], Chase, [5.2,2.33], [11,3], 2, false, 126.],
	"carry":[["搬豆回家","Bean delivery"], Chase, [5.1,2.75], [3,6], 2, false, 186.],
	"copy":[["有样学样","Copycat"], Duets, [5.6,3.55], [0,1], 2, false, 0.],
	"twins":[["双双碰瓷","Double flop"], Duets, [3.5,1.72], [1,1], 2, false, 94.],
	"bowling":[["奶豆保龄球","Bean bowling"], Duets, [3.,1.04], [2,6], 2, false, 0.],
	"spring":[["很稳定的弹簧","Spring loaded"], Duets, [3.2,1.34], [16,7], 2, false, 185.],
	"gild":[["点屎成金","Midas touch"], Duets, [4.8,2.36], [15,7], 2, false, 152.],
	"oracle":[["信号不太好","Poor reception"], Duets, [5.2,3.6], [14,0], 2, false, 181.],
	"crow":[["贴耳叫早","Wake-up call"], Duets, [3.8,1.51], [9,13], 2, false, 148.],
	"parade":[["奶神出巡","Divine parade"], Duets, [6.,3.45], [14,15], 2, false, 150.],
	"buffet":[["两狗一屎","Table for two"], Meals, [4.,1.68], [], 3, false, 117.],
	"chain":[["都在追谁？","Hot pursuit"], Chase, [6.4,3.40], [], 3, false, 178.],
	"swat":[["猫的天性","A little push"], CatPlay, [5.4,3.94], [11,2], 2, false, 127.],
	"slap":[["上去就是一巴掌","Paws out"], CatPlay, [5.9,3.64], [11,5], 2, false, 112.],
	"quantum":[["量子纠缠","Entangled beans"], OddPairs, [5.1,2.92], [6,6], 2, false, 0.],
	"toilet":[["移动厕所","A moving target"], OddPairs, [5.6,2.64], [9,7], 2, false, 156.],
	"fake":[["假的！","Fool's gold!"], OddPairs, [4.8,2.26], [3,17], 2, false, 146.],
	"rain":[["人工降雨","Cloud seeding"], Heaven, [5.1,2.86], [18,7], 2, false, 154.],
	"lift":[["禁止升天","Excess baggage"], Heaven, [4.6,2.50], [15,0], 2, false, 172.],
	"charge":[["充电宝","Power bank"], Heaven, [5.4,3.12], [], 2, false, 166.],
	"loading":[["加载中","Loading…"], Whale, [5.5,3.79], [0,18], 2, false, 142.],
	"stare":[["你看什么","Staring contest"], Reactions, [6.4,4.87], [0,0], 2, false, 125.],
	"online":[["服务器恢复正常","Back online"], Whale, [5.9,4.1], [], 1, false, 135.],
	"fountain":[["鲸鱼喷泉","Whale fountain"], Whale, [4.7,2.16], [], 2, false, 218.],
	"nursery":[["奶鸡幼儿园","Daycare parade"], Groups, [7.4,4.02], [], 2, false, 151.],
	"foodchain":[["奶家食物链","Food chain"], Groups, [7.3,5.15], [], 5, false, 0.],
	"loaf":[["集体摆烂","Group nap"], Groups, [5.75,3.41], [], 2, false, 149.],
	"stack":[["叠叠乐","Stack attack"], Pile, [5.6,2.04], [], 2, false, 0.],
	"bounce":[["奶屎蹦床大赛","Trampoline cup"], Pile, [6.65,4.68], [], 2, false, 168.],
	"sofa":[["人肉沙发","Living sofa"], Pile, [5.8,3.08], [], 2, false, 0.],
	"glance":[["群体惊鸿一瞥","All eyes on you"], Reactions, [4.15,1.68], [], 2, false, 0.],
	"caught":[["摸鱼被抓","Caught scrolling"], Reactions, [2.8,.26], [], 1, false, 0.],
	"duel":[["谁先动谁先输","Don't flinch"], Reactions, [4.22,2.39], [], 2, false, 158.],
	"crack":[["笑场","Broke character"], Reactions, [4.8,3.57], [], 2, false, 0.],
	"purify":[["神的偏爱","Divine favor"], Reactions, [4.36,2.94], [], 2, false, 172.],
	"giggles":[["笑声污染","Contagious laughter"], null, [], [], 1, false, 132.],
	"relay":[["起床气接力","Rude awakening"], null, [], [], 2, false, 0.],
	"mute":[["主动降噪","Noise cancellation"], Comedy, [5.65,3.20], [], 2, false, 147.],
	"wings":[["借我飞一下","Borrowed wings"], Comedy, [5.45,2.97], [0,9], 2, false, 184.],
	"liquid":[["猫是液体","Liquid cats"], Comedy, [6.25,3.93], [], 2, false, 182.],
	"shadow":[["紧急迫降","Emergency landing"], Comedy, [4.90,2.54], [11,15], 2, false, 185.],
	"forgery":[["盗版奶蛙","Counterfeit frog"], Comedy, [5.40,3.25], [], 2, false, 123.],
	"shell":[["金蝉脱壳","The great escape"], Comedy, [6.2,3.42], [], 3, false, 110.],
	"coffee":[["咖啡豆","Coffee bean"], Comedy, [5.45,2.79], [], 2, false, 140.],
	"reverse":[["劝架劝红了","Take your own advice"], Sequels, [3.55,2.27], [], 2, false, 156.],
	"belly":[["笑得肚子疼","Belly laughs"], Sequels, [5.55,3.02], [], 2, false, 155.],
	"dad":[["孵出个爹","Who's your daddy?"], Sequels, [6.1,3.15], [], 3, false, 150.],
	"swallow":[["禁止套娃","No nesting dolls"], Sequels, [5.85,3.14], [], 2, false, 159.],
	"catch":[["我会稳稳地接住你～","I'll catch you, I promise~"], Sequels, [4.9,2.72], [], 2, false, 148.],
	"blackout":[["发光污染","Light pollution"], Sequels, [5.7,3.58], [], 2, false, 0.],
	"fetch":[["捡回来了","Fetch!"], Gestures, [8.0,6.2], [], 2, false, 167.],
	"flop":[["专业碰瓷","Professional victim"], Gestures, [3.35,1.73], [], 1, false, 146.],
	"pluck":[["拔萝卜","Tug of war"], Gestures, [2.1,.74], [], 2, false, 180.],
	"cursor":[["鼠标也是鼠","Another mouse"], Gestures, [3.6,2.11], [], 2, false, 119.],
	"brake":[["碰不得","Don't touch!"], Gestures, [2.52,1.12], [], 1, false, 129.],
	"poweroff":[["一键关机","Power off"], Gestures, [3.7,1.86], [], 2, false, 179.],
	"think":[["深度思考","Deep thinking"], Sequels, [12.9,5.06], [], 4, false, 161.],
	"missing":[["缺少参数","Missing parameter"], Sequels, [3.2,1.08], [], 3, false, 139.],
	"context":[["上下文过长","Context too long"], Sequels, [6.65,3.44], [18,9], 2, false, 182.],
	"distill":[["模型蒸馏","Model distillation"], Sequels, [5.88,3.25], [], 2, false, 0.],
	"overload":[["服务器过载","Server overload"], Sequels, [6.75,4.24], [], 3, false, 140.],
	"stop":[["已停止思考","Thinking stopped"], Sequels, [4.91,2.68], [18,11], 2, false, 142.],
	"march":[["奶家大迁徙","The great migration"], Spectacle, [7.8,5.75], [], 4, true, 207.],
	"storm":[["奶豆风暴","Bean cyclone"], Spectacle, [6.2,4.12], [], 4, true, 202.],
	"miracle":[["神迹","A miracle"], Spectacle, [6.25,3.80], [], 4, true, 219.],
	"jailbreak":[["集体越狱","The jailbreak"], Spectacle, [7.65,4.22], [], 3, true, 0.],
	"pileup":[["大型追尾事故","Pile-up"], Spectacle, [6.55,4.43], [], 3, true, 213.],
	"photobomb":[["合影失败","Photobomb"], Spectacle, [5.65,3.36], [], 3, true, 166.],
}
enum Field { TITLE, SCRIPT, TIMING, PAIR, MINIMUM, FLOOR, HEIGHT }

static func column(field:Field)->Dictionary:
	var result:={}
	for id in DATA:
		var value:Variant=DATA[id][field]
		if value==null or (value is Array and value.is_empty()):continue
		result[id]=value
	return result

static var titles:=column(Field.TITLE)
static var performers:=column(Field.SCRIPT)
static var timings:=column(Field.TIMING)
static var pairs:=column(Field.PAIR)
static var minimum:=column(Field.MINIMUM)
static var heights:=column(Field.HEIGHT)
static var floors:=DATA.keys().filter(func(id):return DATA[id][Field.FLOOR])

static func validate(species:Array)->PackedStringArray:
	var errors:=PackedStringArray()
	var seen:={}
	for id in DATA:
		var row:Array=DATA[id]
		if row.size()!=Field.size():
			errors.append(id+" incomplete record")
			continue
		if row[Field.TITLE].size()!=2 or "" in row[Field.TITLE]:errors.append(id+" missing translation")
		if row[Field.MINIMUM]<1 or row[Field.HEIGHT]<0.:errors.append(id+" invalid replay framing")
		if id in ["relay","giggles"]:
			if id in timings or id in performers:errors.append(id+" unexpected timed event")
			continue
		var t:Array=row[Field.TIMING]
		if t.size()!=2 or t[0]<=0. or t[1]<0. or t[1]>t[0]:errors.append(id+" invalid cue")
		var script:Script=row[Field.SCRIPT]
		if not script or not script.has_method("pose") or not script.has_method("tick"):
			errors.append(id+" needs pose and tick")
		if id not in pairs:continue
		var pair:Array=pairs[id]
		if pair.size()!=2 or pair[0] not in species or pair[1] not in species:
			errors.append(id+" invalid pair")
			continue
		var key:=Vector2i(mini(pair[0],pair[1]),maxi(pair[0],pair[1]))
		if seen.has(key):errors.append(id+" duplicates "+seen[key])
		seen[key]=id
	return errors
