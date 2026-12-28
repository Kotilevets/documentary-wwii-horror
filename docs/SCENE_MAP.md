# Карта сцен Godot 4

Вход из [project.godot](../project.godot) → [src/ui/main_menu.tscn](../src/ui/main_menu.tscn). Всего файлов `.tscn` — **234**. Игровых и переиспользуемых — **21**. Стендов, проверок и инструментов — **213**.

Обновление — `python tools/scene_map.py`. Сверка без записи — `python tools/scene_map.py --check`. Список строится по файлам проекта, пропуская скрытые пути, `addons` и каталоги с `.gdignore`. Числа, входная сцена, именованные слои и таблицы сцен читаются с диска. Описание сборки в коде и значений после запуска требует ручной сверки в [генераторе](../tools/scene_map.py).

## Что создаётся во время игры

- В деревьях трёх актов узлы `Player`, `Navigation`, маршруты и экземпляры патрулей уже есть в сценах. В [player.tscn](../src/player/player.tscn) камера и луч находятся под `Player/Head/Camera3D`. У солдата и собаки собственный `NavAgent`.

- У [chapter.gd](../src/scenes/long_way/chapter.gd) три входа. У `chapter.tscn` оба флага выключены, у `road.tscn` включён `road`, у `approach.tscn` включены `road` и `approach`. В `_setup()` появляются `CharacterBody3D` с капсулой и камерой, солнце, звук и `CanvasLayer` с панелью. В `_chapter()` под узлом местности создаются окружение, персонажи и предметы. В `_spawn_watch()` маршруты патрулей выбираются из `LANES`, фонари зависят от эпизода и качества. Положение поезда обновляет `_physics_process()` через `soundscape.pose()`. Для съёмки оставляйте физику включённой.

- В [homecoming.gd](../src/scenes/epilogue/homecoming.gd) постановка и прогулка используют разные `SubViewport`. [return_walk.gd](../src/scenes/epilogue/return_walk.gd) наследует `chapter.gd`, переносит тело с камерой, солнце и ближний звук в мир прогулки. Интерфейс остаётся в основном окне.

**NavigationRegion3D в файлах** — [act1_village](../src/scenes/act1_village/act1_village.tscn) / `Navigation`, [act2_road](../src/scenes/act2_road/act2_road.tscn) / `Navigation`, [act3_garrison](../src/scenes/act3_garrison/act3_garrison.tscn) / `Navigation`, [breath_test](../src/scenes/test/breath_test.tscn) / `Navigation`, [trauma_echo_test](../src/scenes/test/trauma_echo_test.tscn) / `Navigation`. [RuntimeNavRegion](../src/ai/runtime_nav_region.gd) ждёт физические кадры перед сборкой сетки. Проверка проходимости маршрутов должна дождаться сигнала `baked`.

### Маршруты из NodePath

Пути показаны от корня сцены. Перечислены прямые дочерние `Marker3D` в порядке объявления. Положение точек на сетке и связность пути здесь не проверяются.

| Сцена | Узел и свойство | Маршрут | Точки |
| --- | --- | --- | --- |
| [act1_village](../src/scenes/act1_village/act1_village.tscn) | `SoldierRoad.patrol_route` | `PatrolRoad` | `P1`, `P2` |
| [act1_village](../src/scenes/act1_village/act1_village.tscn) | `Feldgendarm.patrol_route` | `PatrolCenter` | `P1`, `P2`, `P3`, `P4` |
| [act1_village](../src/scenes/act1_village/act1_village.tscn) | `Polizei.patrol_route` | `PatrolForest` | `P1`, `P2` |
| [act1_village](../src/scenes/act1_village/act1_village.tscn) | `Invasion.approach_route` | `Invasion/Approach` | `A1`, `A2` |
| [act1_village](../src/scenes/act1_village/act1_village.tscn) | `Invasion.search_route` | `Invasion/Search` | `S1`, `SStove`, `S2`, `S3`, `S4` |
| [act2_road](../src/scenes/act2_road/act2_road.tscn) | `VillagePolizei.patrol_route` | `VillageRoute` | `P1`, `P2`, `P3`, `P4` |
| [act2_road](../src/scenes/act2_road/act2_road.tscn) | `CampGuard.patrol_route` | `CampRoute` | `P1`, `P2` |
| [act3_garrison](../src/scenes/act3_garrison/act3_garrison.tscn) | `StreetPatrol.patrol_route` | `StreetRoute` | `P1`, `P2` |
| [breath_test](../src/scenes/test/breath_test.tscn) | `Soldier.patrol_route` | `PatrolRoute` | `R1`, `R2` |
| [trauma_echo_test](../src/scenes/test/trauma_echo_test.tscn) | `Patrol.patrol_route` | `PatrolRoute` | `R1`, `R2` |

## Слои и маски 3D

Номер — позиция в настройках Godot, значение — отдельный бит. Маска объединяет биты. Дополнительный слой берётся из [Wound.SURFACE_LAYER](../src/player/wound.gd).

| Номер | Бит | Имя в проекте |
| ---: | ---: | --- |
| 1 | 1 | `world` |
| 2 | 2 | `player` |
| 3 | 4 | `enemies` |
| 4 | 8 | `interact` |
| 5 | 16 | `doors` |
| 6 | 32 | `see_through` |
| 7 | 64 | `без имени` |

### Значения в файлах сцен

Только явно записанные свойства. Прочерк означает отсутствие записи. Значение может задать скрипт.

| Сцена | Путь от корня или сам корень | collision_layer | collision_mask |
| --- | --- | ---: | ---: |
| [dog.tscn](../src/ai/dog.tscn) | `Dog` | 4 | — |
| [enemy.tscn](../src/ai/enemy.tscn) | `Enemy` | 4 | — |
| [player.tscn](../src/player/player.tscn) | `Player` | 2 | 53 |
| [player.tscn](../src/player/player.tscn) | `Head/Camera3D/InteractRay` | — | 9 |
| [act1_village.tscn](../src/scenes/act1_village/act1_village.tscn) | `Edges/West`, `Edges/East`, `Edges/North`, `Edges/South` | 32 | 0 |
| [act3_garrison.tscn](../src/scenes/act3_garrison/act3_garrison.tscn) | `CheckpointZone`, `ExitZone` | 0 | 2 |
| [night_dream.tscn](../src/scenes/interlude_night/night_dream.tscn) | `LoopGate` | 0 | 2 |

