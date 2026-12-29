extends RefCounted
## Cast selection is separate from choreography. No instance references
## survive a cast change or a completed scene.
const SMALL:=[1,2,3,6,11,16]
const ROUND:=[2,6,16]
const STOOLS:=[7,17]
var charge_next:=true
var online_due:=-1.
var purify_check:=0.
var spectacle_due:=12.
var distill_next:=false

func potential(s,a,b) -> bool:
	return (a.id==0 and b.id==7) or (a.id==7 and b.id==0) or (a.trait_id==s.Temper.Trait.HOTHEADED and b.trait_id==a.trait_id) or (
		a.id in STOOLS and b.id in SMALL) or (b.id in STOOLS and a.id in SMALL)

func _friends(s,leader,others:Array,types:Array,radius:float,limit:int) -> void:
	# Prefer a varied cast, then fill the available spaces with twins.
	var seen:={}
	for member in others:seen[member.id]=true
	for fresh in [true,false]:
		for b in s._buddies:
			if others.size()>=limit:return
			if b==leader or b in others or b.id not in types or (fresh and seen.has(b.id)):continue
			if s.social._eligible(s,b,false) and s._gap(leader,b)<=radius:
				seen[b.id]=true
				others.append(b)

func _chain(s,a,b) -> Array:
	var actors:=[]
	for id in [6,3,11,5,7]:
		if a.id==id:actors.append(a)
		elif b.id==id:actors.append(b)
		else:
			var before:=actors.size()
			_friends(s,a,actors,[id],410.,before+1)
			if actors.size()==before:return []
	return actors

func choose(s,a,b,manual:bool) -> Array:
	if manual and a.id in STOOLS and b.id in STOOLS:return ["stack",[b,a]]
	var pair:=[a,b]
	# Deliberate drops select the other side of a familiar gag. Autonomous
	# versions roll only on the encounter, never on individual physics frames.
	var key:int=mini(a.id,b.id)*100+maxi(a.id,b.id)
	if key==5 and (a.laugh_time>=0. or a.mood.mode=="happy") and (b.laugh_time>=0. or b.mood.mode=="happy"):
		return ["belly",laughers(s,a if a.id==0 else b,b if b.id==5 else a)]
	if key==913 and ((manual and a.id==13) or (not manual and s._rng.randf()<.25)):
		return ["mute",pair if a.id==13 else [b,a]]
	if key==18 and ((manual and distill_next) or (not manual and s._rng.randf()<.25)):
		return ["distill",pair if a.id==18 else [b,a]]
	if key==507 and manual and a.id==7:return ["swallow",pair]
	if key==1111 or key==6:
		var slot:=prop_for(s,pair,6 if key==1111 else 11)
		if slot>=0:return ["liquid" if key==1111 else "coffee",pair if a.id!=0 else [b,a],slot]
	if key==317:
		var trio:Array=pair.duplicate() if a.id==17 else [b,a]
		_friends(s,a,trio,[5],248.,3)
		if trio.size()==3:return ["shell",trio]
	for actor in pair:
		var other=b if a==actor else a
		if other.mood.mode=="angry":
			if actor.id==14:return ["purify",[actor,other]]
			if actor.id==5 and actor.mood.mode=="happy":return ["crack",[other,actor]]
		if actor.id==14 and other.mood.mode=="lazy":return ["blackout",[actor,other]]
		if actor.id==0 and other.id==7:
			if actor.mood.mode=="lazy":return ["sofa",[actor,other]]
			return ["forgery",[other,actor]]
		if actor.id==18 and other.id==18:
			var pods:=[actor,other]
			_friends(s,actor,pods,[18],438.,6)
			if pods.size()>=3:return ["overload",pods]
		if actor.id==18 and other.id==16 and actor.mood.mode=="happy":return ["catch",[actor,other]]
		if actor.id==18 and other.id==6:
			var dots:=[actor,other]
			_friends(s,actor,dots,[6],377.,4)
			if dots.size()==4:return ["think",dots]
		if actor.id==18 and other.id==11 and (not manual or a==other):return ["stop",[actor,other]]
		if actor.id==18 and other.id in SMALL and manual:return ["fountain",[actor,other]]
		if actor.id==9 and other.id in ROUND:
			if other.id==2 and ((manual and a==other) or (not manual and s._rng.randf()<.20)):
				var family:=[actor,other]
				_friends(s,actor,family,[0],286.,3)
				if family.size()==3:return ["dad",family]
			var chicks:=[actor,other]
			_friends(s,actor,chicks,ROUND,308.,6)
			if chicks.size()>=3:return ["nursery",chicks]
		if actor.id in STOOLS and other.id in SMALL:
			var entrants:=[actor,other]
			_friends(s,actor,entrants,SMALL,251.,5)
			if entrants.size()>=3:return ["bounce",entrants]
		if actor.id==14 and other.id==15 and charge_next:return ["charge",[actor,other]]
	if a.id*100+b.id in [306,603,1103,311,511,1105,507,705]:
		var chain:=_chain(s,a,b)
		if chain.size()==5:return ["foodchain",chain]
	if key==507 and not manual and s._rng.randf()<.20:
		return ["swallow",pair if a.id==7 else [b,a]]
	if a.trait_id==s.Temper.Trait.HOTHEADED and b.trait_id==a.trait_id:
		return ["duel",pair]
	return []

