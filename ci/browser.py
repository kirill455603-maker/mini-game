"""WebGL and touch smoke in a phone-sized Chromium viewport."""
from playwright.sync_api import sync_playwright

with sync_playwright() as pw:
    browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader"])
    page = browser.new_page(viewport={"width": 393, "height": 852},
                            device_scale_factor=3, has_touch=True, is_mobile=True)
    messages = []
    def on_message(m):
        messages.append(m.text)
        print(m.text[:300])
    page.on("console", on_message)
    with page.expect_console_message(predicate=lambda m: "Potok ready" in m.text, timeout=60000):
        page.goto("http://127.0.0.1:8123/")
    page.wait_for_timeout(1500)
    page.screenshot(path="phone.png")
    session = page.context.new_cdp_session(page)
    def swipe(a, b):
        for j in range(9):
            x,y = (a[k]+(b[k]-a[k])*j/8 for k in (0,1))
            p = {"x": x*393/720, "y": 426+(y-640)*393/720}
            session.send("Input.dispatchTouchEvent",
                         {"type": "touchMove" if j else "touchStart", "touchPoints":[p]})
            page.wait_for_timeout(50)
        session.send("Input.dispatchTouchEvent", {"type":"touchEnd", "touchPoints":[]})
        page.wait_for_timeout(400)
    with page.expect_console_message(predicate=lambda m: "Potok complete 1" in m.text, timeout=60000):
        swipe((164,406),(536,628))
        swipe((536,628),(182,872))
    assert not any("SCRIPT ERROR" in line for line in messages)
    browser.close()