### Значения из скриптов

| Узел или запрос | Слой | Маска |
| --- | ---: | ---: |
| [Тело в длинных переходах и прогулках эпилога](../src/scenes/long_way/chapter.gd) | 2 | 1 |
| [Солдат](../src/ai/enemy.gd) после `_ready()` | 4 | 33 |
| [Собака](../src/ai/dog.gd) после добавления дверей | 4 | 49 |
| [Створка двери](../src/props/izba_door.gd) | 16 | 0 |
| [Interactable](../src/interaction/interactable.gd) в `_init()` | 8 | 0 |
| [SafeZone](../src/interaction/safe_zone.gd) и [RestrictedZone](../src/act3/restricted_zone.gd) | 0 | 2 |
| [Прозрачные для обзора препятствия](../src/scenes/act3_garrison/act3_layout.gd) | 32 | 0 |
| [Поверхности под каплями](../src/scenes/act2_road/act2_layout.gd) | 64 | 0 |
| [Луч капли](../src/player/wound.gd) | — | 65 |
| [Сбор геометрии навигации](../src/ai/runtime_nav_region.gd) | — | 33 |
| [Проверка наклона](../src/player/player.gd) | — | 49 |
| [Проверка света](../src/core/stealth.gd) | — | 17 |

## Указатель файлов

Считаются объявления `[node]` в каждом файле. Вложенная сцена учитывается как один экземпляр. Пути ключевых узлов указаны относительно корня. Ссылка «код» ведёт к скрипту корня.

### Игровые сцены и компоненты (21)

| Файл | Корень | Узлов | Ключевые пути |
| --- | --- | ---: | --- |
| [src/ai/dog.tscn](../src/ai/dog.tscn) · [код](../src/ai/dog.gd) | `Dog (CharacterBody3D)` | 14 | `NavAgent` |
| [src/ai/enemy.tscn](../src/ai/enemy.tscn) · [код](../src/ai/enemy.gd) | `Enemy (CharacterBody3D)` | 15 | `NavAgent` |
| [src/interaction/cellar_hatch.tscn](../src/interaction/cellar_hatch.tscn) · [код](../src/interaction/hide_spot.gd) | `CellarHatch (Area3D)` | 4 | `ViewPoint` |
| [src/interaction/hay_hide.tscn](../src/interaction/hay_hide.tscn) · [код](../src/interaction/hide_spot.gd) | `HayHide (Area3D)` | 4 | `ViewPoint` |
| [src/interaction/pickup.tscn](../src/interaction/pickup.tscn) · [код](../src/interaction/pickup.gd) | `Pickup (Area3D)` | 3 | — |
| [src/interaction/stove_nook.tscn](../src/interaction/stove_nook.tscn) · [код](../src/interaction/hide_spot.gd) | `StoveNook (Area3D)` | 4 | `ViewPoint` |
| [src/interaction/wardrobe_hide.tscn](../src/interaction/wardrobe_hide.tscn) · [код](../src/interaction/hide_spot.gd) | `WardrobeHide (Area3D)` | 11 | `DoorHinge`, `ViewPoint` |
| [src/player/player.tscn](../src/player/player.tscn) · [код](../src/player/player.gd) | `Player (CharacterBody3D)` | 16 | `Head/Camera3D`, `Head/Camera3D/PostProcess`, `Head/Camera3D/InteractRay`, `Head/Camera3D/SatchelView`, `BreathControl`, `Hunger`, `Wound`, `HideOverlay`, `ArchiveUI` |
| [src/props/izba_door.tscn](../src/props/izba_door.tscn) · [код](../src/props/izba_door.gd) | `IzbaDoor (Node3D)` | 7 | `Panel`, `Latch` |
| [src/props/signal_flare.tscn](../src/props/signal_flare.tscn) · [код](../src/props/signal_flare.gd) | `SignalFlare (Node3D)` | 4 | — |
| [src/rendering/post_process.tscn](../src/rendering/post_process.tscn) | `PostProcess (Node3D)` | 4 | — |
| [src/scenes/act1_village/act1_village.tscn](../src/scenes/act1_village/act1_village.tscn) · [код](../src/scenes/act1_village/act1_village.gd) | `Act1Village (Node3D)` | 119 | `Navigation`, `IzbaA/CellarHatch`, `IzbaA/StoveNook`, `IzbaA/Bread`, `IzbaA/RegistrationNotice`, `BurnedHouse/Memory`, `Barn/HayHide`, `Barn/Bandage`, `NoticePost/KommandanturOrder`, `ForestEdge`, `SignalFlare`, `SoldierRoad`, `Shepherd`, `Feldgendarm`, `Polizei`, `IzbaDoor`, `PrologueZone`, `Invasion`, `Player`, `Spawns`, `Overlay` |
| [src/scenes/act2_road/act2_road.tscn](../src/scenes/act2_road/act2_road.tscn) · [код](../src/scenes/act2_road/act2_road.gd) | `Act2Road (Node3D)` | 32 | `Navigation`, `Layout`, `ForestEdge`, `VillagePolizei`, `SentryFeldgendarm`, `SentrySoldier`, `CampGuard`, `CampDog`, `Player`, `Spawns`, `Overlay` |
| [src/scenes/act3_garrison/act3_garrison.tscn](../src/scenes/act3_garrison/act3_garrison.tscn) · [код](../src/scenes/act3_garrison/act3_garrison.gd) | `Act3Garrison (Node3D)` | 56 | `Navigation`, `Layout`, `DugoutZone`, `ForestEdge`, `CheckpointZone`, `ExitZone`, `YardZone`, `Bundle`, `PassCheckUI`, `Interrogation`, `OfficeScene`, `OfficeScene/Investigator`, `SentryLeft`, `SentryRight`, `StreetPatrol`, `YardGuard`, `GunCrew`, `ExitGuard`, `Player`, `Spawns`, `Overlay` |
| [src/scenes/epilogue/epilogue.tscn](../src/scenes/epilogue/epilogue.tscn) · [код](../src/scenes/epilogue/epilogue.gd) | `Epilogue (Control)` | 1 | — |
| [src/scenes/epilogue/homecoming.tscn](../src/scenes/epilogue/homecoming.tscn) · [код](../src/scenes/epilogue/homecoming.gd) | `Homecoming (Control)` | 1 | — |
| [src/scenes/interlude_night/night_dream.tscn](../src/scenes/interlude_night/night_dream.tscn) · [код](../src/scenes/interlude_night/night_dream.gd) | `NightDream (Node3D)` | 13 | `Layout`, `LoopGate`, `Player`, `Spawns`, `Overlay` |
| [src/scenes/long_way/approach.tscn](../src/scenes/long_way/approach.tscn) · [код](../src/scenes/long_way/chapter.gd) | `BeforeGarrison (Node3D)` | 1 | — |
| [src/scenes/long_way/chapter.tscn](../src/scenes/long_way/chapter.tscn) · [код](../src/scenes/long_way/chapter.gd) | `LongWay (Node3D)` | 1 | — |
| [src/scenes/long_way/road.tscn](../src/scenes/long_way/road.tscn) · [код](../src/scenes/long_way/chapter.gd) | `ForestRoad (Node3D)` | 1 | — |
| [src/ui/main_menu.tscn](../src/ui/main_menu.tscn) · [код](../src/ui/main_menu.gd) | `MainMenu (Control)` | 1 | — |