func prop_for(s,pair:Array,id:int) -> int:
	var best:=-1
	var reach:=251.
	for slot in s._prop_boxes.size():
		if s._furniture[slot]!=id or slot==s.drag_prop_index:continue
		var center:Vector2=s._prop_rect(slot).get_center()
		var gap:=maxf(pair[0].center.distance_to(center),pair[1].center.distance_to(center))
		if gap>=reach:continue
		var occupied:=false
		for member in s._buddies:
			if s._visitor_slot(member)==slot:occupied=true
		for event in s.social.events:
			if event.prop_index==slot:occupied=true
		if not occupied:
			best=slot
			reach=gap
	return best

func laughers(s,frog,dog) -> Array:
	var cast:=[frog,dog]
	_friends(s,frog,cast,[6],227.,3)
	return cast

func _furniture(s,calm:Array) -> bool:
	for tool in [6,11]:
		var kind:="liquid" if tool==6 else "coffee"
		if tool not in s._furniture or s.social._until.has(kind):continue
		for a in calm:
			if a.id!=(11 if tool==6 else 6):continue
			for b in calm:
				if b==a or b.id!=(11 if tool==6 else 0):continue
				var slot:=prop_for(s,[a,b],tool)
				if slot>=0 and s.social.begin(s,kind,[a,b],false,slot):return true
	return false

func _near_sleepers(s,lead,sleepers:Array) -> Array:
	var cast:=[lead]
	for b in sleepers:
		if b!=lead and s._gap(lead,b)<=235.:cast.append(b)
		if cast.size()==5:break
	return cast

func special(s) -> bool:
	if s._roam and s._clock>=spectacle_due:
		spectacle_due=s._clock+s._rng.randf_range(9.,17.)
		var show:Array=s.social.Spectacle.choose(s)
		if not show.is_empty() and s.social.begin(s,show[0],show[1],false):return true
	var sleepers:=[]
	var calm:=[]
	var angry:=[]
	var gods:=[]
	var pups:=[]
	var laughing:=[]
	var whales:=[]
	var phone=null
	for b in s._buddies:
		if b==s._held or s.social.active.has(b) or b.prop>=0 or b.use_time>0. or b.motion>0.:continue
		if b.id==5 and b.mood.mode=="happy" and b.mood.remaining>2.8:pups.append(b)
		if b.laugh_time>=0. and b.id in [0,5]:laughing.append(b)
		if b.laugh_time>=0. or b.fallen>0. or b.celebrating>0.:continue
		match b.mood.mode:
			"lazy":sleepers.append(b)
			"angry":
				if b.mood.remaining>2.:angry.append(b)
			"calm":
				if b.id==0 and b.idle_age>0. and s._phone_glance_age(b)>=-.43 and s._phone_glance_age(b)<.58:
					phone=b
				elif b.idle_age<0. and b.reaction<=0.:
					calm.append(b)
					if b.id==14:gods.append(b)
					if b.id==18:whales.append(b)
	var until:Dictionary=s.social._until
	if not until.has("belly"):
		for frog in laughing:
			if frog.id!=0:continue
			for pup in laughing:
				if pup.id==5 and s._gap(pup,frog)<245. and s.social.begin(s,"belly",laughers(s,frog,pup),false):return true
	if not until.has("blackout"):
		for god in gods:
			for sleeper in sleepers:
				if s._gap(god,sleeper)<172. and s.social.begin(s,"blackout",[god,sleeper],false):return true
	if not whales.is_empty():
		if online_due<0.:online_due=s._clock+s._rng.randf_range(12.,25.)
		if not until.has("online") and s._clock>=online_due:
			if s.social.begin(s,"online",whales,false):
				online_due=until.online
				return true
		for whale in whales:
			if not until.has("think"):
				var dots:=[whale]
				_friends(s,whale,dots,[6],377.,4)
				if dots.size()==4 and s.social.begin(s,"think",dots,false):return true
			if whales.size()>=3 and not until.has("overload"):
				var pod:=[whale]
				_friends(s,whale,pod,[18],438.,6)
				if pod.size()>=3 and s.social.begin(s,"overload",pod,false):return true
	if not until.has("crack"):
		for pup in pups:
			for b in angry:
				if s._gap(pup,b)<164. and s.social.begin(s,"crack",[b,pup],false):return true
	if not angry.is_empty() and not gods.is_empty() and not until.has("purify") and s._clock>=purify_check:
		purify_check=s._clock+2.8
		for god in gods:
			if s._rng.randf()>.48:continue
			var target=angry[0]
			for b in angry:
				if s._gap(god,b)<s._gap(god,target):target=b
			if s.social.begin(s,"purify",[god,target],false):return true
	if phone!=null and not until.has("glance"):
		var watchers:=[phone]
		for pet in calm:
			if s._gap(pet,phone)<334.:watchers.append(pet)
			if watchers.size()>=10:break
		if watchers.size()>=3 and s.social.begin(s,"glance",watchers,false):return true
	if sleepers.size()>=3 and not until.has("loaf"):
		for lead in sleepers:
			var crowd:=_near_sleepers(s,lead,sleepers)
			if crowd.size()>=3 and s.social.begin(s,"loaf",crowd,false):return true
	if not until.has("sofa"):
		for frog in sleepers:
			if frog.id!=0:continue
			for seat in calm:
				if seat.id==7 and s._gap(frog,seat)<148. and s.social.begin(s,"sofa",[frog,seat],false):return true
	return _furniture(s,calm) if not s._furniture.is_empty() else false
