#!/bin/bash
# webbuild.sh GAME OUT GODOT [webd webm]: builds the web page (page, two engines, parts/). Only parts that changed are made again
set -e; T=$(cd "$(dirname "$0")" && pwd); G=$(cd "$1" && pwd); mkdir -p "$2/parts"; W=$(cd "$2" && pwd); X=$3; shift 3; P="${*:-webd webm}"; cd "$G"
K=$(mktemp); cp export_presets.cfg $K; trap 'cp $K "$G/export_presets.cfg"' EXIT; python3 $T/packs.py prepare . | tail -1 | cut -c1-80
rm -f $W/index.* $W/one.* $W/many.*; for n in one many; do v=Web; [ $n = many ] && v="Web many"; $X --headless --path . --export-release "$v" $W/$n.html 2>&1 | grep -i "^error\|shell" | head -5 || true; done; python3 $T/webpage.py . $W
L=$(mktemp); python3 $T/packs.py list . $P > $L; while read p f; do case $f in *b2-*) continue;; esac; if [ ! -f $W/parts/$f.gz ]; then rm -f $W/parts/${f%-*}-*; $X --headless --path . --export-pack "$p" /tmp/part.pck < /dev/null 2>&1 | grep -i "^error" | head -2 || true; (stat -c %s /tmp/part.pck 2>/dev/null || stat -f %z /tmp/part.pck) > $W/parts/$f.size; gzip -9 -c /tmp/part.pck > $W/parts/$f.gz; echo "made $f"; fi; done < $L
python3 $T/packs.py webmanifest . $W/parts; du -sh $W/parts
