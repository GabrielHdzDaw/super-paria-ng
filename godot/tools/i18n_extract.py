"""Saca los textos visibles (en español) de los .gd para el CSV de traducciones.

Uso: python3 tools/i18n_extract.py > /tmp/strings.txt
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FILES = list((ROOT / "scenes").rglob("*.gd")) + [ROOT / "src/engine/catalog.gd", ROOT / "src/ui/toast.gd",
    ROOT / "src/ui/joker_view.gd", ROOT / "src/autoload/platform.gd", ROOT / "src/engine/roguelike_run.gd",
    ROOT / "src/autoload/session.gd"]
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')
SKIP = re.compile(r'^(res://|user://|[a-z0-9_./%]*$|[A-Z_0-9]+$|#)')


def strings():
    seen = []
    for f in sorted(FILES):
        if "/dev/" in str(f):
            continue
        for line in f.read_text(encoding="utf-8").splitlines():
            code = line.split("##")[0]
            if code.strip().startswith("#") or "push_warning" in code or "load(" in code or "preload(" in code:
                continue
            for m in LIT.finditer(code):
                s = m.group(1)
                if len(s) < 2 or SKIP.match(s) or not re.search(r"[A-Za-zÁÉÍÓÚáéíóúÑñ]", s):
                    continue
                if s in ("text", "kind", "name", "desc") or s.startswith("_") or "%s.png" in s:
                    continue
                if s not in seen:
                    seen.append(s)
    return seen


if __name__ == "__main__":
    for s in strings():
        print(s)
