#!/usr/bin/env python3
"""Copies the learning and history cards’ words, puzzles and map into the web app. Run it after editing Gist.json, Learning.json, Globe.json, People.json or Trivia.json."""
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent
for name, copy in (("Gist", "gistdata"), ("Learning", "learndata"), ("Globe", "globedata"), ("People", "peopledata"), ("Trivia", "triviadata")):
    data = json.loads((root / f"macOS/Resources/{name}.json").read_text(encoding="utf-8"))
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    (root / f"web/js/{copy}.js").write_text(f"// A copy of macOS/Resources/{name}.json. A test checks that they match.\nexport default {text};\n", encoding="utf-8")
