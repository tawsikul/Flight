#!/bin/bash
# shotm.sh NAME args...  -> /tmp/NAME.png : the Godot game drawn by the MOBILE renderer (Vulkan in software), which is what iPad, phone and PC really use
n=$1; shift; cd /home/claude/fg/game
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json timeout 280 xvfb-run -a -s "-screen 0 1180x820x24" /home/claude/godot-dl/godot --path . --rendering-method mobile --rendering-driver vulkan --resolution 1180x820 -- noupdate dots=1 "$@" > /tmp/$n.log 2>&1
grep -i "SCRIPT ERROR\|SHADER ERROR\|saved" /tmp/$n.log | cut -c1-200 | head -6; grep -A3 "SHADER ERROR\|SCRIPT ERROR" /tmp/$n.log | grep "at:\|:[0-9]* - " | sort | uniq -c | head -5; cp /tmp/g_shot.png /tmp/$n.png
