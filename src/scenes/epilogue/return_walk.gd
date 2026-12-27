extends "res://src/scenes/long_way/chapter.gd"
## One excursion lives between two camera sequences. Reuse movement,
## faces, interaction and the map without starting an act or its patrol.
signal returned(destination: String)
const Place := preload("res://src/rendering/return80_ground.gd")
const Life := preload("res://src/rendering/return80_life.gd")
const Work := preload("res://src/ui/return80_hand.gd")
const Bookmark := preload("res://src/scenes/epilogue/bookmark80.gd")
const NEXT := ["К своей печи","Накрыть погреб","Войти в класс","Придержать тетрадь Нюре"]
var memories: Array = []
var stage: SubViewport
var saved := false
var echo_at := -1.
var echo_index := 0


func _ready() -> void:
	book = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/return80.json"))
	levels = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/return80_voice.json"))
	_setup()
	# The still camera shares neither the space nor the listener with the
	# active street. Keep the HUD in the main viewport for captured input.
	body.reparent(stage,false)
	sun.reparent(stage,false)
	near_boot.reparent(stage,false)
	camera.make_current()
	layer.layer = 32
	_chapter()


func _chapter() -> void:
	ep = book.episodes[state.leg]
	area = Node3D.new()
	stage.add_child(area)
	_start = Time.get_ticks_msec()
	_attach_ear(memories)
	var place := Place.new()
	area.add_child(place)
	place.bird = state.bird
	place.build(ep.zone,state.leg,state.seed)
	soundscape = Life.new()
	area.add_child(soundscape)
	soundscape.install(ep.zone,state.leg,state.seed,GameState.graphics_quality())
	var n := int(state.leg)
	sun.rotation_degrees = Vector3([-26.,-17.,-25.,-36.][n],[-38.,-63.,36.,57.][n],0)
	sun.light_color = Color(["ffdea9","e3d4c0","ffedd8","ffe4b9"][n])
	sun.light_energy = [1.37,.8,1.2,1.43][n]
	env.ambient_light_color = Color("c4cbd3")
	env.ambient_light_energy = [.62,.48,.73,.69][n]
	env.fog_density = [.005,.008,.0066,.004][n]
	env.fog_light_color = Color(["dcd6c9","87848b","ced2d0","e4e1d4"][n])
	env.adjustment_saturation = [.68,.36,.6,.82][n]
	_spawn_cast()
	_place_scrap()
	_pick_step()
	_rewind()
	_set_mode("end" if state.done else "intro")
	_remember()


func _starts_raid() -> bool:
	return false


func _escort() -> Array:
	match state.leg:
		0: return [4,6] if state.choices[1]=="0" else [0,2]
		1: return [1,3] if state.choices[2]=="0" else [1,2]
		2: return [1,6]
		3: return [4,6] if state.choices[7]=="0" else []
	return []


func _set_mode(to: String) -> void:
	super(to)
	soundscape.set_quiet(to!="field")
	if to!="field":
		echo_at = -1.


func _remember() -> void:
	saved = Bookmark.write(memories,state)
	if not saved and not GameState._real_file_kept():
		_note("Не удалось сохранить закладку эпилога.",5.)


