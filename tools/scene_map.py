"""Build the project scene inventory without opening the editor or importing assets."""
from __future__ import annotations

import argparse
import os
from collections import defaultdict
from pathlib import Path
import posixpath
import re
import sys
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "SCENE_MAP.md"
SECTIONS = {
    "game": "Игровые сцены и компоненты",
    "stand": "Стенды в src/scenes/test",
    "tests": "Проверки и просмотры в tests",
    "tools": "Проверки и инструменты в tools",
}
KEY_TYPES = {"NavigationRegion3D", "NavigationAgent3D", "CharacterBody3D",
             "Camera3D", "RayCast3D", "Area3D", "CanvasLayer"}
KEY_NAMES = {"Layout", "Spawns", "Invasion", "Interrogation", "OfficeScene",
             "ViewPoint", "NavAgent", "Panel", "DoorHinge", "BreathControl",
             "SatchelView", "Hunger", "Wound", "Driver", "RunGuard"}


def scene_paths() -> list[str]:
    paths = []
    # Ignore non-project trees in the same way as the scene integrity test.
    for folder, dirs, names in os.walk(ROOT):
        if ".gdignore" in names:
            dirs.clear()
            continue
        dirs[:] = [d for d in dirs if not d.startswith(".") and d != "addons"]
        for name in names:
            if name.endswith(".tscn") and not name.startswith("."):
                paths.append((Path(folder) / name).relative_to(ROOT).as_posix())
    return sorted(paths)


def group(path):
    if path.startswith("src/scenes/test/"):
        return "stand"
    return next((k for k in ("tests", "tools") if path.startswith(k + "/")), "game")


def link(path, label=None):
    return f"[{label or path}](../{quote(path)})"


def scene_row(path, collisions, nav, routes):
    """Read Godot text section headers only. Do not expand other scenes recursively."""
    text = (ROOT / path).read_text(encoding="utf-8-sig")
    resources = {}
    nodes = []
    keys = []
    markers = defaultdict(list)
    references = []
    root_script = None
    for block in re.split(r"(?m)(?=^\[)", text):
        header, _, props = block.partition("\n")
        if not header.startswith(("[node ", "[ext_resource ")):
            continue
        fields = dict(re.findall(r'(\w+)="([^"]*)"', header))
        if header.startswith("[ext_resource "):
            resources[fields["id"]] = fields["path"].removeprefix("res://")
            continue
        name = fields["name"]
        parent = fields.get("parent", ".")
        node = name if parent == "." else parent + "/" + name
        kind = fields.get("type")
        if not nodes:
            script = re.search(r'^script\s*=\s*ExtResource\("([^"]+)"\)', props, re.M)
            if script:
                root_script = resources[script[1]]
            if not kind:
                instance = re.search(r'instance=ExtResource\("([^"]+)"\)', header)
                if not instance:
                    raise ValueError(f"{path}: unsupported scene root")
                kind = resources[instance[1]]
            root = f"{name} ({kind})"
        elif kind in KEY_TYPES or name in KEY_NAMES or "instance=ExtResource(" in header:
            keys.append(node)
        nodes.append(node)
        if kind == "Marker3D":
            markers[parent].append(name)
        for field, target in re.findall(
                r'^(patrol_route|approach_route|search_route)\s*=\s*NodePath\("([^"]+)"\)', props, re.M):
            references.append((node, field, posixpath.normpath(posixpath.join(node, target))))
        if kind == "NavigationRegion3D":
            nav.append(link(path, Path(path).stem) + " / " + code(node))
        masks = dict(re.findall(r"^collision_(layer|mask)\s*=\s*(\d+)", props, re.M))
        if masks:
            collisions[path, masks.get("layer", "—"), masks.get("mask", "—")].append(node)
    if not nodes:
        raise ValueError(f"{path}: no node declarations")
    for node, field, target in references:
        route = ", ".join(map(code, markers.get(target, []))) or "—"
        routes.append(f"| {link(path, Path(path).stem)} | {code(node + '.' + field)} | {code(target)} | {route} |")
    title = link(path)
    if root_script:
        title += " · " + link(root_script, "код")
    row = f"| {title} | {code(root)} | {len(nodes)} |"
    if group(path) != "tools":
        row += " " + (", ".join(map(code, keys)) or "—") + " |"
    return row


