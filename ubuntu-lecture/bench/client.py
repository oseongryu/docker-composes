import os
import sys
import time

from playwright.sync_api import sync_playwright

url, secs, dpr, shot = sys.argv[1], int(sys.argv[2]), float(sys.argv[3]), sys.argv[4]
channel = os.environ.get('BENCH_BROWSER', 'chrome')

with sync_playwright() as p:
    browser = p.chromium.launch(
        channel=None if channel == 'chromium' else channel,
        headless=True,
        args=['--autoplay-policy=no-user-gesture-required'],
    )
    page = browser.new_page(viewport={'width': 1280, 'height': 720}, device_scale_factor=dpr)
    page.goto(url)
    time.sleep(4)
    page.mouse.click(1270, 710)
    time.sleep(secs)
    page.screenshot(path=shot)
    browser.close()