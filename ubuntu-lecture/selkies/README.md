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
| 유휴 메모리 | 가벼움 | 약 0.5GB 더 씀 |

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

### 맥 로컬 측정 (2026-12-03, M1 · Docker Desktop · 30초 × 2회)

화면 1280x720, 같은 테스트 영상(움직이는 색막대 1280x720 30fps + 소리)을 컨테이너 브라우저에서 재생하고 PC 쪽은 헤드리스 Chrome 1280x720 으로 접속했다. noVNC 는 8090 소리 스트림(mp3 128kbps)도 같이 받았다.

| | CPU 평균 | 메모리 최대 | 송신량 |
|---|---|---|---|
| noVNC | 55~63% | 약 630MB | 17.3 Mbps (30초 63MB) |
| selkies | 43~50% | 600~1,100MB | 3.9 Mbps (30초 14MB) |

- selkies 가 송신량은 약 4분의 1, CPU 는 약간 낮다. 메모리는 같거나 더 쓴다
- 루프백이라 대역폭 제한이 없었다. 좁은 터널에서는 noVNC 가 화면 갱신을 줄여 끊기므로 차이가 더 벌어질 수 있다. 실제 강의(슬라이드 위주)는 테스트 영상보다 움직임이 적어 둘 다 송신량이 줄어든다

## 지킬 것

- 포트는 기본 `127.0.0.1` 에만 연다. 화면·콘솔 모두 인증이 없다
- `../novnc/app` 을 고치면 두 판 모두 다시 빌드한다 (`docker compose up -d --build`)