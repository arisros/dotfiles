#!/usr/bin/env python3
"""Fill the "Image content" placeholders of a converted deck.

usage: describe.py <deck.md> <descriptions.json>

descriptions.json maps an image file name (sNN-slide.png, sNN-<hash>.png) to its
transcription. Every embed of that image in the markdown gets the same text.
"""

import json
import re
import sys
from pathlib import Path

EMBED = re.compile(r"(!\[[^\]]*\]\([^)]*/(?P<name>[^/)]+)\)\n\n> \*\*Image content:\*\*\n>\n)(?:>.*\n?)+")


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    md_path = Path(sys.argv[1])
    descriptions = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
    used = set()

    def fill(match):
        name = match.group("name")
        if name not in descriptions:
            return match.group(0)
        used.add(name)
        body = "\n".join(f"> {line}".rstrip() for line in descriptions[name].strip().splitlines())
        return match.group(1) + body + "\n"

    text = EMBED.sub(fill, md_path.read_text(encoding="utf-8"))
    md_path.write_text(text, encoding="utf-8")
    unknown = sorted(set(descriptions) - used)
    left = len(re.findall(r"^> TODO$", text, flags=re.M))
    print(f"{md_path.name}: filled {len(used)} images, {left} TODO left" + (f", unmatched keys: {unknown}" if unknown else ""))


if __name__ == "__main__":
    main()
