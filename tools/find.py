import sys;src=open('tools/safari.py').read();exec(src[:src.index("B='http://localhost:8123/';WHAT")])
B='http://localhost:8123/'
def part(q,sec=90):
    d.get(B+'tools/parts.html?'+q)
    for i in range(sec):
        time.sleep(1);p=d.execute_script("return window.__p||[]")
        if p and p[-1].startswith('END'): break
    for l in d.execute_script("return window.__p||[]"): log('PART',q,'|',l)
def game(q,plane='b77w',sec=70,eng='gpu'):
    d.execute_script("localStorage.clear();sessionStorage.clear();localStorage.setItem('fs-engine',arguments[1]);localStorage.setItem('fs-plane',arguments[0]);localStorage.setItem('fs-gfx','high')",plane,eng)
    d.get(B+'?nosw&rec'+q);up=wait_game('G'+q);time.sleep(8);state('G'+q)
    w=d.execute_script("return localStorage.getItem('fs-engine-why')");mem('G'+q)
    if up and not w: js("__sim.menu.hide();__sim.start('stand')",'stand');time.sleep(12);state('G'+q);mem('G'+q);grab('g'+q.replace('&','_'));w=d.execute_script("return localStorage.getItem('fs-engine-why')")
    log('GAME',q or '(all cuts)','->','STOPPED '+w if w else 'fine')
try:
    d.get(B+'files.json');log(d.execute_script("return navigator.userAgent"))
    part('w=sheet');part('w=squeeze&u=m/b77w-hull.webp')
    for q in ('','&notr','&plain','&ownd','&notr&plain','&notr&plain&ownd'): 
        try: game(q)
        except Exception as e: log('EXC',q,str(e)[:300])
except Exception as e: log('STOP',traceback.format_exc()[-600:])
finally:
    try: d.quit()
    except Exception: pass