def code(value):
    return "`" + value.replace("|", r"\|") + "`"


def build():
    settings = (ROOT / "project.godot").read_text(encoding="utf-8-sig")
    start = re.search(r'^run/main_scene="res://([^"]+)"', settings, re.M)
    if not start or not (ROOT / start[1]).is_file():
        raise ValueError("project.godot: missing main scene")
    layers = {int(n): name for n, name in re.findall(
        r'^3d_physics/layer_(\d+)="([^"]+)"', settings, re.M)}
    wound = (ROOT / "src/player/wound.gd").read_text(encoding="utf-8")
    surface = re.search(r"^const SURFACE_LAYER\s*:?=\s*1\s*<<\s*(\d+)", wound, re.M)
    if not surface:
        raise ValueError("review SURFACE_LAYER in src/player/wound.gd")
    layers.setdefault(int(surface[1]) + 1, "без имени")
    rows, collisions, nav, routes = defaultdict(list), defaultdict(list), [], []
    paths = scene_paths()
    for path in paths:
        rows[group(path)].append(scene_row(path, collisions, nav, routes))
    lines = [
        "# Карта сцен Godot 4", "",
        f"Вход из [project.godot](../project.godot) → {link(start[1])}. "
        f"Всего файлов `.tscn` — **{len(paths)}**. Игровых и переиспользуемых — **{len(rows['game'])}**. "
        f"Стендов, проверок и инструментов — **{len(paths)-len(rows['game'])}**.", "",
        "Обновление — `python tools/scene_map.py`. Сверка без записи — `python tools/scene_map.py --check`. "
        "Список строится по файлам проекта, пропуская скрытые пути, `addons` и каталоги с `.gdignore`. "
        "Числа, входная сцена, именованные слои и таблицы сцен читаются с диска. "
        "Описание сборки в коде и значений после запуска требует ручной сверки в [генераторе](../tools/scene_map.py).", "",
        "## Что создаётся во время игры", "",
        "- В деревьях трёх актов узлы `Player`, `Navigation`, маршруты и экземпляры патрулей уже есть в сценах. "
        "В [player.tscn](../src/player/player.tscn) камера и луч находятся под `Player/Head/Camera3D`. "
        "У солдата и собаки собственный `NavAgent`.", "",
        "- У [chapter.gd](../src/scenes/long_way/chapter.gd) три входа. У `chapter.tscn` оба флага выключены, "
        "у `road.tscn` включён `road`, у `approach.tscn` включены `road` и `approach`. "
        "В `_setup()` появляются `CharacterBody3D` с капсулой и камерой, солнце, звук и `CanvasLayer` с панелью. "
        "В `_chapter()` под узлом местности создаются окружение, персонажи и предметы. "
        "В `_spawn_watch()` маршруты патрулей выбираются из `LANES`, фонари зависят от эпизода и качества. "
        "Положение поезда обновляет `_physics_process()` через `soundscape.pose()`. Для съёмки оставляйте физику включённой.", "",
        "- В [homecoming.gd](../src/scenes/epilogue/homecoming.gd) постановка и прогулка используют разные "
        "`SubViewport`. [return_walk.gd](../src/scenes/epilogue/return_walk.gd) наследует `chapter.gd`, "
        "переносит тело с камерой, солнце и ближний звук в мир прогулки. Интерфейс остаётся в основном окне.", "",
        "**NavigationRegion3D в файлах** — " + ", ".join(nav) + ". "
        "[RuntimeNavRegion](../src/ai/runtime_nav_region.gd) ждёт физические кадры перед сборкой сетки. "
        "Проверка проходимости маршрутов должна дождаться сигнала `baked`.", "",
        "### Маршруты из NodePath", "",
        "Пути показаны от корня сцены. Перечислены прямые дочерние `Marker3D` в порядке объявления. "
        "Положение точек на сетке и связность пути здесь не проверяются.", "",
        "| Сцена | Узел и свойство | Маршрут | Точки |", "| --- | --- | --- | --- |", *routes, "",
        "## Слои и маски 3D", "",
        "Номер — позиция в настройках Godot, значение — отдельный бит. Маска объединяет биты. "
        "Дополнительный слой берётся из [Wound.SURFACE_LAYER](../src/player/wound.gd).", "",
        "| Номер | Бит | Имя в проекте |", "| ---: | ---: | --- |",
    ]
    lines.extend(f"| {n} | {1 << (n-1)} | {code(name)} |" for n, name in sorted(layers.items()))
    lines.extend([
        "", "### Значения в файлах сцен", "",
        "Только явно записанные свойства. Прочерк означает отсутствие записи. Значение может задать скрипт.", "",
        "| Сцена | Путь от корня или сам корень | collision_layer | collision_mask |", "| --- | --- | ---: | ---: |",
    ])
    for (path, layer, mask), names in collisions.items():
        lines.append(f"| {link(path, Path(path).name)} | {', '.join(map(code, names))} | {layer} | {mask} |")
    lines.extend([
        "", "### Значения из скриптов", "",
        "| Узел или запрос | Слой | Маска |", "| --- | ---: | ---: |",
        "| [Тело в длинных переходах и прогулках эпилога](../src/scenes/long_way/chapter.gd) | 2 | 1 |",
        "| [Солдат](../src/ai/enemy.gd) после `_ready()` | 4 | 33 |",
        "| [Собака](../src/ai/dog.gd) после добавления дверей | 4 | 49 |",
        "| [Створка двери](../src/props/izba_door.gd) | 16 | 0 |",
        "| [Interactable](../src/interaction/interactable.gd) в `_init()` | 8 | 0 |",
        "| [SafeZone](../src/interaction/safe_zone.gd) и [RestrictedZone](../src/act3/restricted_zone.gd) | 0 | 2 |",
        "| [Прозрачные для обзора препятствия](../src/scenes/act3_garrison/act3_layout.gd) | 32 | 0 |",
        "| [Поверхности под каплями](../src/scenes/act2_road/act2_layout.gd) | 64 | 0 |",
        "| [Луч капли](../src/player/wound.gd) | — | 65 |",
        "| [Сбор геометрии навигации](../src/ai/runtime_nav_region.gd) | — | 33 |",
        "| [Проверка наклона](../src/player/player.gd) | — | 49 |",
        "| [Проверка света](../src/core/stealth.gd) | — | 17 |",
        "", "## Указатель файлов", "",
        "Считаются объявления `[node]` в каждом файле. Вложенная сцена учитывается как один экземпляр. "
        "Пути ключевых узлов указаны относительно корня. Ссылка «код» ведёт к скрипту корня.",
    ])
    for section, label in SECTIONS.items():
        lines.extend(["", f"### {label} ({len(rows[section])})", ""])
        header, rule = "| Файл | Корень | Узлов |", "| --- | --- | ---: |"
        if section != "tools":
            header += " Ключевые пути |"
            rule += " --- |"
        lines.extend([header, rule, *rows[section]])
    return "\n".join(lines) + "\n", len(paths)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="compare the existing map without writing")
    args = parser.parse_args()
    content, count = build()
    if args.check:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != content:
            print("Stale or missing docs/SCENE_MAP.md. Run python tools/scene_map.py", file=sys.stderr)
            return 1
        print(f"OK docs/SCENE_MAP.md ({count} scenes)")
    else:
        OUT.write_bytes(content.encode("utf-8"))
        print(f"Wrote docs/SCENE_MAP.md ({count} scenes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
