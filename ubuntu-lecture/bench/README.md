# lecture 화면 송출 비교 (noVNC · selkies)

`../novnc` 와 `../selkies` 가 같은 강의 화면을 보낼 때의 CPU·메모리·송신량을 같은 조건으로 재고, 머신별 결과를 `results/` 에 남겨 비교한다.

| 파일 | 하는 일 |
|---|---|
| `run.sh` | 한 번에 전부: 측정 전용 인스턴스 기동 → 테스트 영상 생성 → 재생·접속·측정 → `results/<시각>_<라벨>.md` → 정리 |
| `measure.sh` | 컨테이너 CPU 평균·메모리 최대·송신량(eth0) 측정만. 손으로 잴 때 쓴다 |
| `clips.sh` | 컨테이너 안 `/tmp/bench` 에 테스트 영상 둘 생성 (`motion`·`lecture`) |
| `play.py` | 컨테이너 브라우저(원격 디버깅 9222)에서 새 탭으로 영상 재생·상태·닫기 |
| `client.py` | PC 쪽 접속을 대신하는 헤드리스 브라우저 (Playwright) |
| `results/` | 측정 결과. 머신·날짜별 파일 |

## run.sh

```bash
cd ~/git/docker-composes/ubuntu-lecture/bench
./run.sh mac-m1                       # 라벨 (기본: 호스트 이름)
SECS=60 DPRS="1" ./run.sh server      # 서버는 PC 가 보통 배율 1 이면
VARIANTS=selkies CLIPS=lecture ./run.sh try
```

| 변수 | 기본값 | 설명 |
|---|---|---|
| `SECS` | `30` | 한 조합 측정 시간 |
| `DPRS` | `1 2` | PC 화면 배율 (2 = Retina 맥) |
| `CLIPS` | `lecture motion` | `lecture` 슬라이드형, `motion` 전체가 움직이는 최악 조건 |
| `VARIANTS` | `novnc selkies` | 잴 판 |
| `BENCH_BROWSER` | `chrome` | PC 쪽 헤드리스 브라우저. `chromium` 은 H.264 를 못 풀어 selkies 가 AV1 로 바꿔 보낸다 → Chrome 결과와 비교 불가 |
| `KEEP` | `0` | `1` 이면 측정 인스턴스·임시 폴더를 남긴다 |

- 실제로 쓰는 인스턴스(`lecture-novnc`·`lecture-selkies`)와 데이터는 건드리지 않는다. `lecture-bench-novnc`(16080·18090)·`lecture-bench-selkies`(16180·18190) 를 임시 데이터로 띄웠다 지운다. 이미지는 `docker compose up --build` 로 현재 코드에 맞춘다
- 결과의 selkies 설정 줄은 `../selkies/.env` 가 있으면 그 값이다
- 같은 머신에서 강의를 보는 중이면 CPU 를 나눠 써 값이 흔들린다. 쉬는 때 돌린다
- 필요한 것: docker compose, python3, Playwright (`pip install playwright && python3 -m playwright install chrome`, 리눅스는 `--with-deps` 와 sudo 필요)

## 손으로 잴 때 (터널 경유 실사용)

`run.sh` 는 서버 안 루프백이라 터널 대역폭 영향은 없다. 실제 PC·터널에서 보려면 두 판을 띄우고 PC 브라우저로 같은 강의를 재생하는 동안 잰다.

```bash
./measure.sh 60 lecture-novnc      # noVNC 탭에서 재생 중 (8090 콘솔의 듣기도 켠 상태)
./measure.sh 60 lecture-selkies    # selkies 탭에서 재생 중
```

끊김·소리 어긋남·조작 반응은 직접 본다.

## 결과 비교

`results/` 의 파일은 같은 표 형식이다. 머신끼리 같은 행(판·영상·배율)을 맞대어 본다. CPU 는 코어당 100% 라 코어 수가 다른 머신끼리는 그 비율로 본다.

## 요약 (mac-m1, `run.sh` 2회, 배율 1·2 합침)

