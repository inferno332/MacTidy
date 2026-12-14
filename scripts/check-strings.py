# SPDX-License-Identifier: GPL-3.0-or-later
"""Fails when text the compiler found in the code has no Vietnamese translation."""
import json, pathlib, re, sys

catalog = json.loads(pathlib.Path("Localization/Localizable.xcstrings").read_text())["strings"]
problems, used = [], set()


def values(text):
    return sorted(re.findall(r"%(?:\d+\$)?(lld|lf|d|@)", text.replace("%%", "")))


for file in pathlib.Path(sys.argv[1]).glob("*.stringsdata"):
    data = json.loads(file.read_text())
    if not pathlib.Path(data["source"]).exists():
        continue
    for entry in (entry for table in data["tables"].values() for entry in table):
        key = entry["key"]
        used.add(key)
        item = catalog.get(key, {})
        if item.get("shouldTranslate") is False:
            continue
        text = item.get("localizations", {}).get("vi", {}).get("stringUnit", {}).get("value")
        where = f'{data["source"]}:{entry["location"]["startingLine"]}: "{key}"'
        if not text:
            problems.append(f"{where} has no Vietnamese text")
        elif values(text) != values(key):
            problems.append(f"{where} has other values in Vietnamese: {text}")
problems += [f'"{key}" is in the catalog but not in the code' for key in catalog.keys() - used]
print("\n".join(sorted(set(problems))), end="\n" if problems else "")
sys.exit(bool(problems))
