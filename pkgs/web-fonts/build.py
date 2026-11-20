"""Build minimal latin+russian woff2 web fonts.

usage: build.py OUT_DIR IOSEVKA_DIR INTER_DIR WEIGHTS
"""
import sys
from pathlib import Path

from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTCollection, TTFont

out, iosevka_dir, inter_dir, weights = sys.argv[1:]
out = Path(out)
out.mkdir(parents=True, exist_ok=True)

# Basic Latin, Latin-1, common punctuation/symbols, Russian Cyrillic + №
UNICODES = [
    *range(0x20, 0x7F),
    *range(0xA0, 0x100),
    0x0131, 0x0152, 0x0153, 0x02C6, 0x02DA, 0x02DC,
    *range(0x2010, 0x2028), *range(0x2030, 0x203B),
    0x20AC, 0x20BD, 0x2122, 0x2190, 0x2191, 0x2192, 0x2193, 0x2212,
    0x0401, *range(0x0410, 0x0450), 0x0451, 0x2116,
]


def freeze_alternate(font, tag, index):
    """Point cmap at alternate `index` (1-based) of feature `tag`."""
    gsub = font["GSUB"].table
    alts = {}
    for fr in gsub.FeatureList.FeatureRecord:
        if fr.FeatureTag != tag:
            continue
        for li in fr.Feature.LookupListIndex:
            lookup = gsub.LookupList.Lookup[li]
            for st in lookup.SubTable:
                st = st.ExtSubTable if lookup.LookupType == 7 else st
                for src, dst in (getattr(st, "alternates", None) or {}).items():
                    alts[src] = dst[index - 1]
    if not alts:
        sys.exit(f"{tag}: no alternates found")
    for table in font["cmap"].tables:
        for cp, glyph in table.cmap.items():
            if glyph in alts:
                table.cmap[cp] = alts[glyph]


def subset(font, path, features):
    opts = Options()
    opts.flavor = "woff2"
    opts.layout_features = features
    opts.hinting = False
    opts.desubroutinize = True
    opts.name_IDs = [1, 2, 4, 6]
    opts.name_languages = [0x409]
    opts.notdef_outline = True
    opts.glyph_names = False
    opts.drop_tables += ["DSIG", "STAT"] if "fvar" not in font else ["DSIG"]
    if not features:
        opts.drop_tables += ["GSUB", "GPOS", "GDEF"]
    s = Subsetter(opts)
    s.populate(unicodes=UNICODES)
    s.subset(font)
    font.flavor = "woff2"
    font.save(path)
    print(f"{path.name}: {path.stat().st_size} B")


# Iosevka Extended: static per weight, upright + italic
for weight in weights.split(","):
    ttc = Path(iosevka_dir) / f"Iosevka-{weight}.ttc"
    # PostScript names: Iosevka-[Weight-]Extended[-Italic], Regular omits weight
    w = "" if weight == "Regular" else f"{weight}-"
    for slope in ("", "-Italic"):
        ps = f"Iosevka-{w}Extended{slope}"
        f = next((f for f in TTCollection(ttc) if f["name"].getDebugName(6) == ps), None)
        if f is None:
            sys.exit(f"{ps} not found in {ttc.name}")
        freeze_alternate(f, "cv47", 8)
        # monospace: no kerning, so drop all layout features
        subset(f, out / f"IosevkaExtended-{weight}{slope}.woff2", [])

# Inter: variable fonts cover every weight in one file
for name in ("InterVariable", "InterVariable-Italic"):
    f = TTFont(Path(inter_dir) / f"{name}.ttf")
    subset(f, out / f"{name}.woff2", ["kern", "ccmp", "mark", "mkmk"])
