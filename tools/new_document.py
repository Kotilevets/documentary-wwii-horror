#!/usr/bin/env python3
"""A blank document for the author: JSON in the archive and an item resource.

Does not invent a text. The slot says the text is not in yet. Run from the
repository root:

    python -I tools/new_document.py doc_example --title "текст автора"

--json and --item write somewhere else (tests). Nothing is placed in a level.
"""
import argparse
import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("doc_id")
    parser.add_argument("--title", default="текст автора")
    parser.add_argument("--act", type=int, default=1)
    parser.add_argument("--type", default="letter")
    parser.add_argument("--json", dest="json_path", default="")
    parser.add_argument("--item", dest="item_path", default="")
    args = parser.parse_args()
    entry = {
        "id": args.doc_id,
        "act": args.act,
        "type": args.type,
        "title": {"ru": args.title, "de": ""},
        "text_status": "pending",
        "text": {"ru": "", "de": ""},
        "archive_note": {"ru": "текст автора"},
        "related": [],
        "sources": [{"title": "текст автора", "url": ""}],
        "found_in": {"act": args.act, "place": ""},
        "photo": {
            "file": "",
            "caption": "текст автора",
            "date": "",
            "place": "",
            "credit": "",
            "license": "",
            "source_url": "",
            "status": "pending",
            "names_real_people": False,
            "author_approved": False,
        },
        "epilogue_note": {"ru": "текст автора", "text_status": "pending"},
        "unlock": "epilogue",
    }
    json_path = Path(args.json_path) if args.json_path else ROOT / "assets" / "data" / "archive" / f"{args.doc_id}.json"
    item_path = Path(args.item_path) if args.item_path else ROOT / "assets" / "data" / "items" / f"{args.doc_id}.tres"
    json_path.parent.mkdir(parents=True, exist_ok=True)
    item_path.parent.mkdir(parents=True, exist_ok=True)
    json_path.write_text(json.dumps([entry], ensure_ascii=False, indent=2) + "\n")
    item_path.write_text(
        "\n".join([
            '[gd_resource type="Resource" script_class="ItemData" load_steps=2 format=3]',
            "",
            '[ext_resource type="Script" path="res://src/inventory/item_data.gd" id="1_item"]',
            "",
            "[resource]",
            'script = ExtResource("1_item")',
            f'id = "{args.doc_id}"',
            f'display_name = "{args.title}"',
            f'document_id = "{args.doc_id}"',
            "",
        ])
    )


if __name__ == "__main__":
    main()
