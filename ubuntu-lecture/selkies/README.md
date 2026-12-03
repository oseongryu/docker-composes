# lecture-selkies

`../novnc` (lecture-novnc) 와 같은 일(원격훈련 강의 수강 → 녹음 → 전사·요약 노트)을 하되, 화면을 noVNC 대신 **selkies** 로 보내는 변형이다.

- 원래 noVNC 판은 그대로 있다. 포트·컨테이너 이름·데이터 폴더가 달라 **따로 또는 함께** 띄울 수 있다 ([원래대로 쓰기](#원래대로-novnc-쓰기))
- 노트 앱(`app/`)·한글 입력 설정·인증서는 `../novnc` 것을 빌드 때 그대로 가져다 쓴다. 고칠 때는 `../novnc` 에서 고치고 두 이미지를 다시 빌드한다

| 주소 | 용도 |
|---|---|
| `http://localhost:6180/` | 화면 + **소리** (selkies). 처음 한 번 화면을 클릭해야 소리가 난다 (브라우저 정책) |
| `http://localhost:8190/` | 녹음 시작/종료 · 노트 목록 · 다시 처리 |

## noVNC 판과 다른 점

| | noVNC (`../novnc`) | selkies (여기) |
|---|---|---|
| 화면 전송 | 바뀐 영역을 그림 조각으로 | 영상(H.264 등)으로 압축 |
| 강의 영상 | 끊기고 대역폭 큼 | 부드럽고 대역폭 적음 |
| 소리 | 안 보냄 → 8090 콘솔이 mp3 따로 송출 (화면보다 0.5~2.7초 늦음) | 화면과 한 스트림 |
| 화면 크기 | `data/resolution` 파일로 바꿈 | 접속한 브라우저 창 크기에 자동으로 맞춤 |
| 기반 | `python:3.12-slim` + Xvfb·fluxbox·x11vnc | `linuxserver/baseimage-selkies:debiantrixie` (X11 모드, openbox) |
| 사용자·홈 | `lecture` · `/home/lecture` | `abc` · `/config` |
| 유휴 메모리 (맥 측정) | 약 390MB | 약 460~490MB |

- 콘솔의 `듣기 시작` 은 쓰지 않는다. selkies 화면이 이미 소리를 내므로 켜면 두 번 들린다. 녹음은 듣기와 무관하게 컨테이너 안에서 바로 받는다 (`AUDIO_SOURCE=output.monitor`)
- 콘솔의 `/screen` 페이지는 noVNC 전용이라 여기서는 쓰지 않는다. 화면은 6180 탭에서 본다
- `RESOLUTION`·`AUDIO_MODE`·`VNC_PORT` 설정은 없다

## 열기

### 리눅스 서버에서 (처음 한 번)

```bash
cd ~/git/docker-composes && git pull
cd ubuntu-lecture/selkies
echo 'COURSE_DIR=../novnc/courses' > .env   # noVNC 판에 복사해 둔 과정 엑셀을 같이 쓴다
docker compose up -d --build
```

엑셀이 없어도 뜬다. 그때는 연번 대신 제목을 직접 넣는다.

### 접속할 PC 에서 터널

```bash
ssh -L 6180:localhost:6180 -L 8190:localhost:8190 <사용자>@<서버주소>
```

noVNC 판도 같이 쓰면 `-L 6080:localhost:6080 -L 8090:localhost:8090` 을 함께 붙인다.

### 맥에서 바로 써 볼 때

```bash
cd ~/git/docker-composes/ubuntu-lecture/selkies && docker compose up -d --build
```

맥은 arm64 라 브라우저가 Chromium 이다 (amd64 는 Google Chrome).

## 원래대로 (noVNC) 쓰기

두 판은 서로 아무것도 공유하지 않는다 (이미지·컨테이너·데이터 폴더·포트가 다 다름).

```bash
# selkies → noVNC 로 돌아가기
cd ~/git/docker-composes/ubuntu-lecture/selkies && docker compose down
cd ../novnc && docker compose up -d

# 둘 다 띄우기 (서버 CPU·메모리는 그만큼 더 쓴다)
cd ~/git/docker-composes/ubuntu-lecture/novnc && docker compose up -d
cd ../selkies && docker compose up -d
```

- 강의 사이트 로그인·claude 로그인·노트는 판마다 따로다 (`../novnc/data` 와 `./data`)
- `docker compose down` 은 데이터 폴더를 지우지 않는다. 다시 `up` 하면 로그인·노트가 그대로다

## 설정

`.env` 로 바꿀 수 있는 값:

| 변수 | 기본값 | 설명 |
|---|---|---|
| `BIND` | `127.0.0.1` | 포트 바인딩 주소. 화면·콘솔 모두 인증이 없으므로 그대로 두고 터널로 접속 |
| `SCREEN_PORT` | `6180` | 화면(selkies) 포트 |
| `CONSOLE_PORT` | `8190` | 녹음·노트 콘솔 포트 |
| `NAME` | `lecture-selkies` | 컨테이너 이름 |
| `DATA_DIR` | `./data` | `/config` (녹음·노트·브라우저 프로필·claude 로그인) |
| `COURSE_DIR` | `../../../../references/study` | 과정 리스트 엑셀이 있는 폴더 |
| `WHISPER_MODEL` | `medium` | 전사 모델 (`small`·`medium`·`large-v3`) |
| `PUID`·`PGID` | `1000` | 데이터 폴더 파일 소유자 |
| `SELKIES_USE_CSS_SCALING` | `true` | `true` 면 Retina 같은 고배율 화면에서도 창의 논리 크기(예 1280x720)로 송출하고 늘려 보인다. `false` 면 배율만큼 키워(예 2560x1440) 송출 |
| `SELKIES_FRAMERATE` | `30` | 송출 프레임 수 처음 값 |
| `SELKIES_VIDEO_CRF` | `30` | 움직이는 동안의 화질 처음 값 (낮을수록 선명, 송신량 증가). 멈춘 화면은 따로 CRF 18 로 다시 그린다 |
| `SELKIES_AUDIO_BITRATE` | `96000` | 소리 비트레이트 (Opus) |

기본 포트 6180·8190 은 noVNC 판 기본(6080·8090)과 그 [하나 더 띄우기](../novnc/README.md#하나-더-띄우기) 예시(6081·8091)를 비켜 둔 값이다.

## 처음 한 번: claude 로그인

```bash
docker exec -it -u abc -e HOME=/config lecture-selkies claude
```

`/login` 으로 나온 URL 을 PC 브라우저에서 열어 인증하고, 받은 코드를 붙여 넣는다. 로그인 정보는 `data/.claude` 에 남는다.

## 한글 입력

noVNC 판과 같다. 컨테이너 안 fcitx5 (`fcitx5-hangul`, 두벌식)로 조합하고, 접속한 PC 쪽 입력기는 영문 상태로 둔다.

- 한/영 전환: `한/영` 키, `Shift+Space`, 오른쪽 `Alt`
- 설정은 `../novnc/fcitx5/` (이미지의 `/etc/xdg/fcitx5`). 사용자 설정은 `/tmp/lecture-fcitx5` 에 두어 항상 이미지 설정으로 시작한다
- 브라우저의 `--password-store=basic` 은 빼지 않는다 (noVNC 판 README 의 같은 항목 참고)

## 브라우저·터미널

- 브라우저는 창을 모두 닫아도 2초 뒤 다시 뜬다 (`/usr/local/bin/lecture-autostart`)
- 바탕화면 우클릭 → `Browser`·`Terminal`
- 자막 수집이 쓰는 원격 디버깅 포트(9222)는 noVNC 판과 같이 컨테이너 안 127.0.0.1 에만 열린다

## 자동화 (pyautogui)

noVNC 판과 같은 패키지(`/opt/venv`, Python 3.12)와 xdotool·scrot·xclip 이 들어 있다. 화면은 X11 `:1` 이다.

- 스크립트는 `data/` 아래(예: `data/scripts/`)에 두고 화면 안 터미널에서 돌린다. 홈은 `/config`
- selkies 기본값은 Wayland 지만 이 이미지는 `PIXELFLUX_WAYLAND=false` 로 X11 을 쓴다. Wayland 로 바꾸면 pyautogui·xdotool 이 동작하지 않는다

## 두 판 비교 (서버에서)

두 판을 함께 띄우고, PC 에서 두 화면 탭(6080·6180)을 각각 열어 같은 강의를 같은 크기 창으로 재생하는 동안 잰다. 한 번에 한 판만 재생하고, 재생하는 판의 탭만 연다.

```bash
cd ~/git/docker-composes/ubuntu-lecture/selkies
./compare.sh 60 lecture-novnc      # noVNC 탭에서 재생 중일 때 (8090 콘솔의 듣기도 켠 상태)
./compare.sh 60 lecture-selkies    # selkies 탭에서 재생 중일 때
```

- 출력: 컨테이너별 CPU 평균, 메모리 최대, 송신량(MB, Mbps). 송신량이 곧 터널로 PC 에 가는 양이다
- 체감 항목은 직접 본다: 영상 끊김, 소리와 화면 어긋남, 조작 반응

## 화면 송출 설정

selkies 기본값(60fps · CRF 25 · 배율만큼 키운 해상도)을 강의 수강에 맞게 낮췄다 (`docker-compose.yml`). 게임패드·인쇄 기능도 끈다 (인쇄용 cupsd 가 뜨지 않는다).

- 화면 왼쪽 사이드바에서 접속한 브라우저마다 바꿀 수 있다. 글자가 흐리게 보이면 사이드바의 HiDPI 를 켠다 (그 브라우저에 기억된다). 대신 Retina 에서는 CPU·송신량이 2~3배가 된다
- 서버 쪽 기본값을 바꾸려면 `.env` 에 위 설정 표의 변수를 넣고 `docker compose up -d`

### 맥 로컬 측정 (2026-12-03, M1 · Docker Desktop 4코어 · 각 30초)

컨테이너 화면 1280x720, PC 쪽은 헤드리스 Chrome 1280x720 창으로 접속했다. CPU 는 컨테이너 전체(브라우저 영상 재생 포함, 400% 만점). noVNC 는 8090 소리 스트림(mp3 128kbps)을 같이 받았다. 루프백이라 대역폭 제한은 없다.

강의형 영상 (슬라이드가 10초마다 바뀌고 오른쪽 아래 320x240 만 계속 움직임 + 소리):

| | PC 배율 | CPU 평균 | 송신량 |
|---|---|---|---|
| noVNC | 2배 | 60% | 3.9 Mbps |
| selkies 기본값 (2560x1440 · 60fps · CRF 25) | 2배 | 82% | 2.6 Mbps |
| selkies 이 설정 (1280x720 · 30fps · CRF 30) | 2배 | 47% | 1.1 Mbps |

전체가 움직이는 테스트 영상 (색막대 1280x720 30fps + 소리, 최악 조건):

| | PC 배율 | CPU 평균 | 송신량 |
|---|---|---|---|
| noVNC | 1배 | 55~63% | 17.3 Mbps |
| selkies 기본값 | 1배 | 43~54% | 3.9 Mbps |
| selkies 기본값 | 2배 | 105% | 10.3 Mbps |
| selkies 이 설정 | 1배 | 49% | 3.1 Mbps |
| selkies 이 설정 | 2배 | 45% | 3.1 Mbps |

- 이 설정이면 PC 배율과 상관없이 같은 부하다. 기본값은 Retina 맥에서 접속하면 noVNC 보다 CPU 를 더 쓴다
- CRF 30 에서도 멈춘 글자는 CRF 25 와 구분되지 않았다 (멈추면 CRF 18 로 다시 그림)
- 재생 중 메모리는 두 판 모두 450~700MB 안팎이다
- 적용하지 않은 것: 컨테이너 브라우저 `--disable-gpu` (CPU 45% → 58% 로 오히려 늘어남)

## 지킬 것

- 포트는 기본 `127.0.0.1` 에만 연다. 화면·콘솔 모두 인증이 없다
- `../novnc/app` 을 고치면 두 판 모두 다시 빌드한다 (`docker compose up -d --build`)