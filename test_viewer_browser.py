"""Playwright smoke test (CI only; not required by the Windows installer)."""
from pathlib import Path
import tempfile
from html import escape
from playwright.sync_api import sync_playwright
import build_profiles as b
import binding_viewer as v

def legacy(report,hw):
    # The v0.3.0 HTML table structure used by the existing local viewer.
    parts=["<html><p>Historical reference only; current LIVE actions are not verified. · precision curve · SC slots 3, 4.</p><ul>"]
    for (side,ctl),cmds in b.d.AXIS_COMMANDS.items():
        parts.append(f'<li>{side} · {ctl} axis {hw[side]["axes"][ctl]} → {escape(", ".join(c.label for c in cmds))}</li>')
    parts.append("</ul><p>Unavailable action IDs: 0</p>")
    for mode in b.MODES:
        parts.append(f"<section><h2>{mode}</h2><table><tbody>")
        for r in report:
            if r["mode"]!=mode:continue
            cells=[r["side"],f'{b.d.PHYSICAL_LABELS[r["control"]]} / {r["physical"]}',r["label"],r.get("virtual",r["status"])]
            parts.append("<tr>"+''.join(f"<td>{escape(x)}</td>" for x in cells)+"</tr>")
        parts.append("</tbody></table></section>")
    return ''.join(parts)+"</html>"

def main():
    hw=b.defaults()
    _,_,report,missing,_=b.compile_profiles("dc541901-9847-47ca-82ef-65ae48b94b19","dc541902-9847-47ca-82ef-65ae48b94b19",hw,b.reference_catalog())
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
        p=Path(tmp)/"viewer.html";p.write_text(v.render(report,missing,False,"standard",(1,2),hw,example=True),encoding="utf-8")
        old=Path(tmp)/"old.html";old.write_text(legacy(report,hw),encoding="utf-8")
        browser=pw.chromium.launch(args=["--no-sandbox"])
        page=browser.new_page(viewport={"width":1440,"height":1000});errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
        page.goto(p.as_uri())
        assert page.locator(".sticks article").count()==2
        assert "Discord PTT" in page.locator(".detail").first.inner_text()
        assert "Wingman AI PTT" in page.locator(".detail").last.inner_text()
        capture=Path("viewer-preview");capture.mkdir(exist_ok=True)
        page.screenshot(path=str(capture/"desktop.png"))
        page.get_by_role("button",name="Mining",exact=True).click();page.locator("#shift").check()
        assert "Mining Shift" in page.locator("#subtitle").inner_text()
        page.locator("#q").fill("Wingman");assert page.locator("#rows tr").count()==1
        page.locator("#all").check();assert page.locator("#rows tr").count()==12
        page.locator("#load").set_input_files(str(old))
        page.wait_for_function("document.querySelector('#source').textContent.includes('Imported')")
        assert "precision curve" in page.locator("#subtitle").inner_text() and "3 / 4" in page.locator("#subtitle").inner_text()
        page.locator("#q").fill("");page.locator("#all").uncheck()
        page.set_viewport_size({"width":390,"height":844})
        page.screenshot(path=str(capture/"mobile.png"),full_page=True)
        assert page.evaluate("document.documentElement.scrollWidth<=window.innerWidth")
        assert not errors, errors
        browser.close()
    print("PASS: mode switching, both PTTs, selector, 12-layer search, legacy import, responsive width; no JS exceptions.")

if __name__=="__main__":main()
