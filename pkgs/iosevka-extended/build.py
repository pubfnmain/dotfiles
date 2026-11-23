"""Extract Iosevka Extended faces from iosevka-bin TTCs and freeze feature alternates.

usage: build.py OUT_DIR IOSEVKA_DIR TAG=INDEX[,TAG=INDEX...]
"""
import sys
from pathlib import Path

from fontTools.ttLib import TTCollection

out, iosevka_dir, features = sys.argv[1:]
out = Path(out)
out.mkdir(parents=True, exist_ok=True)
features = [(t, int(i)) for t, i in (f.split("=") for f in features.split(",") if f)]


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


for ttc in sorted(Path(iosevka_dir).glob("Iosevka-*.ttc")):
    for f in TTCollection(ttc):
        # typographic family/subfamily: "Iosevka" + "[Weight ]Extended[ Slope]"; skips Term/Fixed
        name = f["name"]
        if name.getDebugName(16) != "Iosevka" or "Extended" not in name.getDebugName(17):
            continue
        for tag, index in features:
            freeze_alternate(f, tag, index)
        path = out / f"{f['name'].getDebugName(6)}.ttf"
        f.save(path)
        print(path.name)
