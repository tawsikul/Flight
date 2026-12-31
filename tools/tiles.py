#!/usr/bin/env python3
# For tests in this workspace only: the Godot game here cannot reach the internet by itself, so it asks this small relay,
# which fetches each map tile once with curl and keeps it. Viewing only: a tile is fetched when the game asks for it.
#   /vt/<path>   -> https://tiles.versatiles.org/tiles/<path>
#   /eox/<path>  -> https://tiles.maps.eox.at/wmts/1.0.0/s2cloudless-2024_3857/default/g/<path>
#   /usgs/<path> -> https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/<path>
import http.server, socketserver, subprocess, os, hashlib, sys
ROOT = {'vt': 'https://tiles.versatiles.org/tiles/', 'eox': 'https://tiles.maps.eox.at/wmts/1.0.0/s2cloudless-2024_3857/default/g/', 'usgs': 'https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/'}
KEEP = '/home/claude/tilecache/'
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        p = self.path.lstrip('/').split('/', 1)
        if len(p) < 2 or p[0] not in ROOT or '..' in p[1]: self.send_response(400); self.end_headers(); return
        f = KEEP + hashlib.sha1(self.path.encode()).hexdigest()
        if not os.path.exists(f):
            r = subprocess.run(['curl', '-s', '-m', '40', '-o', f + '.part', '-w', '%{http_code}', ROOT[p[0]] + p[1]], capture_output=True, text=True); code = r.stdout.strip()
            if code == '200': os.replace(f + '.part', f)
            else:
                try: os.remove(f + '.part')
                except OSError: pass
                if code in ('404', '204'): open(f + '.none', 'w').close()
                else: self.send_response(502); self.end_headers(); return
        if os.path.exists(f + '.none') and not os.path.exists(f): self.send_response(404); self.end_headers(); return
        b = open(f, 'rb').read(); self.send_response(200); self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b)
class S(socketserver.ThreadingMixIn, http.server.HTTPServer): daemon_threads = True; allow_reuse_address = True
S(('127.0.0.1', int(sys.argv[1]) if len(sys.argv) > 1 else 8123), H).serve_forever()
