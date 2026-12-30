import pathlib

n = 0
for p in pathlib.Path("lib").rglob("*.dart"):
    t = p.read_text(encoding="utf-8")
    if "package:flutter/material.dart" in t:
        p.write_text(
            t.replace("package:flutter/material.dart", "package:material_ui/material_ui.dart"),
            encoding="utf-8",
        )
        n += 1
print("files migrated:", n)
