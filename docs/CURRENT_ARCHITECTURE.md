# Как устроена игра

Срез исходников версии 93, коммит `8c29b56`. [Проект](../project.godot) рассчитан на Godot 4.7, Forward Plus. Здесь собраны точки входа и зависимости. Подробности отдельных механик есть в [истории архитектурных решений](ARCHITECTURE.md), а сведения об облике деревень и источниках фотографий в [описании застройки](ARCHITECTURE_82.md).

## Как проходит кампания

Запуск ведёт в [главное меню](../src/ui/main_menu.gd). При новой игре `_begin()` открывает [довоенные воспоминания](../src/ui/before_war.gd) с тремя постановками из [before_war.json](../assets/data/before_war.json). После закрытия меню запускает маршрут с индекса 0 либо с 3 при пропуске пролога. Повторный запуск акта I из выбора актов тоже начинает с 3. Продолжение проверяет главы, входы в акты и контрольные точки.

| Часть | Маршрут и данные в `assets/data/` | Куда ведёт |
|---|---|---|
| Пролог и акт I | [chapter.tscn](../src/scenes/long_way/chapter.tscn), `hamlet.json` и `way_voice.json`. Эпизоды 0–2 до войны, 3–9 в оккупации | [Деревня](../src/scenes/act1_village/act1_village.tscn), затем [ночная интерлюдия](../src/scenes/interlude_night/night_dream.gd) |
| Акт II | [road.tscn](../src/scenes/long_way/road.tscn), `road = true`. Восемь эпизодов из `path78.json`, звук по `path78_voice.json` | [Ночная дорога](../src/scenes/act2_road/act2_road.tscn) |
| Акт III | [approach.tscn](../src/scenes/long_way/approach.tscn), `road = true` и `approach = true`. Девять эпизодов из `approach79.json`, звук по `approach79_voice.json` | [Гарнизон](../src/scenes/act3_garrison/act3_garrison.tscn), затем [эпилог](../src/scenes/epilogue/epilogue.gd) |
| Эпилог | `epilogue.json` и постановочные сцены. [Возвращение](../src/scenes/epilogue/homecoming.gd) использует `homecoming.json`, четыре прогулки по семь шагов из `return80.json` и `return80_voice.json` | Итоги и повторный просмотр из меню |

Уровни из `GameState.ACTS` составляют только часть маршрута. Интерлюдия подставляет `FOREST_ROAD` перед вторым актом, а [LevelBase._advance_to_next_act()](../src/scenes/level_base.gd) подставляет `APPROACH` перед третьим. После маршрута `chapter.gd::_change()` открывает соответствующую сцену из `ACTS`. Одного обхода полей `next_level` для проверки сюжета недостаточно.

## Восемь автозагрузок

Порядок соответствует секции `[autoload]` в [project.godot](../project.godot). Узлы обмениваются сигналами и прямыми вызовами. Для конкретного события ищите его владельца.

| Узел | Ответственность и точки подключения |
|---|---|
| [PanicSystem](../src/core/panic_system.gd) | Изменение паники, частота пульса, окно попадания в ритм. Сигналы `panic_changed`, `heartbeat` |
| [Stealth](../src/core/stealth.gd) | Ссылка на игрока, свет, закрытые зоны, запах и кровь. Шина слышимых событий `noise_emitted(position, loudness, source)` |
| [Perception](../src/rendering/perception.gd) | Искажение восприятия, безопасные зоны, подавление эффекта. Сигналы `distortion_changed`, `suppression_changed`, `act_changed` |
| [Inventory](../src/inventory/inventory.gd) | Содержимое сумки с количеством предметов и упорядоченные ID документов. Сигналы `changed` и `document_collected` |
| [ArchiveDB](../src/archive/archive_db.gd) | Чтение [архивных карточек](../assets/data/archive/README.md) из JSON. Поиск по ID через `get_document()` и `has_document()` |
| [Sfx](../src/audio/sfx.gd) | [Банк звуков](../assets/data/sound_bank.json), пространственное воспроизведение и приглушение, доступные синтезированные замены. Сигнал `played` |
| [GameState](../src/core/game_state.gd) | Настройки, доступ к актам, прохождения, архив, факты эпилога. Сигнал `settings_changed` |
| [PauseMenu](../src/ui/pause_menu.gd) | Пауза, фокус окна, настройки, перезапуск, выход. Проверка `can_open()` зависит от группы `levels` и состояния дерева |

## Два способа играть от первого лица

### Объёмные уровни актов и интерлюдия

[LevelBase](../src/scenes/level_base.gd) ожидает `Player`, `Overlay/Fade`, `Overlay/Caption`. Он управляет контрольными точками, поимкой и повторной попыткой. [Player](../src/player/player.gd) использует [капсулу](../src/player/player.tscn) радиусом 0,25 м. Высота стоя и в приседе составляет 1,50 и 0,80 м, глаза на 1,35 и 0,65 м. Укрытие меняет положение камеры через [HideSpot](../src/interaction/hide_spot.gd). Дыхание обрабатывает [BreathControl](../src/player/breath_control.gd).

