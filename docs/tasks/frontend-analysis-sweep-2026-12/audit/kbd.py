import sys,functools,http.server,threading
from playwright.sync_api import sync_playwright
class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*a): pass
srv=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(Q,directory=sys.argv[1])); threading.Thread(target=srv.serve_forever,daemon=True).start()
base=f"http://127.0.0.1:{srv.server_address[1]}/"; errs=[]
with sync_playwright() as pw:
    b=pw.chromium.launch(); pg=b.new_page(viewport={"width":1440,"height":900})
    pg.on("pageerror",lambda e:errs.append(str(e))); pg.on("console",lambda m:errs.append(m.text) if m.type=="error" else None)
    pg.goto(base+"index.html#view=dashboard"); pg.wait_for_function("window._graphNode"); pg.wait_for_timeout(800)
    print('clickable non-native without tabindex:', pg.evaluate("[...document.querySelectorAll('[onclick], tr.clickable, .lead-card, th[data-sort]')].filter(e=>!e.matches('button,a[href],input')&&e.tabIndex<0).length"))
    print('focusable:', pg.evaluate("document.querySelectorAll('a[href],button,input,[tabindex=\"0\"]').length"), '| nav current:', pg.evaluate("document.querySelector('nav [aria-current]')?.dataset.view"))
    # keyboard: focus first data row, press Enter
    name=pg.evaluate("(()=>{const r=document.querySelector('#dashboard tbody tr.clickable'); r.focus(); return r.querySelector('td').textContent.trim()})()")
    pg.keyboard.press("Enter"); pg.wait_for_timeout(600)
    print('row', name, '-> view', pg.evaluate("currentView"), '| selected', pg.evaluate("selectedNode&&selectedNode.name"), '| focus on', pg.evaluate("document.activeElement.id"))
    # sortable header by keyboard
    pg.goto(base+"compare.html"); pg.goto(base+"index.html#view=dashboard"); pg.wait_for_function("window._graphNode"); pg.wait_for_timeout(600)
    first=pg.evaluate("document.querySelector('#dashboard tbody tr td').textContent.trim()")
    pg.evaluate("document.querySelector('th[data-sort=mention_count]').focus()"); pg.keyboard.press("Enter"); pg.wait_for_timeout(400)
    print('sort by keyboard changed first row:', first != pg.evaluate("document.querySelector('#dashboard tbody tr td').textContent.trim()"))
    # search Enter
    pg.fill('#search','ghislaine'); pg.press('#search','Enter'); pg.wait_for_timeout(500)
    print('search Enter ->', pg.evaluate("selectedNode&&selectedNode.id"), '| svg labelled:', pg.evaluate("[...document.querySelectorAll('svg')].every(s=>s.getAttribute('aria-label'))"))
    pg.evaluate("document.querySelector('[data-view=structural]').click()"); pg.wait_for_timeout(600)
    print('pressed states:', pg.evaluate("[...document.querySelectorAll('#structural-tabs button')].map(b=>b.getAttribute('aria-pressed')).join(',')"))
    print('errors',errs); b.close()