### Стенды в src/scenes/test (5)

| Файл | Корень | Узлов | Ключевые пути |
| --- | --- | ---: | --- |
| [src/scenes/test/breath_test.tscn](../src/scenes/test/breath_test.tscn) · [код](../src/scenes/test/breath_test.gd) | `BreathTest (Node3D)` | 11 | `Navigation`, `CellarHatch`, `Soldier`, `Player` |
| [src/scenes/test/hide_spots_test.tscn](../src/scenes/test/hide_spots_test.tscn) · [код](../src/scenes/test/hide_spots_test.gd) | `HideSpotsTest (Node3D)` | 18 | `StoveNook`, `WardrobeHide`, `CellarHatch`, `Player`, `Soldier` |
| [src/scenes/test/lean_test.tscn](../src/scenes/test/lean_test.tscn) · [код](../src/scenes/test/lean_test.gd) | `LeanTest (Node3D)` | 11 | `Player`, `Soldier` |
| [src/scenes/test/sandbox.tscn](../src/scenes/test/sandbox.tscn) | `Sandbox (Node3D)` | 1 | — |
| [src/scenes/test/trauma_echo_test.tscn](../src/scenes/test/trauma_echo_test.tscn) · [код](../src/scenes/test/trauma_echo_test.gd) | `TraumaEchoTest (Node3D)` | 18 | `Navigation`, `Patrol`, `Player` |

### Проверки и просмотры в tests (9)

| Файл | Корень | Узлов | Ключевые пути |
| --- | --- | ---: | --- |
| [tests/chthonic_preview.tscn](../tests/chthonic_preview.tscn) · [код](../tests/chthonic_preview.gd) | `ChthonicPreview (Node3D)` | 1 | — |
| [tests/chthonic_wiring.tscn](../tests/chthonic_wiring.tscn) · [код](../tests/chthonic_wiring.gd) | `ChthonicWiring (Node)` | 1 | — |
| [tests/dream_wiring.tscn](../tests/dream_wiring.tscn) · [код](../tests/dream_wiring.gd) | `DreamWiring (Node)` | 1 | — |
| [tests/fal_review/model_preview.tscn](../tests/fal_review/model_preview.tscn) · [код](../tests/fal_review/model_preview.gd) | `ModelPreview (PanelContainer)` | 19 | `Layout`, `Layout/Stage/Render/Studio/Camera` |
| [tests/flow_runner.tscn](../tests/flow_runner.tscn) | `FlowRunner (Node)` | 3 | `Driver`, `Driver/RunGuard` |
| [tests/forest_wiring.tscn](../tests/forest_wiring.tscn) · [код](../tests/forest_wiring.gd) | `ForestWiring (Node)` | 1 | — |
| [tests/media_wiring.tscn](../tests/media_wiring.tscn) · [код](../tests/media_wiring.gd) | `MediaWiring (Node)` | 1 | — |
| [tests/playthrough_runner.tscn](../tests/playthrough_runner.tscn) · [код](../tests/playthrough_runner.gd) | `PlaythroughRunner (Node)` | 2 | `RunGuard` |
| [tests/test_runner.tscn](../tests/test_runner.tscn) · [код](../tests/test_runner.gd) | `TestRunner (Node)` | 2 | `RunGuard` |

### Проверки и инструменты в tools (199)