| | lecture CPU | lecture 송신 | motion CPU | motion 송신 | 재생 중 메모리 | 유휴 메모리 |
|---|---|---|---|---|---|---|
| noVNC | 39~46% | 4.0~4.9 Mbps | 63~76% | 16~19 Mbps | 490~560MB | 344~384MB |
| selkies | 38~45% | 1.2 Mbps | 43~48% | 3.5 Mbps | 560~620MB | 383~414MB |

- 송신량은 selkies 가 강의형에서 약 4분의 1, 전체 움직임에서 약 5분의 1. 회차마다 거의 같다
- CPU 는 강의형에서 비슷하고 전체 움직임에서 selkies 가 낮다. 같은 조건도 회차마다 ±10%p 흔들린다
- 메모리는 selkies 가 40~80MB 더 쓴다
- selkies 는 배율 2 로 붙어도 1280x720 으로 보낸다 (`SELKIES_USE_CSS_SCALING=true`)

## 작업 기록

### 1. 검토 (2026-12-03)

- noVNC 는 바뀐 영역을 그림 조각으로 보내고 소리를 못 보낸다. 그래서 8090 콘솔이 mp3 를 따로 보내며 화면보다 0.5~2.7초 늦다
- 강의 수강은 한 사람 · 영상 · 소리 · 원격 터널이라 영상 압축 송출(selkies)이 맞는 조건이다. 단 다중 세션·정적 화면 위주인 다른 용도(sv-platform)는 noVNC 가 낫다
- 위험: linuxserver selkies 기본은 Wayland → pyautogui·xdotool 불가. `PIXELFLUX_WAYLAND=false` 로 X11 을 쓴다

### 2. selkies 판 추가

- `../selkies`: baseimage-selkies(debiantrixie) X11·openbox, 노트 앱·한글 입력·인증서는 `../novnc` 것을 빌드 때 가져다 씀. 포트 6180·8190, 데이터 `/config`
- 원래 noVNC 판은 그대로 쓸 수 있다. 공용 변경은 `novnc/app/server.py` 의 녹음 입력을 `AUDIO_SOURCE` 로 바꿀 수 있게 한 것뿐(기본 `lecture.monitor`)
- 확인: 녹음 입력, pyautogui·xdotool·scrot·한글 클립보드, fcitx5 한글 입력, 원래 판 동작

### 3. 성능 개선

| 후보 | 판정 | 근거 (`results/20261203_mac-m1_수동측정.md`) |
|---|---|---|
| HiDPI 끄기 (`SELKIES_USE_CSS_SCALING=true`) | 적용 | 배율 2 접속 시 2560x1440 송출 → CPU 105%·10.3Mbps. 끄면 1280x720 |
| 30fps (`SELKIES_FRAMERATE=30`) | 적용 | 배율 1 CPU 54→46% |
| CRF 30 (`SELKIES_VIDEO_CRF=30`) | 적용 | 4.9→3.05Mbps, CPU 같음, 멈춘 글자 차이 없음 |
| 소리 96k, 게임패드·인쇄 끄기 | 적용 | 영향 작음. 인쇄 프로세스(cupsd) 안 뜸 |
| 브라우저 `--disable-gpu` | 기각 | CPU 45→58% |
| 압축 방식 변경 (VP9·AV1) | 보류 | GPU 없는 서버에서는 H.264 가 가장 가벼움 |
| 전사 beam 낮추기, noVNC 화질 인자 | 보류 | 원래 판 동작 변경·품질 절충 |

수동 1회(강의형·배율 2): noVNC 60%·3.9Mbps, selkies 기본값 82%·2.6Mbps, 개선 후 47%·1.1Mbps. 개선 후 자동 측정은 위 요약.

### 4. 남은 일

- 서버(amd64, Google Chrome)에서 `./run.sh <서버라벨>` → 맥 결과와 비교
- PC·터널 실사용에서 `measure.sh` 와 체감 확인 후 주로 쓸 판 결정