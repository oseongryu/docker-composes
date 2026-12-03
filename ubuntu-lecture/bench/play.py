# 컨테이너 안 /opt/venv/bin/python 으로 돈다. 브라우저 원격 디버깅(127.0.0.1:9222)에 붙는다.
#   play.py open <url>   새 탭에서 반복·소리 켜고 재생 → 탭 id 출력
#   play.py state <id>   {"paused", "t", "dropped"} 출력
#   play.py close <id>
import asyncio
import json
import sys
import time

import requests
import websockets

CDP = 'http://127.0.0.1:9222'
PLAY = '(async () => { const v = document.querySelector("video"); if (!v || v.readyState < 2) return null; v.loop = true; v.muted = false; await v.play(); return !v.paused; })()'
STATE = '(() => { const v = document.querySelector("video"); return {paused: v.paused, t: Math.round(v.currentTime), dropped: v.getVideoPlaybackQuality().droppedVideoFrames}; })()'


async def evaluate(ws_url, expr):
    async with websockets.connect(ws_url, max_size=None) as ws:
        await ws.send(json.dumps({'id': 1, 'method': 'Runtime.evaluate', 'params': {
            'expression': expr, 'userGesture': True, 'awaitPromise': True, 'returnByValue': True}}))
        while True:
            msg = json.loads(await ws.recv())
            if msg.get('id') == 1:
                return msg.get('result', {}).get('result', {}).get('value')


def target(tab_id):
    return next(t for t in requests.get(f'{CDP}/json').json() if t['id'] == tab_id)


def main():
    cmd, arg = sys.argv[1], sys.argv[2]
    if cmd == 'open':
        tab = requests.put(f'{CDP}/json/new?{arg}').json()
        requests.get(f"{CDP}/json/activate/{tab['id']}")
        for _ in range(40):
            if asyncio.run(evaluate(tab['webSocketDebuggerUrl'], PLAY)):
                print(tab['id'])
                return
            time.sleep(0.5)
        sys.exit('재생실패')
    if cmd == 'state':
        print(json.dumps(asyncio.run(evaluate(target(arg)['webSocketDebuggerUrl'], STATE))))
    elif cmd == 'close':
        requests.get(f'{CDP}/json/close/{arg}')


main()