func _finish_step(answer: int) -> void:
	if current.has("choice"):
		state.choices[int(current.choice)] = str(answer)
	if current.game=="":
		_advance()
		return
	_set_mode("hand")
	hand = Work.new()
	panel.add_child(hand)
	var n: int = state.leg
	var roll: int = state.seed%1000000 + n*71 + int(state.choices[2*n])*37
	hand.build(current.game,roll)
	hand.solved.connect(_crafted.bind(true,hand),CONNECT_ONE_SHOT)
	hand.cancelled.connect(_crafted.bind(false,hand),CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	wait_input = maxf(0.,wait_input-delta)
	ear.tick(self,delta)
	if mode not in ["field","talk"]:
		return
	clock += delta
	soundscape.set_progress(7 if state.done else state.step,state.scraps[state.leg]=="1")
	soundscape.tick(clock)
	if mode=="field":
		field_seconds += delta
		notice_left = maxf(.0,notice_left-delta)
		_walk(delta)
		_follow(delta)
		_ambience(delta)
	_pose(delta)
	panel.queue_redraw()


func _ambience(delta: float) -> void:
	# The remembered step from the garrison resolves into water as the
	# player walks towards the cellar. Never gate progress on listening.
	if state.leg!=1 or state.step!=6 or state.done or echo_index==3:
		return
	if echo_index==0:
		if dist()>48.:
			return
		_cue("step_boot_board_01" if GameState.RETURN_SEEN in memories else "wall_clock_01",-12.)
		if GameState.flag("sound_captions"):
			_note("За спиной глухо стукнуло.",2.)
		echo_index = 1
		echo_at = clock + .63
	elif clock>=echo_at:
		_cue("home_drop",-11.)
		echo_at = clock + .65
		echo_index += 1
		if echo_index==3:
			_note("С края доски капает в ведро.",3.)


func header() -> String:
	return "ЭПИЛОГ    /    ЗА МОСТОМ    /    %02d"%[state.leg+1]


func map_legend() -> String:
	return "Голубая полоса    ·    ручей" if state.leg>=2 else "Линии    ·    тропинки"


func echo_line() -> String:
	match state.leg*10+state.step:
		1:
			if GameState.BREAD_SHARED in memories:
				return "У проволоки женщина тоже делила хлеб. Себе тогда ничего не оставила."
		3:
			return "Попону я уложил сверху, сухой стороной к Нюре." if state.choices[0]=="0" else "Сахар так и нёс в кулаке. Боялся уронить."
		10:
			if "path_ribbon" in memories:
				return "За каждым кирпичом мне мерещился конец Дуниной ленточки."
			return "Кривую крышу мама узнает." if state.bird else "Имя крупно написал. С дороги видно."
		12:
			if state.choices[2]=="0" and "way_doll" in memories:
				return "Я сперва на глаза глянул. У той, первой куклы, тоже пуговицы были."
		16:
			if "path_height" in memories:
				return "Митькин отец на такой зарубки делал. А я одну добавил для Дуни."
		20:
			return "Ночью Нюра во сне дёргала за рукав." if state.choices[3]=="0" else "Утром через щёлку над кирпичом мне прямо в глаза светило."
		25:
			if "way_book" in memories:
				return "В тетради из амбара я рисовал наш дом. А сейчас бы уместился на полях."
		30:
			if "wood_children" in memories:
				return "У Егора я тоже называл имена. Пашку тогда нашли."
			if "path_letter" in memories:
				return "На той записке из вагона тоже расплылись чернила."
		31:
			if state.scraps[0]=="1":
				return "На наволочке уже есть одна буква её имени. Осталось ещё три."
		33:
			if "wood_home" in memories:
				return "«Мы дома». Тогда я помог малышам написать своим."
			if "wood_alive" in memories:
				return "«Мы живы». Вот как я бы начал."
		36:
			return "Нюра и сегодня провела в воздухе две палочки." if state.choices[4]=="0" else "Букву на песке давно смыло. А она запомнила."
	return ""


func card_text() -> String:
	match mode:
		"pause":
			var message := "Закладка у последнего действия." if saved else "Закладка не записана."
			return message+"   Находки  %d / 4\n\n%s   ·   %s"%[state.scraps.count("1"),current.prompt,site()]
		"confirm":
			return "Перейти к документальным страницам? Закладка этой главы останется на первом экране «За мостом»."
		"end":
			var variant := int(state.choices[state.leg*2+1])
			if state.leg==0:
				variant += 2*int(state.choices[0])
			var note: String = ep.after[variant]
			if ear.answer>=0:
				note += "\n\n"+ear.summary()
			return note+"\n\n"+("В тетради появилась ещё одна запись." if scrap==null else "На плане осталась одна находка.")
	return super()


func buttons() -> Array:
	match mode:
		"pause":
			return ["Продолжить","План местности","Историческая справка",
				"Скрыть указатель" if show_target else "Показывать указатель",
				"К судьбам детей","Отложить эпилог" if saved else "Выйти без закладки"]
		"end":
			return [NEXT[state.leg],"Поискать ещё" if scrap!=null else "Перечитать запись","Историческая справка"]
	return super()


func _activate(id: int) -> void:
	if mode=="end" and id==0:
		returned.emit("next")
	elif mode=="confirm" and id==1:
		returned.emit("records")
	elif mode=="pause" and id==5:
		returned.emit("exit")
	else:
		super(id)
