# 사용: client.py <주소> <측정시작초> <측정초> <배율> <캡처.png> <fps파일>
# 접속 후 측정 구간 동안 화면이 다시 그려진 횟수(CDP screencast 프레임)로 PC 쪽 화면 갱신 fps 를 잰다.
import asyncio
import os
import sys
import time

from playwright.async_api import async_playwright

url, warm, secs, dpr, shot, out = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4]), sys.argv[5], sys.argv[6]
channel = os.environ.get('BENCH_BROWSER', 'chrome')


async def main():
    async with async_playwright() as p:
        browser = await p.chromium.launch(
            channel=None if channel == 'chromium' else channel,
            headless=True,
            args=['--autoplay-policy=no-user-gesture-required'],
        )
        page = await browser.new_page(viewport={'width': 1280, 'height': 720}, device_scale_factor=dpr)
        t0 = time.monotonic()
        await page.goto(url)
        await asyncio.sleep(4)
        await page.mouse.click(1270, 710)

        cdp = await page.context.new_cdp_session(page)
        frames = 0

        def on_frame(e):
            nonlocal frames
            frames += 1
            asyncio.ensure_future(cdp.send('Page.screencastFrameAck', {'sessionId': e['sessionId']}))

        cdp.on('Page.screencastFrame', on_frame)
        await asyncio.sleep(max(0.0, warm - (time.monotonic() - t0)))
        await cdp.send('Page.startScreencast', {'format': 'jpeg', 'quality': 10, 'maxWidth': 320, 'maxHeight': 180})
        start = time.monotonic()
        await asyncio.sleep(secs)
        await cdp.send('Page.stopScreencast')
        with open(out, 'w') as f:
            f.write(f'{frames / (time.monotonic() - start):.1f}')
        await page.screenshot(path=shot)
        await browser.close()


asyncio.run(main())