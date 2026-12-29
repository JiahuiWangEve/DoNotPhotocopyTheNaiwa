extends RefCounted
## Cast selection is separate from choreography. No instance references
## survive a cast change or a completed scene.
const SMALL:=[1,2,3,6,11,16]
const ROUND:=[2,6,16]
const STOOLS:=[7,17]
var charge_next:=true
var online_due:=-1.
var purify_check:=0.

func potential(s,a,b) -> bool:
	return (a.trait_id==s.Temper.Trait.HOTHEADED and b.trait_id==a.trait_id) or (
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
	for actor in pair:
		var other=b if a==actor else a
		if other.mood.mode=="angry":
			if actor.id==14:return ["purify",[actor,other]]
			if actor.id==5 and actor.mood.mode=="happy":return ["crack",[other,actor]]
		if actor.id==0 and other.id==7 and actor.mood.mode=="lazy":return ["sofa",[actor,other]]
		if actor.id==18 and other.id in SMALL and manual:return ["fountain",[actor,other]]
		if actor.id==9 and other.id in ROUND:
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
	if a.trait_id==s.Temper.Trait.HOTHEADED and b.trait_id==a.trait_id:
		return ["duel",pair]
	return []

func _near_sleepers(s,lead,sleepers:Array) -> Array:
	var cast:=[lead]
	for b in sleepers:
		if b!=lead and s._gap(lead,b)<=235.:cast.append(b)
		if cast.size()==5:break
	return cast

func special(s) -> bool:
	var sleepers:=[]
	var calm:=[]
	var angry:=[]
	var gods:=[]
	var pups:=[]
	var whales:=[]
	var phone=null
	for b in s._buddies:
		if b==s._held or s.social.active.has(b) or b.prop>=0 or b.use_time>0. or b.motion>0.:continue
		if b.id==5 and b.mood.mode=="happy" and b.mood.remaining>2.8:pups.append(b)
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
	if not whales.is_empty():
		if online_due<0.:online_due=s._clock+s._rng.randf_range(12.,25.)
		if not until.has("online") and s._clock>=online_due:
			if s.social.begin(s,"online",whales,false):
				online_due=until.online
				return true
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
	return false
