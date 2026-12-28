extends RefCounted
## A reading can be continued separately from the sealed campaign. Match
## the memories by value so that another ending never inherits this route.
const CHAPTERS := 4
const STEPS := 7
const CHOICES := [1,4]


static func fresh(seed_value: int = 0) -> Dictionary:
	return {"leg":0,"step":0,"seed":seed_value if seed_value else randi_range(1,2147483646),"choices":"--------",
		"scraps":"----","bird":false,"done":false}


static func clean(raw: Variant) -> Dictionary:
	if not GameState.route_layout_matches(raw, "return"):
		return {}
	if raw.has(GameState.CHECKPOINT_FIELD):
		raw = GameState.resolve_checkpoint(raw, GameState.route_episodes("return"))
		if raw.is_empty():
			return {}
	for key in ["leg","step","seed"]:
		if typeof(raw.get(key)) not in [TYPE_INT,TYPE_FLOAT] or raw[key]!=int(raw[key]):
			return {}
	for key in ["bird","done"]:
		if typeof(raw.get(key))!=TYPE_BOOL:
			return {}
	for key in ["choices","scraps"]:
		if typeof(raw.get(key))!=TYPE_STRING:
			return {}
	var s := fresh(1)
	for key in s:
		s[key] = int(raw[key]) if s[key] is int else raw[key]
	if s.leg<0 or s.leg>=CHAPTERS or s.step<0 or s.step>=STEPS or s.seed<=0 or s.seed>2147483646:
		return {}
	if (s.done and s.step!=STEPS-1) or (s.bird and s.leg==0):
		return {}
	if s.choices.length()!=CHAPTERS*2 or s.scraps.length()!=CHAPTERS:
		return {}
	for i in CHAPTERS:
		if s.scraps[i] not in ["1","-"] or i>s.leg and s.scraps[i]!="-":
			return {}
		for j in 2:
			var selected: bool = i<s.leg or i==s.leg and s.step>CHOICES[j]
			var answer: String = s.choices[i*2+j]
			if (answer not in ["0","1"] if selected else answer!="-"):
				return {}
	if raw.has("listened"):
		if raw.listened not in ["----","-0--","-1--"] or (s.leg*STEPS+s.step<13 and raw.listened!="----"):
			return {}
		s.listened = raw.listened
	return s


static func path() -> String:
	return GameState.save_path+".autumn"


static func read(memories: Array) -> Dictionary:
	if GameState._real_file_kept() or not FileAccess.file_exists(path()):
		return {}
	var doc := JSON.new()
	if doc.parse(FileAccess.get_file_as_string(path()))!=OK or not doc.data is Dictionary:
		return {}
	if doc.data.get("memories")!=memories:
		return {}
	return clean(doc.data.get("state"))


static func write(memories: Array, state: Dictionary) -> bool:
	if GameState._real_file_kept() or not GameState.save_warning().is_empty():
		return false
	if not state.is_empty() and clean(state).is_empty():
		return false
	# Do not replace a bookmark whose route ordering belongs to another
	# build, even if the player opened an unrelated replay.
	if FileAccess.file_exists(path()):
		var previous := JSON.new()
		if previous.parse(FileAccess.get_file_as_string(path())) == OK and previous.data is Dictionary:
			var old: Variant = previous.data.get("state")
			if old is Dictionary and not old.is_empty() and (not GameState.route_layout_matches(old, "return") or (old.has(GameState.CHECKPOINT_FIELD) and clean(old).is_empty())):
				return false
	var tmp := path()+".tmp"
	var file := FileAccess.open(tmp,FileAccess.WRITE)
	if not file:
		return false
	var content := JSON.stringify({"memories":memories,"state":GameState.route_for_disk(state, "return")})
	file.store_string(content)
	file.close()
	if FileAccess.get_file_as_string(tmp)!=content:
		return false
	return DirAccess.rename_absolute(tmp,path())==OK
