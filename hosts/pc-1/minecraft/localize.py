# Port of prom.localizer.ProminenceLocalizer (prominence-localization-1.0.0.jar).
# The mod only runs on the client, but FTB Quests and Pufferfish's Skills send
# quest/skill text from the server, so the server tree is translated at build time.
# usage: localize.py <game dir> <prominence_localization config dir>
import json
import os
import re
import sys

game_dir, loc_dir = sys.argv[1:3]

with open(os.path.join(loc_dir, "config.json"), encoding="utf-8") as f:
    config = json.load(f)
lang_dir = os.path.join(loc_dir, "lang", config["default_language"])
exclude = [e.lower() for e in config["exclude_extensions"]]


def java_len(s):
    # Java sorts by UTF-16 length
    return len(s.encode("utf-16-le")) // 2


def load_lang(name):
    try:
        with open(os.path.join(lang_dir, name + ".json"), encoding="utf-8") as f:
            return {k: v for k, v in json.load(f).items() if isinstance(v, str)}
    except FileNotFoundError:
        return {}


def skip(path):
    name = os.path.basename(path).lower()
    return any(name.endswith(e) for e in exclude) or "." not in name


def process(path, multi, simple):
    try:
        with open(path, encoding="utf-8", newline="") as f:
            original = content = f.read()
    except (OSError, UnicodeDecodeError):
        return
    for regex, value in multi:
        content = regex.sub(lambda _: value, content, count=1)
    for key, value in simple:
        content = content.replace(key, value)
    if content != original:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(content)


for target in config["targets"]:
    d = {}
    for name in target["lang_files"]:
        d.update(load_lang(name))
    if not d:
        continue
    by_len = sorted(d.items(), key=lambda kv: -java_len(kv[0]))
    multi = []
    for key, value in by_len:
        if "||" not in key:
            continue
        anchors = [p.strip("".join(map(chr, range(33)))) for p in key.split("||")]
        anchors = [a for a in anchors if a]
        if anchors:
            multi.append((re.compile(r"[\s\S]*?".join(map(re.escape, anchors))), value))
    simple = [(k, v) for k, v in by_len if "||" not in k]

    path = os.path.join(game_dir, target["path"])
    if os.path.isdir(path):
        for root, _, files in os.walk(path):
            for name in files:
                p = os.path.join(root, name)
                if not skip(p):
                    process(p, multi, simple)
    elif os.path.isfile(path) and not skip(path):
        process(path, multi, simple)