При действии `try_interact()` проверяет цель. [Interactable](../src/interaction/interactable.gd) выдаёт `interacted`. [Pickup](../src/interaction/pickup.gd) передаёт `ItemData` в инвентарь, при наличии документа вызывает `open_document()`. [Дверь избы](../src/props/izba_door.gd) обрабатывает задвижку и шум, выдаёт `opened`, `closed` и `kicked`. Для новой записи нужен согласованный ID предмета и документа.

[Enemy](../src/ai/enemy.gd) использует состояния `PATROL`, `SUSPICIOUS`, `SEARCH`, `ALERT`. Проверка зрения учитывает освещение, угол и лучи к голове и плечам через маску мира и дверей. Слух идёт через `Stealth.noise_emitted` и `Enemy._on_noise()`. За звуконепроницаемой преградой коэффициент слышимости равен 0,5. Звуковая запись и реакция ИИ имеют разные точки вызова. [Собака](../src/ai/dog.gd) наследует `Enemy` и читает след. [RuntimeNavRegion](../src/ai/runtime_nav_region.gd) строит сетку по статическим коллайдерам слоёв 1 и 6 после ожидания физических кадров. Проверять путь следует после сигнала `baked` и синхронизации навигации.

### Маршрутные главы и прогулки

[chapter.gd](../src/scenes/long_way/chapter.gd) в `_setup()` создаёт собственное тело с капсулой радиусом 0,31 м и высотой 1,50 м. При движении камера опускается с 1,37 до 0,91 м, размер капсулы сохраняется. `_chapter()` строит окружение и размещает участников. `_resolved()` выбирает вариант шага, `_use()` запускает взаимодействие по близости, `_talk()` и `_pose()` ведут речь и мимику. Задание для рук открывается из `_finish_step()`, завершение ведёт через `_advance()` к сохранению.

Местные патрули проходят отрезки между индексами мест. В `_watch()` общая тревога зависит от дистанции, направления, луча к камере по слою 1 и `noise_radius()`. Проезжающий поезд может скрыть шум бега, при этом зрение сохраняется. Изменения в `Enemy` сами по себе эту модель не затрагивают.

[return_walk.gd](../src/scenes/epilogue/return_walk.gd) наследует контроллер маршрута. [Homecoming](../src/scenes/epilogue/homecoming.gd) создаёт отдельный `SubViewport` с собственным миром, передаёт воспоминания и принимает сигнал `returned`. Интерфейс остаётся в основном окне. При съёмке и тестировании важно дать физике обновить окружение до первого кадра.

## Где хранится состояние

- **Профиль.** `GameState.save()` пишет `user://progress.json` в формате 3 с проверкой временного файла и копией `.bak`. `load_progress()` читает профиль, применяет миграции и проверяет поля. Тестовые профили следует отделять от сохранения игрока до запуска.
- **Маршруты.** `way`, `road`, `approach` содержат номер эпизода и шага, зерно генерации, выборы, находки и дополнительные признаки. Проверка в `GameState.clean_way()`. [echo81.gd](../src/scenes/long_way/echo81.gd) обслуживает эпизоды прислушивания.
- **Уровни.** `LevelBase` собирает точку и состояние сюжета для `GameState.save_run()`. Пары `_story_state()` и `_apply_story_state()` живут в сценариях [деревни](../src/scenes/act1_village/act1_village.gd), [дороги](../src/scenes/act2_road/act2_road.gd) и [гарнизона](../src/scenes/act3_garrison/act3_garrison.gd). Перенос между актами обрабатывает `carry_forward()`.
- **Эпилог и коллекция.** `testimony()` формирует показания по фактам прохождения. `GameState.game_finished()` сохраняет итоги, при повторном чтении используются `replay_facts`. Собранный за несколько прохождений архив шире личного опыта героя в отдельном прохождении. [Bookmark80](../src/scenes/epilogue/bookmark80.gd) пишет закладку в `save_path + ".autumn"` и сверяет список воспоминаний. Снимок, надпись и запись имеют отдельные суффиксы `.first.png`, `.note`, `.tape`.

## Постановки и сборка

[Соседи](../src/rendering/neighbours77.gd), [жители деревни](../src/rendering/village_people.gd) и постановочные актёры используют общие части облика, но разные способы сборки. Для лиц см. [portrait.gd](../src/rendering/portrait.gd), [веки](SOCKET_93.md), [губы](LIPS_93.md) и [пряди](FIBRES_93.md). [Хват от первого лица](GRIPS_93.md) и [жесты персонажей](GESTURES_93.md) проверяются отдельно. Эпилог создаёт многие постановки из скриптов и возвращается к показаниям через `closed`.

В [tests](../tests/) есть общие прогоны, в [tools](../tools/) тематические сцены `check_*.tscn`. [RunGuard](../tests/run_guard.gd) отслеживает ошибки во время запуска. Состав экспортированного пакета проверяет [check_pck.py](../tools/check_pck.py). Проверки импорта и создания экземпляра сцены не заменяют вход в дерево, движение, повторную загрузку и визуальный осмотр.
