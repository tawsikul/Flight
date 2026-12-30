#!/bin/bash
# shot.sh NAME args...  -> /tmp/NAME.png (the Godot game at the browser reference size)
n=$1; shift; cd /home/claude/fg/game
timeout 280 xvfb-run -a -s "-screen 0 1180x820x24" /home/claude/godot-dl/godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --resolution 1180x820 -- noupdate dots=1 "$@" 2>&1 | grep -i "SCRIPT ERROR\|ERROR:\|   at:\|saved" | grep -v "ALSA\|alsa\|resources still\|ObjectDB\|cleanup\|clear (" | head -12; cp /tmp/g_shot.png /tmp/$n.png 2>/dev/null
