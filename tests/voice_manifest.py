"""Export the same line IDs the UrhoX demo actually plays."""
from pathlib import Path
import json
from lupa.lua54 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime()
groups = {}
for module in ("VoiceLines", "RoadLines"):
    table = lua.execute((root / f"scripts/student/{module}.lua").read_text(encoding="utf8"))
    assert not groups.keys() & set(table.keys())
    groups.update(table.items())
lines = []
for key in sorted(groups):
    for n in range(1, len(groups[key]) + 1):
        row = groups[key][n]
        lines.append(dict(output_name=row.id, category=key, character_name=row.who, text=row.text))
assert len(set(row["output_name"] for row in lines)) == len(lines)
print(len(lines), "lines in", len(list(groups.keys())), "groups, longest", max(len(r["text"]) for r in lines))
(root / "docs/voice-lines.json").write_text(json.dumps(lines, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
