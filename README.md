# Wichtelwurf für GeoWorks 1 – Version 1.0

*English edition: **Wichtelwurf EN** (`WICHTEEN.GEO`), see [readme.txt](readme.txt).*

Freche Wichtel necken ein verschneites Bergdorf, und du wirfst mit
Schneebällen zurück. Native 8086-Anwendung für das Ensemble-1.2-Profil des
[PC/GEOS 1 SDK](https://github.com/dnesbitt142/pcgeos-1-sdk-v2) (GeoWorks 1.28).
Name, Figuren, Landschaft, Schriftzug, Töne und Code sind eigene.

![Spiel in GeoWorks 1.28](docs/wichtelwurf.gif)

Bedienung und Punkte: [liesmich.txt](liesmich.txt).

## Technik

- 624 x 400 Pixel, ab etwa 1250 x 800 doppelt so groß.
- Bewegtes wird im Speicher zusammengesetzt und mit einem `GrDrawBitmap`
  gezeichnet; nur geänderte Rechtecke, deshalb flackert nichts.
- Der BIOS-Zähler (18,2 Hz) gibt den Takt: auf jedem Rechner gleich schnell.
- `tools/make_art.py` zeichnet alle Bilder und packt sie auf rund 38 KB.
- Töne über den PC-Lautsprecher, abschaltbar.

## Bauen und testen

```sh
SDK=/pfad/zu/pcgeos-1-sdk-v2 sh build.sh        # out/WICHTEL.GEO, out/en/WICHTEEN.GEO
SDK=/pfad/zu/pcgeos-1-sdk-v2 sh tests/test.sh   # Emulator-Test (unicorn, pillow)
python3 tools/make_art.py && python3 tools/make_icon.py   # Bilder neu (numpy, pillow)
```

## Stand

Deutsche Fassung geprüft in GeoWorks 1.28 unter DOSBox 0.74 mit VGA 640x480:
Start aus dem GeoManager, Spiel, Menüs, Hilfe, Info, Minimieren, Beenden. Die
englische Fassung, das doppelt große Bild und alle Regeln sind im
Emulator-Test geprüft, aber noch nicht in GeoWorks; ebenso wenig die
64K-Treiber und der Klang.

Hinweis für andere Programme: Das SDK setzt das Geode-Attribut 0x0400
(mehrfach startbar). Liegen die Variablen im Codesegment, teilen sich zwei
Instanzen diese, und das Bild steht. `tools/postbuild.pl` löscht das Bit.

## Lizenz

Apache-Lizenz 2.0, Copyright 2026 Johannes Möller.
