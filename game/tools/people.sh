#!/bin/bash
# rebuild the pilots and picture them from the front: people.sh [speed]
set -e; cd /home/claude/fg/tools; python3 person_strong.py > /tmp/ps.log 2>&1; SRC=/tmp/man2/ OUT=/home/claude/fg/people2/ python3 conv_person.py man-ga man-jet man-cap >> /tmp/ps.log
G=/home/claude/fg/game; cp /home/claude/fg/people2/man-*.glb /home/claude/fg/people2/man-*.json $G/people/; for f in man-jet man-cap; do cp /tmp/man2/$f.webp $G/people/tex/; done; cd $G; timeout 250 /home/claude/godot-dl/godot --headless --path . --import > /tmp/imp.log 2>&1 || true
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json timeout 200 xvfb-run -a -s "-screen 0 1500x900x24" /home/claude/godot-dl/godot --path . --rendering-method mobile --rendering-driver vulkan --resolution 1500x900 -s tools/people_front.gd -- ${1:-0} > /tmp/ms.log 2>&1; grep -i "script error" -A3 /tmp/ms.log | head -5 || true
python3 -c "from PIL import Image; Image.open('/tmp/front.png').convert('RGB').save('/tmp/front.jpg',quality=90)"