| Файл | Корень | Узлов |
| --- | --- | ---: |
| [tools/capture_reunion.tscn](../tools/capture_reunion.tscn) · [код](../tools/capture_reunion.gd) | `ReunionPrint (Node)` | 1 |
| [tools/check_all_clear.tscn](../tools/check_all_clear.tscn) · [код](../tools/check_all_clear.gd) | `AllClear (Node)` | 1 |
| [tools/check_anatomy84.tscn](../tools/check_anatomy84.tscn) · [код](../tools/check_anatomy84.gd) | `Anatomy84 (Node3D)` | 2 |
| [tools/check_apples.tscn](../tools/check_apples.tscn) · [код](../tools/check_apples.gd) | `Apples (Node)` | 1 |
| [tools/check_approach79.tscn](../tools/check_approach79.tscn) · [код](../tools/check_approach79.gd) | `ApproachChecks (Node)` | 2 |
| [tools/check_arms105.tscn](../tools/check_arms105.tscn) · [код](../tools/check_arms105.gd) | `Arms105 (Node3D)` | 2 |
| [tools/check_before71.tscn](../tools/check_before71.tscn) · [код](../tools/check_before71.gd) | `BeforeChecks (Node)` | 2 |
| [tools/check_behind.tscn](../tools/check_behind.tscn) · [код](../tools/check_behind.gd) | `Behind (Node)` | 1 |
| [tools/check_belongings.tscn](../tools/check_belongings.tscn) · [код](../tools/check_belongings.gd) | `BelongingsViews (Node)` | 1 |
| [tools/check_blink100.tscn](../tools/check_blink100.tscn) · [код](../tools/check_blink100.gd) | `Blink100 (Node3D)` | 2 |
| [tools/check_body103.tscn](../tools/check_body103.tscn) · [код](../tools/check_body103.gd) | `Body103 (Node3D)` | 2 |
| [tools/check_bryansk.tscn](../tools/check_bryansk.tscn) · [код](../tools/check_bryansk.gd) | `BryanskChecks (Node)` | 2 |
| [tools/check_camp.tscn](../tools/check_camp.tscn) · [код](../tools/check_camp.gd) | `Camp (Node)` | 1 |
| [tools/check_cast.tscn](../tools/check_cast.tscn) · [код](../tools/check_cast.gd) | `Wardrobe (Node)` | 1 |
| [tools/check_cast107.tscn](../tools/check_cast107.tscn) · [код](../tools/check_cast107.gd) | `Cast107 (Node3D)` | 2 |
| [tools/check_cast108.tscn](../tools/check_cast108.tscn) · [код](../tools/check_cast108.gd) | `Cast108 (Node3D)` | 2 |
| [tools/check_cast109.tscn](../tools/check_cast109.tscn) · [код](../tools/check_cast109.gd) | `Cast109 (Node3D)` | 2 |
| [tools/check_cast87.tscn](../tools/check_cast87.tscn) · [код](../tools/check_cast87.gd) | `Cast87 (Node3D)` | 2 |
| [tools/check_cheek98.tscn](../tools/check_cheek98.tscn) · [код](../tools/check_cheek98.gd) | `Cheek98 (Node3D)` | 2 |
| [tools/check_chest104.tscn](../tools/check_chest104.tscn) · [код](../tools/check_chest104.gd) | `Chest104 (Node3D)` | 2 |
| [tools/check_child100.tscn](../tools/check_child100.tscn) · [код](../tools/check_child100.gd) | `Child100 (Node3D)` | 2 |
| [tools/check_cilia96.tscn](../tools/check_cilia96.tscn) · [код](../tools/check_cilia96.gd) | `Cilia96 (Node3D)` | 2 |
| [tools/check_cloth85.tscn](../tools/check_cloth85.tscn) · [код](../tools/check_cloth85.gd) | `Cloth85 (Node3D)` | 2 |
| [tools/check_contact103.tscn](../tools/check_contact103.tscn) · [код](../tools/check_contact103.gd) | `Contact103 (Node3D)` | 2 |
| [tools/check_contact90.tscn](../tools/check_contact90.tscn) · [код](../tools/check_contact90.gd) | `Contact90 (Node3D)` | 2 |
| [tools/check_continuity81.tscn](../tools/check_continuity81.tscn) · [код](../tools/check_continuity81.gd) | `ContinuityChecks (Node)` | 2 |
| [tools/check_coordination.tscn](../tools/check_coordination.tscn) · [код](../tools/check_coordination.gd) | `Coordination (Node)` | 1 |
| [tools/check_costume83.tscn](../tools/check_costume83.tscn) · [код](../tools/check_costume83.gd) | `CostumeChecks (Node)` | 2 |
| [tools/check_courier.tscn](../tools/check_courier.tscn) · [код](../tools/check_courier.gd) | `Courier (Node)` | 1 |
| [tools/check_cranium99.tscn](../tools/check_cranium99.tscn) · [код](../tools/check_cranium99.gd) | `Cranium99 (Node3D)` | 2 |
| [tools/check_cushion88.tscn](../tools/check_cushion88.tscn) · [код](../tools/check_cushion88.gd) | `Cushion88 (Node3D)` | 2 |
| [tools/check_damage.tscn](../tools/check_damage.tscn) · [код](../tools/check_damage.gd) | `Damage (Node)` | 1 |
| [tools/check_dental94.tscn](../tools/check_dental94.tscn) · [код](../tools/check_dental94.gd) | `Dental94 (Node3D)` | 2 |
| [tools/check_depot.tscn](../tools/check_depot.tscn) · [код](../tools/check_depot.gd) | `Unloading (Node)` | 1 |
| [tools/check_digits92.tscn](../tools/check_digits92.tscn) · [код](../tools/check_digits92.gd) | `Digits92 (Node3D)` | 2 |
| [tools/check_dispatch.tscn](../tools/check_dispatch.tscn) · [код](../tools/check_dispatch.gd) | `Dispatch (Node)` | 1 |
| [tools/check_draft.tscn](../tools/check_draft.tscn) · [код](../tools/check_draft.gd) | `DraftField (Node)` | 1 |
| [tools/check_drape86.tscn](../tools/check_drape86.tscn) · [код](../tools/check_drape86.gd) | `Drape86 (Node3D)` | 2 |
| [tools/check_dugout.tscn](../tools/check_dugout.tscn) · [код](../tools/check_dugout.gd) | `Dugout (Node)` | 1 |
| [tools/check_duty.tscn](../tools/check_duty.tscn) · [код](../tools/check_duty.gd) | `Duty (Node)` | 1 |
| [tools/check_echo75.tscn](../tools/check_echo75.tscn) · [код](../tools/check_echo75.gd) | `EchoChecks (Node)` | 2 |
| [tools/check_elbows106.tscn](../tools/check_elbows106.tscn) · [код](../tools/check_elbows106.gd) | `Elbows106 (Node3D)` | 2 |
| [tools/check_emotion100.tscn](../tools/check_emotion100.tscn) · [код](../tools/check_emotion100.gd) | `Emotion100 (Node3D)` | 2 |
| [tools/check_exchange106.tscn](../tools/check_exchange106.tscn) · [код](../tools/check_exchange106.gd) | `Exchange106 (Node3D)` | 2 |
| [tools/check_faces.tscn](../tools/check_faces.tscn) · [код](../tools/check_faces.gd) | `Faces (Node)` | 1 |
| [tools/check_faces76.tscn](../tools/check_faces76.tscn) · [код](../tools/check_faces76.gd) | `FaceChecks (Node3D)` | 2 |
| [tools/check_faces95.tscn](../tools/check_faces95.tscn) · [код](../tools/check_faces95.gd) | `Faces95 (Node)` | 2 |
| [tools/check_family76.tscn](../tools/check_family76.tscn) · [код](../tools/check_family76.gd) | `FamilyChecks (Node)` | 2 |
| [tools/check_farewell.tscn](../tools/check_farewell.tscn) · [код](../tools/check_farewell.gd) | `Farewell (Node)` | 1 |
| [tools/check_ferry.tscn](../tools/check_ferry.tscn) · [код](../tools/check_ferry.gd) | `Ferry (Node)` | 1 |
| [tools/check_fibres93.tscn](../tools/check_fibres93.tscn) · [код](../tools/check_fibres93.gd) | `Fibres93 (Node3D)` | 2 |
| [tools/check_field_gear.tscn](../tools/check_field_gear.tscn) · [код](../tools/check_field_gear.gd) | `FieldGear (Node)` | 1 |
| [tools/check_fingers105.tscn](../tools/check_fingers105.tscn) · [код](../tools/check_fingers105.gd) | `Fingers105 (Node3D)` | 2 |
| [tools/check_first.tscn](../tools/check_first.tscn) · [код](../tools/check_first.gd) | `FirstPrint (Node)` | 1 |
| [tools/check_fishing.tscn](../tools/check_fishing.tscn) · [код](../tools/check_fishing.gd) | `Fishing (Node)` | 1 |
| [tools/check_fold99.tscn](../tools/check_fold99.tscn) · [код](../tools/check_fold99.gd) | `Fold99 (Node3D)` | 2 |
| [tools/check_garrison_life.tscn](../tools/check_garrison_life.tscn) · [код](../tools/check_garrison_life.gd) | `Life (Node)` | 1 |
| [tools/check_garrison_rain.tscn](../tools/check_garrison_rain.tscn) · [код](../tools/check_garrison_rain.gd) | `GarrisonRain (Node)` | 1 |
| [tools/check_garrison_street.tscn](../tools/check_garrison_street.tscn) · [код](../tools/check_garrison_street.gd) | `GarrisonStreetCheck (Node)` | 1 |
| [tools/check_gate_contact.tscn](../tools/check_gate_contact.tscn) · [код](../tools/check_gate_contact.gd) | `GateContact (Node)` | 1 |
| [tools/check_gaze95.tscn](../tools/check_gaze95.tscn) · [код](../tools/check_gaze95.gd) | `Gaze95 (Node3D)` | 2 |
| [tools/check_gestures93.tscn](../tools/check_gestures93.tscn) · [код](../tools/check_gestures93.gd) | `Gestures93 (Node3D)` | 2 |
| [tools/check_grasp105.tscn](../tools/check_grasp105.tscn) · [код](../tools/check_grasp105.gd) | `Grasp105 (Node3D)` | 2 |
| [tools/check_grip87.tscn](../tools/check_grip87.tscn) · [код](../tools/check_grip87.gd) | `GripChecks (Node3D)` | 2 |
| [tools/check_grips93.tscn](../tools/check_grips93.tscn) · [код](../tools/check_grips93.gd) | `GripChecks93 (Node3D)` | 2 |
| [tools/check_hair101.tscn](../tools/check_hair101.tscn) · [код](../tools/check_hair101.gd) | `Hair101 (Node3D)` | 2 |
| [tools/check_hair84.tscn](../tools/check_hair84.tscn) · [код](../tools/check_hair84.gd) | `HairChecks (Node)` | 2 |
| [tools/check_hair85.tscn](../tools/check_hair85.tscn) · [код](../tools/check_hair85.gd) | `HairPhysics (Node)` | 2 |
| [tools/check_hair_light97.tscn](../tools/check_hair_light97.tscn) · [код](../tools/check_hair_light97.gd) | `HairLight97 (Node3D)` | 2 |
| [tools/check_hairline96.tscn](../tools/check_hairline96.tscn) · [код](../tools/check_hairline96.gd) | `Hairline96 (Node3D)` | 2 |
| [tools/check_hand_maps91.tscn](../tools/check_hand_maps91.tscn) · [код](../tools/check_hand_maps91.gd) | `HandMaps91 (Node3D)` | 2 |
| [tools/check_handler.tscn](../tools/check_handler.tscn) · [код](../tools/check_handler.gd) | `Handler (Node)` | 1 |
| [tools/check_head92.tscn](../tools/check_head92.tscn) · [код](../tools/check_head92.gd) | `Head92 (Node3D)` | 2 |
| [tools/check_head_maps91.tscn](../tools/check_head_maps91.tscn) · [код](../tools/check_head_maps91.gd) | `HeadMaps91 (Node3D)` | 2 |
| [tools/check_home74.tscn](../tools/check_home74.tscn) · [код](../tools/check_home74.gd) | `HomecomingChecks (Node)` | 2 |
| [tools/check_intercept.tscn](../tools/check_intercept.tscn) · [код](../tools/check_intercept.gd) | `Intercept (Node)` | 1 |
| [tools/check_izba_sound.tscn](../tools/check_izba_sound.tscn) · [код](../tools/check_izba_sound.gd) | `IzbaSound (Node)` | 1 |
| [tools/check_join108.tscn](../tools/check_join108.tscn) · [код](../tools/check_join108.gd) | `Join108 (Node3D)` | 2 |
| [tools/check_joints85.tscn](../tools/check_joints85.tscn) · [код](../tools/check_joints85.gd) | `StageChecks (Node)` | 2 |
| [tools/check_keepsake.tscn](../tools/check_keepsake.tscn) · [код](../tools/check_keepsake.gd) | `Keepsake (Node)` | 1 |
| [tools/check_kettle_view.tscn](../tools/check_kettle_view.tscn) · [код](../tools/check_kettle_view.gd) | `KettleViews (Node)` | 1 |
| [tools/check_landscape.tscn](../tools/check_landscape.tscn) · [код](../tools/check_landscape.gd) | `LandscapeViews (Node)` | 1 |
| [tools/check_letter.tscn](../tools/check_letter.tscn) · [код](../tools/check_letter.gd) | `RoadLetter (Node)` | 1 |
| [tools/check_lida.tscn](../tools/check_lida.tscn) · [код](../tools/check_lida.gd) | `Lida (Node)` | 1 |
| [tools/check_lids97.tscn](../tools/check_lids97.tscn) · [код](../tools/check_lids97.gd) | `Lids97 (Node3D)` | 2 |
| [tools/check_light102.tscn](../tools/check_light102.tscn) · [код](../tools/check_light102.gd) | `Light102 (Node3D)` | 2 |
| [tools/check_likeness94.tscn](../tools/check_likeness94.tscn) · [код](../tools/check_likeness94.gd) | `Likeness94 (Node3D)` | 2 |
| [tools/check_lips93.tscn](../tools/check_lips93.tscn) · [код](../tools/check_lips93.gd) | `Lips93 (Node3D)` | 2 |
| [tools/check_lips99.tscn](../tools/check_lips99.tscn) · [код](../tools/check_lips99.gd) | `Lips99 (Node3D)` | 2 |
| [tools/check_mess.tscn](../tools/check_mess.tscn) · [код](../tools/check_mess.gd) | `Mess (Node)` | 1 |
| [tools/check_mill.tscn](../tools/check_mill.tscn) · [код](../tools/check_mill.gd) | `Mill (Node)` | 1 |
| [tools/check_mood89.tscn](../tools/check_mood89.tscn) · [код](../tools/check_mood89.gd) | `Mood89 (Node3D)` | 2 |
| [tools/check_morning.tscn](../tools/check_morning.tscn) · [код](../tools/check_morning.gd) | `Morning (Node)` | 1 |
| [tools/check_motion76.tscn](../tools/check_motion76.tscn) · [код](../tools/check_motion76.gd) | `MotionChecks (Node3D)` | 2 |
| [tools/check_motion83.tscn](../tools/check_motion83.tscn) · [код](../tools/check_motion83.gd) | `Motion83 (Node3D)` | 2 |
| [tools/check_mouth89.tscn](../tools/check_mouth89.tscn) · [код](../tools/check_mouth89.gd) | `Mouth89 (Node3D)` | 2 |
| [tools/check_nails107.tscn](../tools/check_nails107.tscn) · [код](../tools/check_nails107.gd) | `Nails107 (Node3D)` | 2 |
| [tools/check_neck101.tscn](../tools/check_neck101.tscn) · [код](../tools/check_neck101.gd) | `Neck101 (Node3D)` | 2 |
| [tools/check_neck103.tscn](../tools/check_neck103.tscn) · [код](../tools/check_neck103.gd) | `Neck103 (Node3D)` | 2 |
| [tools/check_neck104.tscn](../tools/check_neck104.tscn) · [код](../tools/check_neck104.gd) | `Neck104 (Node3D)` | 2 |
| [tools/check_neck96.tscn](../tools/check_neck96.tscn) · [код](../tools/check_neck96.gd) | `Neck96 (Node3D)` | 2 |
| [tools/check_night.tscn](../tools/check_night.tscn) · [код](../tools/check_night.gd) | `NightView (Node)` | 1 |
| [tools/check_north_gate.tscn](../tools/check_north_gate.tscn) · [код](../tools/check_north_gate.gd) | `NorthGate (Node)` | 1 |
| [tools/check_nose98.tscn](../tools/check_nose98.tscn) · [код](../tools/check_nose98.gd) | `Nose98 (Node3D)` | 2 |
| [tools/check_oral_drive90.tscn](../tools/check_oral_drive90.tscn) · [код](../tools/check_oral_drive90.gd) | `OralDrive90 (Node3D)` | 2 |
| [tools/check_orbit100.tscn](../tools/check_orbit100.tscn) · [код](../tools/check_orbit100.gd) | `Orbit100 (Node3D)` | 2 |
| [tools/check_orbit96.tscn](../tools/check_orbit96.tscn) · [код](../tools/check_orbit96.gd) | `Orbit96 (Node3D)` | 2 |
| [tools/check_order.tscn](../tools/check_order.tscn) · [код](../tools/check_order.gd) | `Order (Node)` | 1 |
| [tools/check_pads88.tscn](../tools/check_pads88.tscn) · [код](../tools/check_pads88.gd) | `Pads88 (Node3D)` | 2 |
| [tools/check_palm87.tscn](../tools/check_palm87.tscn) · [код](../tools/check_palm87.gd) | `Palm87 (Node3D)` | 2 |
| [tools/check_palms106.tscn](../tools/check_palms106.tscn) · [код](../tools/check_palms106.gd) | `Palms106 (Node3D)` | 2 |
| [tools/check_patrol_rain.tscn](../tools/check_patrol_rain.tscn) · [код](../tools/check_patrol_rain.gd) | `PatrolRain (Node)` | 1 |
| [tools/check_performance84.tscn](../tools/check_performance84.tscn) · [код](../tools/check_performance84.gd) | `Performance84 (Node3D)` | 2 |
| [tools/check_photo_album.tscn](../tools/check_photo_album.tscn) · [код](../tools/check_photo_album.gd) | `PhotoAlbumChecks (Node)` | 2 |
| [tools/check_photograph.tscn](../tools/check_photograph.tscn) · [код](../tools/check_photograph.gd) | `Photograph (Node)` | 1 |
| [tools/check_pinna92.tscn](../tools/check_pinna92.tscn) · [код](../tools/check_pinna92.gd) | `Pinna92 (Node3D)` | 2 |
| [tools/check_pinna98.tscn](../tools/check_pinna98.tscn) · [код](../tools/check_pinna98.gd) | `Pinna98 (Node3D)` | 2 |
| [tools/check_player107.tscn](../tools/check_player107.tscn) · [код](../tools/check_player107.gd) | `Player107 (Node3D)` | 2 |
| [tools/check_player108.tscn](../tools/check_player108.tscn) · [код](../tools/check_player108.gd) | `Player108 (Node3D)` | 2 |
| [tools/check_player109.tscn](../tools/check_player109.tscn) · [код](../tools/check_player109.gd) | `Player109 (Node3D)` | 2 |
| [tools/check_porridge.tscn](../tools/check_porridge.tscn) · [код](../tools/check_porridge.gd) | `Porridge (Node)` | 1 |
| [tools/check_portrait87.tscn](../tools/check_portrait87.tscn) · [код](../tools/check_portrait87.gd) | `Portrait87 (Node3D)` | 2 |
| [tools/check_portrait_resume.tscn](../tools/check_portrait_resume.tscn) · [код](../tools/check_portrait_resume.gd) | `PortraitResume (Node)` | 1 |
| [tools/check_portraits83.tscn](../tools/check_portraits83.tscn) · [код](../tools/check_portraits83.gd) | `Portraits83 (Node3D)` | 2 |
| [tools/check_post73.tscn](../tools/check_post73.tscn) · [код](../tools/check_post73.gd) | `PostChecks (Node)` | 2 |
| [tools/check_posts.tscn](../tools/check_posts.tscn) · [код](../tools/check_posts.gd) | `Posts (Node)` | 1 |
| [tools/check_prologue76.tscn](../tools/check_prologue76.tscn) · [код](../tools/check_prologue76.gd) | `PrologueChecks (Node)` | 2 |
| [tools/check_rain.tscn](../tools/check_rain.tscn) · [код](../tools/check_rain.gd) | `FirstRain (Node)` | 1 |
| [tools/check_recall.tscn](../tools/check_recall.tscn) · [код](../tools/check_recall.gd) | `RecallChecks (Node)` | 1 |
| [tools/check_receipt.tscn](../tools/check_receipt.tscn) · [код](../tools/check_receipt.gd) | `Receipt (Node)` | 1 |
| [tools/check_recordings.tscn](../tools/check_recordings.tscn) · [код](../tools/check_recordings.gd) | `RecordingChecks (Node)` | 1 |
| [tools/check_reflection90.tscn](../tools/check_reflection90.tscn) · [код](../tools/check_reflection90.gd) | `Reflection90 (Node3D)` | 2 |
| [tools/check_release.tscn](../tools/check_release.tscn) · [код](../tools/check_release.gd) | `ReleaseChecks (Node)` | 1 |
| [tools/check_relief.tscn](../tools/check_relief.tscn) · [код](../tools/check_relief.gd) | `Relief (Node)` | 1 |
| [tools/check_reply.tscn](../tools/check_reply.tscn) · [код](../tools/check_reply.gd) | `Reply (Node)` | 1 |
| [tools/check_report.tscn](../tools/check_report.tscn) · [код](../tools/check_report.gd) | `ReportChecks (Node)` | 1 |
| [tools/check_report_view.tscn](../tools/check_report_view.tscn) · [код](../tools/check_report_view.gd) | `ReportView (Node)` | 1 |
| [tools/check_responses.tscn](../tools/check_responses.tscn) · [код](../tools/check_responses.gd) | `Responses (Node)` | 1 |
| [tools/check_return80.tscn](../tools/check_return80.tscn) · [код](../tools/check_return80.gd) | `AutumnChecks (Node)` | 2 |
| [tools/check_return_visit.tscn](../tools/check_return_visit.tscn) · [код](../tools/check_return_visit.gd) | `ReturnVisit (Node)` | 1 |
| [tools/check_road72.tscn](../tools/check_road72.tscn) · [код](../tools/check_road72.gd) | `RoadChecks (Node)` | 2 |
| [tools/check_road78.tscn](../tools/check_road78.tscn) · [код](../tools/check_road78.gd) | `RoadChecks (Node)` | 2 |
| [tools/check_roadside.tscn](../tools/check_roadside.tscn) · [код](../tools/check_roadside.gd) | `Roadside (Node)` | 1 |
| [tools/check_roster.tscn](../tools/check_roster.tscn) · [код](../tools/check_roster.gd) | `Roster (Node)` | 1 |
| [tools/check_scarf97.tscn](../tools/check_scarf97.tscn) · [код](../tools/check_scarf97.gd) | `Scarf97 (Node3D)` | 2 |
| [tools/check_scatter89.tscn](../tools/check_scatter89.tscn) · [код](../tools/check_scatter89.gd) | `Scatter89 (Node3D)` | 2 |
| [tools/check_sealed.tscn](../tools/check_sealed.tscn) · [код](../tools/check_sealed.gd) | `Sealed (Node)` | 1 |
| [tools/check_search.tscn](../tools/check_search.tscn) · [код](../tools/check_search.gd) | `SearchField (Node)` | 1 |
| [tools/check_seeds.tscn](../tools/check_seeds.tscn) · [код](../tools/check_seeds.gd) | `Seeds (Node)` | 1 |
| [tools/check_sentries.tscn](../tools/check_sentries.tscn) · [код](../tools/check_sentries.gd) | `Sentries (Node)` | 1 |
| [tools/check_shelter.tscn](../tools/check_shelter.tscn) · [код](../tools/check_shelter.gd) | `ShelterField (Node)` | 1 |
| [tools/check_shepherd.tscn](../tools/check_shepherd.tscn) · [код](../tools/check_shepherd.gd) | `Shepherd (Node)` | 1 |
| [tools/check_shoulders102.tscn](../tools/check_shoulders102.tscn) · [код](../tools/check_shoulders102.gd) | `Shoulders102 (Node3D)` | 2 |
| [tools/check_shoulders104.tscn](../tools/check_shoulders104.tscn) · [код](../tools/check_shoulders104.gd) | `Shoulders104 (Node3D)` | 2 |
| [tools/check_signal.tscn](../tools/check_signal.tscn) · [код](../tools/check_signal.gd) | `SignalPost (Node)` | 1 |
| [tools/check_skin101.tscn](../tools/check_skin101.tscn) · [код](../tools/check_skin101.gd) | `Skin101 (Node3D)` | 2 |
| [tools/check_skin95.tscn](../tools/check_skin95.tscn) · [код](../tools/check_skin95.gd) | `Skin95 (Node3D)` | 2 |
| [tools/check_sleeve105.tscn](../tools/check_sleeve105.tscn) · [код](../tools/check_sleeve105.gd) | `StageChecks (Node)` | 2 |
| [tools/check_sleeves86.tscn](../tools/check_sleeves86.tscn) · [код](../tools/check_sleeves86.gd) | `Sleeves86 (Node)` | 2 |
| [tools/check_smile99.tscn](../tools/check_smile99.tscn) · [код](../tools/check_smile99.gd) | `Smile99 (Node3D)` | 2 |
| [tools/check_socket93.tscn](../tools/check_socket93.tscn) · [код](../tools/check_socket93.gd) | `Socket93 (Node3D)` | 2 |
| [tools/check_soft94.tscn](../tools/check_soft94.tscn) · [код](../tools/check_soft94.gd) | `Soft94 (Node3D)` | 2 |
| [tools/check_speech85.tscn](../tools/check_speech85.tscn) · [код](../tools/check_speech85.gd) | `Speech85 (Node3D)` | 2 |
| [tools/check_stage102.tscn](../tools/check_stage102.tscn) · [код](../tools/check_stage102.gd) | `StageChecks (Node)` | 2 |
| [tools/check_stage103.tscn](../tools/check_stage103.tscn) · [код](../tools/check_stage103.gd) | `StageChecks (Node)` | 2 |
| [tools/check_stage104.tscn](../tools/check_stage104.tscn) · [код](../tools/check_stage104.gd) | `StageChecks (Node)` | 2 |
| [tools/check_stage84.tscn](../tools/check_stage84.tscn) · [код](../tools/check_stage84.gd) | `StageChecks (Node)` | 2 |
| [tools/check_stage86.tscn](../tools/check_stage86.tscn) · [код](../tools/check_stage86.gd) | `Stage86 (Node3D)` | 2 |
| [tools/check_static107.tscn](../tools/check_static107.tscn) · [код](../tools/check_static107.gd) | `Static107 (Node3D)` | 2 |
| [tools/check_steps.tscn](../tools/check_steps.tscn) · [код](../tools/check_steps.gd) | `Steps (Node)` | 1 |
| [tools/check_strands102.tscn](../tools/check_strands102.tscn) · [код](../tools/check_strands102.gd) | `Strands102 (Node3D)` | 2 |
| [tools/check_strands98.tscn](../tools/check_strands98.tscn) · [код](../tools/check_strands98.gd) | `Strands98 (Node3D)` | 2 |
| [tools/check_street107.tscn](../tools/check_street107.tscn) · [код](../tools/check_street107.gd) | `Street107 (Node3D)` | 2 |
| [tools/check_street108.tscn](../tools/check_street108.tscn) · [код](../tools/check_street108.gd) | `Street108 (Node3D)` | 2 |
| [tools/check_street109.tscn](../tools/check_street109.tscn) · [код](../tools/check_street109.gd) | `Street109 (Node3D)` | 2 |
| [tools/check_street70.tscn](../tools/check_street70.tscn) · [код](../tools/check_street70.gd) | `StreetChecks (Node)` | 2 |
| [tools/check_street_digits92.tscn](../tools/check_street_digits92.tscn) · [код](../tools/check_street_digits92.gd) | `StreetDigits92 (Node)` | 2 |
| [tools/check_street_hands91.tscn](../tools/check_street_hands91.tscn) · [код](../tools/check_street_hands91.gd) | `StreetHands91 (Node3D)` | 2 |
| [tools/check_study_props.tscn](../tools/check_study_props.tscn) · [код](../tools/check_study_props.gd) | `CheckStudyProps (Node)` | 1 |
| [tools/check_syllables86.tscn](../tools/check_syllables86.tscn) · [код](../tools/check_syllables86.gd) | `Syllables86 (Node3D)` | 2 |
| [tools/check_tape.tscn](../tools/check_tape.tscn) · [код](../tools/check_tape.gd) | `Tape (Node)` | 1 |
| [tools/check_tape_album.tscn](../tools/check_tape_album.tscn) · [код](../tools/check_tape_album.gd) | `TapeAlbumChecks (Node)` | 2 |
| [tools/check_tear89.tscn](../tools/check_tear89.tscn) · [код](../tools/check_tear89.gd) | `Tear89 (Node3D)` | 2 |
| [tools/check_throat97.tscn](../tools/check_throat97.tscn) · [код](../tools/check_throat97.gd) | `Throat97 (Node3D)` | 2 |
| [tools/check_tissue88.tscn](../tools/check_tissue88.tscn) · [код](../tools/check_tissue88.gd) | `Tissue88 (Node3D)` | 2 |
| [tools/check_touch109.tscn](../tools/check_touch109.tscn) · [код](../tools/check_touch109.gd) | `Touch109 (Node3D)` | 2 |
| [tools/check_touch88.tscn](../tools/check_touch88.tscn) · [код](../tools/check_touch88.gd) | `TouchChecks (Node3D)` | 2 |
| [tools/check_transfer106.tscn](../tools/check_transfer106.tscn) · [код](../tools/check_transfer106.gd) | `Transfer106 (Node3D)` | 2 |
| [tools/check_unease.tscn](../tools/check_unease.tscn) · [код](../tools/check_unease.gd) | `UneaseField (Node)` | 1 |
| [tools/check_village69.tscn](../tools/check_village69.tscn) · [код](../tools/check_village69.gd) | `VillageChecks (Node)` | 2 |
| [tools/check_wardrobe82.tscn](../tools/check_wardrobe82.tscn) · [код](../tools/check_wardrobe82.gd) | `WardrobeChecks (Node)` | 2 |
| [tools/check_way77.tscn](../tools/check_way77.tscn) · [код](../tools/check_way77.gd) | `WayChecks (Node)` | 2 |
| [tools/check_weather.tscn](../tools/check_weather.tscn) · [код](../tools/check_weather.gd) | `Rain (Node)` | 1 |
| [tools/check_webbing.tscn](../tools/check_webbing.tscn) · [код](../tools/check_webbing.gd) | `Webbing (Node)` | 1 |
| [tools/check_wet_duty.tscn](../tools/check_wet_duty.tscn) · [код](../tools/check_wet_duty.gd) | `WetDuty (Node)` | 1 |
| [tools/check_world82.tscn](../tools/check_world82.tscn) · [код](../tools/check_world82.gd) | `WorldChecks (Node)` | 2 |
| [tools/check_yard.tscn](../tools/check_yard.tscn) · [код](../tools/check_yard.gd) | `YardViews (Node)` | 1 |
| [tools/check_years.tscn](../tools/check_years.tscn) · [код](../tools/check_years.gd) | `Years (Node)` | 1 |
| [tools/presentation_check.tscn](../tools/presentation_check.tscn) · [код](../tools/presentation_check.gd) | `PresentationChecks (Node)` | 1 |
