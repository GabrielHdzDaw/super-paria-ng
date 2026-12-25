"""Check the editable CSV before importing it in Godot."""
import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOKEN = re.compile(r"%%|%[+0-9.]*[dsf]|\n")
LITERAL = re.compile(r'(?:\btr|\b_t|UI\.(?:button|title|text))\("([^"]+)"')
FIELD = re.compile(r'"(?:name|desc|bonus|text|bio)"\s*:\s*"([^"]+)"')
INVARIANT = {"VS", "MAX", "DEMO", "GODLIKE"}


def main():
    errors = []
    seen = set()
    with (ROOT / "i18n/strings.csv").open(encoding="utf-8", newline="") as src:
        rows = csv.reader(src)
        header = next(rows)
        if header != ["keys", "es", "en", "pt_BR", "it"]:
            errors.append(f"Unexpected columns: {header}")
        for row in rows:
            if len(row) != len(header) or not all(s.strip() for s in row):
                errors.append(f"Missing field at line {rows.line_num}")
                continue
            key = row[0]
            if key in seen:
                errors.append(f"Duplicate key: {key}")
            seen.add(key)
            for locale, value in zip(header[1:], row[1:]):
                if TOKEN.findall(key) != TOKEN.findall(value):
                    errors.append(f"{locale}: format mismatch: {key}")
                if (key.startswith(" "), key.endswith(" ")) != (value.startswith(" "), value.endswith(" ")):
                    errors.append(f"{locale}: spacing mismatch: {key!r}")

    for folder in ("src", "scenes"):
        for path in (ROOT / folder).rglob("*.gd"):
            for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if line.lstrip().startswith("#"):
                    continue
                literals = LITERAL.findall(line)
                if path.name == "catalog.gd":
                    literals += FIELD.findall(line)
                for text in literals:
                    key = text.replace("\\n", "\n")
                    if key in seen or key in INVARIANT or not re.search("[a-zA-Z]{2}", key):
                        continue
                    errors.append(f"{path.name}:{n}: missing {key!r}")
    if errors:
        raise SystemExit("\n".join(errors))
    print(f"{len(seen)} keys, {len(header) - 1} languages OK")


if __name__ == "__main__":
    main()
