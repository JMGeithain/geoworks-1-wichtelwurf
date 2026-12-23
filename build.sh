#!/bin/sh
# Wichtelwurf fuer das Ensemble-1.2-Profil bauen.
# Aufruf: SDK=/pfad/zu/pcgeos-1-sdk-v2 sh build.sh
#   -> out/WICHTEL.GEO (deutsch) und out/en/WICHTEEN.GEO (englisch)
# Bilder (app/art.inc, app/artdef.inc) und Symbol neu erzeugen mit
#   python3 tools/make_art.py && python3 tools/make_icon.py
set -eu
cd "$(dirname "$0")"
HERE=$(pwd)
SDK=${SDK:-"$HERE/../pcgeos-1-sdk-v2"}
if [ ! -f "$SDK/sdk.pl" ]; then
    echo "SDK nicht gefunden: $SDK" >&2
    echo "SDK auf das pcgeos-1-sdk-v2-Verzeichnis setzen." >&2
    exit 2
fi
mkdir -p "$HERE/out"
python3 "$HERE/tools/build_icon.py" "$HERE/icon/icon_wichtel.pcx" "$HERE/out/icon"
# ---- deutsch: Wichtelwurf -----------------------------------------------------
: > "$HERE/app/lang.inc"
(cd "$SDK" && perl sdk.pl check --project "$HERE/app" && perl sdk.pl build --project "$HERE/app" >/dev/null)
# Hilfetext und Formatlaeufe fuer das echte Hilfefenster (Chunks 0x8a/0x8e).
GA_LANG=de python3 "$HERE/tools/gen_helptext.py" 8a 8e "$HERE/out"
SDK="$SDK" perl "$HERE/tools/postbuild.pl" \
    "$SDK/build/wichtel/wichtel.geo" "$HERE/out/WICHTEL.GEO" "$HERE/out/icon" 640 410 de
echo "Gebaut: $HERE/out/WICHTEL.GEO"

# ---- englisch: Wichtelwurf EN -------------------------------------------------
EN="$HERE/out/app_en"
rm -rf "$EN"
mkdir -p "$EN" "$HERE/out/en"
cp "$HERE"/app/*.nasm "$HERE"/app/*.inc "$EN"/
echo '%define LANG_EN 1' > "$EN/lang.inc"
sed -e 's/"name": "wichtel"/"name": "wichteen"/' \
    -e 's/"long_name": "Wichtelwurf"/"long_name": "Wichtelwurf EN"/' \
    -e 's/"token": "WIWU"/"token": "WIWE"/' "$HERE/app/project.json" > "$EN/project.json"
(cd "$SDK" && perl sdk.pl check --project "$EN" && perl sdk.pl build --project "$EN" >/dev/null)
GA_LANG=en python3 "$HERE/tools/gen_helptext.py" 8a 8e "$HERE/out/en"
SDK="$SDK" perl "$HERE/tools/postbuild.pl" \
    "$SDK/build/wichteen/wichteen.geo" "$HERE/out/en/WICHTEEN.GEO" "$HERE/out/icon" 640 410 en
echo "Gebaut: $HERE/out/en/WICHTEEN.GEO"
