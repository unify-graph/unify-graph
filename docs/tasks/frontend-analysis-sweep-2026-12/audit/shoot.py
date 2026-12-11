import sys, json, pathlib, functools, http.server, threading
from playwright.sync_api import sync_playwright
SITE = pathlib.Path(sys.argv[1]); OUT = pathlib.Path(sys.argv[2]); V = pathlib.Path(sys.argv[3])
class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*a): pass
srv = http.server.ThreadingHTTPServer(("127.0.0.1",0), functools.partial(Q, directory=str(SITE)))
threading.Thread(target=srv.serve_forever, daemon=True).start()
base = f"http://127.0.0.1:{srv.server_address[1]}/"
LOCAL = {"d3.v7.min.js": V/"d3/dist/d3.min.js", "topojson.v3.min.js": V/"topojson/dist/topojson.min.js", "land-110m.json": V/"world-atlas/land-110m.json"}
views = ["graph","dashboard","bridges","cascade","scatter","chord","structural","radial","evidence","map","timeline"]
rep = {"external": [], "errors": {}, "overflow": {}, "timing": {}}
def route(r):
    u = r.request.url
    if u.startswith(base): return r.continue_()
    rep["external"].append(u)
    for k,p in LOCAL.items():
        if u.endswith(k): return r.fulfill(path=str(p))
    r.abort()
with sync_playwright() as pw:
    b = pw.chromium.launch()
    for name,(w,h) in {"desktop":(1440,900),"phone":(390,844)}.items():
        ctx = b.new_context(viewport={"width":w,"height":h}, device_scale_factor=1, is_mobile=(name=="phone"), has_touch=(name=="phone"))
        pg = ctx.new_page(); errs=[]
        pg.on("console", lambda m: errs.append(m.text[:300]) if m.type=="error" else None)
        pg.on("pageerror", lambda e: errs.append("PAGEERROR "+str(e)[:300]))
        pg.route("**/*", route)
        pg.goto(base+"index.html"); pg.wait_for_timeout(2500)
        for v in views:
            n0=len(errs)
            try:
                pg.evaluate("v=>document.querySelector(`[data-view=${v}]`).click()", v)
            except Exception as e: errs.append(f"click {v}: {e}")
            pg.wait_for_timeout(1800)
            pg.screenshot(path=str(OUT/f"{name}-{v}.jpg"), type="jpeg", quality=60)
            rep["overflow"][f"{name}-{v}"] = pg.evaluate("()=>({sw:document.documentElement.scrollWidth,iw:innerWidth,sh:document.documentElement.scrollHeight,ih:innerHeight})")
            rep["errors"][f"{name}-{v}"] = errs[n0:]
        rep["errors"][f"{name}-load"] = errs[:]
        if name=="desktop":
            rep["a11y"] = pg.evaluate("""()=>({buttons:document.querySelectorAll('button').length,
              clickableNonButton:[...document.querySelectorAll('*')].filter(e=>e.onclick||getComputedStyle(e).cursor==='pointer').filter(e=>!['BUTTON','A','INPUT','SELECT'].includes(e.tagName)).length,
              svgNoLabel:[...document.querySelectorAll('svg')].filter(s=>!s.getAttribute('aria-label')&&!s.querySelector('title')).length,
              lang:document.documentElement.lang, h1:document.querySelectorAll('h1').length, focusable:document.querySelectorAll('a,button,input,select,[tabindex]').length})""")
        ctx.close()
    # compare.html
    pg = b.new_page(viewport={"width":1440,"height":900}); errs=[]
    pg.on("console", lambda m: errs.append(m.text[:300]) if m.type=="error" else None); pg.route("**/*", route)
    pg.goto(base+"compare.html"); pg.wait_for_timeout(1500); pg.screenshot(path=str(OUT/"desktop-compare.jpg"), type="jpeg", quality=60, full_page=True)
    rep["errors"]["compare"]=errs
    b.close()
rep["external"]=sorted(set(rep["external"]))
print(json.dumps(rep, indent=1))
