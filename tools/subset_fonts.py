"""Rebuild the two small CJK fonts after changing the Chinese UI.

Run with Python 3.11+ and fonttools at the repository root. Inputs, from
notofonts/noto-cjk, go in build/ as documented in docs/assets.md.
"""
from hashlib import file_digest
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

DEST = Path("game/art/type")
SOURCES = {
    "NotoSerifCJKsc-Bold.otf": ("serif", "8af07d4b6c2e82bcc72a30e066eaf295f11b9424f4aad2eaa9fe0e9c3b38fc73"),
    "NotoSansCJKsc-Medium.otf": ("sans", "ca094f6b0001fb048ca39ddd797a0cdb0179e1e55c6561e111c49c3e6a61d7b7"),
}


def checked(filename: str, checksum: str) -> Path:
    path = Path("build") / filename
    with path.open("rb") as source:
        if file_digest(source, "sha256").hexdigest() != checksum:
            raise ValueError(f"Check upstream revision and license for {filename}")
    return path


def main():
    DEST.mkdir(parents=True, exist_ok=True)
    content = "".join(p.read_text(encoding="utf-8") for p in sorted(Path("game").rglob("*.gd")))
    glyphs = {ord(char) for char in content if char.isprintable()} | set(range(32, 127))
    notice = []
    for filename, (style, digest) in SOURCES.items():
        font = TTFont(checked(filename, digest), recalcTimestamp=False)
        notice.append(font["name"].getDebugName(0))
        options = subset.Options()
        options.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14]
        subsetter = subset.Subsetter(options)
        subsetter.populate(unicodes=glyphs)
        subsetter.subset(font)
        missing = glyphs - set(font.getBestCmap())
        if missing:
            raise ValueError("Missing characters " + "".join(map(chr, sorted(missing))))
        family = "Nightwatch " + style.capitalize()
        for record in font["name"].names:
            if record.nameID in (1, 3, 4, 6):
                name = family.replace(" ", "-") if record.nameID == 6 else family
                record.string = name.encode(record.getEncoding())
        for data in font["CFF "].cff.topDictIndex:
            data.FamilyName = data.FullName = family
        font["CFF "].cff.fontNames = [family.replace(" ", "-")]
        font.save(DEST / f"watch-{style}.otf")
        print(style, len(glyphs), "characters")
    terms = checked("Serif-OFL.txt", "6a73f9541c2de74158c0e7cf6b0a58ef774f5a780bf191f2d7ec9cc53efe2bf2")
    (DEST / "OFL.txt").write_text("\n".join(notice) + "\n\n" + terms.read_text(encoding="utf-8"),
                                 encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
