# dev-env

여러 프로젝트가 함께 쓰는 개발용 컨테이너 틀이다. 도구가 든 이미지와 기기별 설정은 여기서만 정의하고, 프로젝트의 `compose.yaml` 은 `extends` 로 가져다 쓴다.

## 틀

| 서비스 | 든 것 | 쓰임 |
| --- | --- | --- |
| `node` | node 24 | 개발 서버, 웹 빌드 |
| `check` | node, 크롬, 한글 글꼴, puppeteer-core | 헤드리스 검사, 화면 찍기 |
| `android` | node, JDK 21, 안드로이드 SDK | 웹 게임의 안드로이드 앱 빌드 ("모바일 앱" 절) |
| `claude` | node, git, ripgrep, python3, Claude Code | 다른 Claude 계정을 에이전트로 돌리기. `sv-git-graph` 의 `git graph agent` 가 이미지를 직접 쓴다 |

## 기기마다 한 번

```sh
cp env/windows.env env/local.env   # 맥은 env/mac-silicon.env
docker compose build
docker volume create dev-env_gradle
```

`env/local.env` 가 없으면 이 틀을 쓰는 컨테이너는 뜨지 않는다.

## 프로젝트에서 쓰기

이 저장소는 svt 가 받는 `~/.svt/apps/docker-composes` 에 둔다. `extends` 의 `file` 에는 `~` 를 쓸 수 없어 상대 경로로 적는다.

`~/git/<프로젝트>/compose.yaml` 에는 그 프로젝트만의 것(명령, 포트, 볼륨)만 적는다.

```yaml
services:
  game:
    extends:
      file: ../../.svt/apps/docker-composes/dev-env/compose.yaml
      service: node
    command: sh -c "npm install && npm run dev"
    ports:
      - "5173:5173"
    volumes:
      - .:/app
      - node_modules:/app/node_modules

volumes:
  node_modules:
```

프로젝트에 `Dockerfile` 을 새로 두지 않는다. 도구가 더 필요하면 여기 `images/` 에 더하거나 틀을 하나 늘린다.

## 쓰고 내리기

틀은 필요할 때만 띄우고 끝나면 내린다. 재시작 정책이 없어서 재부팅 뒤에 스스로 다시 뜨지 않는다. 늘 떠 있어야 하는 서비스는 이 틀로 만들지 않는다.

| 일 | 띄우기 | 끝난 뒤 |
| --- | --- | --- |
| 빌드, 검사처럼 한 번 돌리는 일 | `docker compose run --rm <서비스> <명령>` | 컨테이너가 스스로 지워진다 |
| 개발 서버 | `docker compose up -d` | `docker compose down` |

`run` 에는 `--rm` 을 꼭 붙인다. 빼면 멈춘 컨테이너가 남고 `docker compose down` 으로도 지워지지 않는다.

## 데이터와 캐시

지켜야 하는 것은 호스트 폴더를 바인드로 물린다. 도커를 내리거나 초기화해도 남고, 탐색기에서 직접 보고 옮기고 지울 수 있어야 한다. 볼륨에는 지워도 다시 만들어지는 것만 둔다.

| 무엇 | 두는 곳 |
| --- | --- |
| 소스, 결과물, DB 파일, 로그인 상태, 받은 모델 | 호스트 폴더 (바인드) |
| npm 내려받기 캐시 | `cache/npm` (바인드). 틀에 들어 있어 모든 프로젝트가 함께 쓴다 |
| `node_modules`, gradle 캐시, 파이썬 가상환경 | 볼륨 |

- 볼륨 이름은 `<프로젝트>_node_modules`, `<프로젝트>_venv` 와 앱들이 함께 쓰는 `dev-env_gradle` 뿐이다. 프로젝트의 `compose.yaml` 이나 컨테이너를 만드는 스크립트에 적어 두고, `docker run -v 이름:/경로` 로 즉석에서 만들지 않는다
- postgres 처럼 스스로 볼륨을 만드는 이미지는 데이터 경로를 바인드로 지정한다. 지정하지 않으면 이름 없는 볼륨이 남는다
- `node_modules` 를 볼륨에 두는 것은 윈도우에서 바인드가 느리기 때문이다 (설치 7배, 읽기 5배). 볼륨을 지워도 `cache/npm` 덕에 인터넷 없이 다시 설치된다
- 파이썬 가상환경도 같다. 바인드에 두면 `import torch` 가 2초에서 33초로 늘어, 시간 제한이 있는 도구는 뜨지 못한다

## 모바일 앱

웹 게임 넷(`arcade-defenses`, `arcade-kitchen`, `arcade-camera`, `dice-summoners`)은 같은 Gradle·AGP·SDK 로, 같은 명령으로 만든다. 앱 저장소에서 부른다.

```sh
sh ~/.svt/apps/docker-composes/dev-env/mobile/app.sh apk   # 시험용 → C:\app\<앱>-<판>-debug.apk
sh ~/.svt/apps/docker-composes/dev-env/mobile/app.sh aab   # 스토어용 → C:\app\<앱>-<판>.aab (키가 없으면 -unsigned.aab)
```

| 파일 (`mobile/`) | 하는 일 |
| --- | --- |
| `versions.json` | 판의 정본: Gradle, AGP, min·compile·target SDK, AndroidX, Capacitor |
| `apply.js` | 정본을 앱마다 되박는다. `--check` 는 다른 값을 짚고 앱별 판 표를 찍는다. `rn-shorts` 의 `toolchain/apply.js` 와 같은 방식이다 |
| `gradle.sh` | 컨테이너 안에서 판을 견준 뒤 Gradle 로 묶는다. 판이 정본과 다르면 멈춘다 |
| `app.sh` | 호스트에서 빌드, 서명, 보관 폴더로 복사까지 한다 |
| `wrapper/`, `debug.keystore` | 앱들이 같이 쓰는 gradlew 와 시험용 서명 키 |

- 앱마다 다른 것은 `android/build.sh`(웹 자산 준비)와 `android/app/` 뿐이다. 판은 저장소 안의 파일에 적혀 있어서 GitHub Actions 나 Android Studio 는 이 폴더 없이도 빌드한다
- **판 올리기**: `versions.json` 을 고치고 `node mobile/apply.js` → Capacitor 를 바꿨으면 앱마다 `npm install` → 앱마다 `app.sh apk`. SDK 를 올리면 `images/android/Dockerfile` 도 함께 고친다(`--check` 가 견준다). Gradle 을 올리면 `gradleSha256` 도 공식 값으로 바꾼다. `arcade-defenses` 는 의존성 해시도 다시 등록한다(그쪽 `CLAUDE.PJT.md` 4절)
- **앱 더하기**: `arcade-kitchen` 의 `android/` 와 `compose.yaml` 을 본으로 삼고 `versions.json` 의 `apps` 에 더한다
- **서명**: 업로드 키는 사용자가 만들어 `~/keys/upload.jks` 에 둔다(별칭 `upload`, 앱마다 다르게 하려면 `<앱>.jks`). 비밀번호는 같은 이름의 `.pass` 파일에서 읽고, 없으면 묻는다. 서명은 빌드가 끝난 뒤 네트워크 없는 컨테이너에서 하므로 npm·Gradle 이 받은 코드가 키를 보지 못한다
- **보관 폴더**: 윈도우 `C:\app`, 맥 `/app/apk`. `RELEASE_ARCHIVE_DIR` 로 바꾼다(`rn-shorts` 와 같다). 컨테이너에는 붙이지 않는다
- **Gradle 캐시**: 볼륨 하나(`dev-env_gradle`, 1.3GB)를 함께 쓴다. 두 앱을 동시에 빌드하면 뒤의 것이 기다린다
- **대상 SDK 는 36 이상이어야 스토어에 올라간다** (구글 플레이, 2026-08-31 부터)

`rn-shorts` 는 여기 넣지 않는다. React Native 가 쓸 Gradle·AGP 를 정하기 때문이다. 지금의 0.83 은 AGP 8.12 이고, AGP 9 는 0.87 부터다(0.87·0.88 은 AGP 9.2.1, Gradle 9.4.1). 판은 `rn-shorts/toolchain/versions.json` 이 정본이고, `apply.js --check` 의 표에 나란히 보인다. 0.87 이상으로 올릴 때 합칠 수 있는지 다시 본다.

## 환경 설정

| 파일 | 내용 |
| --- | --- |
| `env/common.env` | 모든 기기에 같은 값 |
| `env/<기기>.env` | 기기마다 다른 값. 새 기기는 파일을 하나 더한다 |
| `env/local.env` | 이 기기가 쓰는 값. 위 파일 하나를 복사해 만든다 (git 제외) |

뒤에 적힌 것이 이긴다: `common.env` → `local.env` → 프로젝트 `compose.yaml` 의 `environment`.

## 이미지 고치기

`images/` 의 `Dockerfile` 을 고치면 `compose.yaml` 의 이미지 태그 숫자를 올리고 `docker compose build` 를 돌린다. 태그가 그대로면 다른 기기와 프로젝트가 옛 이미지를 계속 쓴다.

`images/claude` 의 Claude Code 판은 이 PC 에 깔린 것과 맞춘다. 올리면 `sv-git-graph` 의 `config.json` 에 `agentImage` 로 새 태그를 적거나 그쪽 기본값을 바꾼다.

## 정리

```sh
sh clean.sh
```

2주 넘게 쓰지 않았고 어떤 이미지에도 속하지 않는 빌드 캐시만 지운다. 이미지, 볼륨, 컨테이너는 건드리지 않는다. 끝에 위 규칙에서 벗어난 볼륨을 보여 준다. 윈도우에서는 지워도 C 드라이브의 가상 디스크 파일이 줄지 않는다. 줄이려면 Rancher Desktop 을 끄고 디스크를 압축해야 한다.

## 아직 옮기지 않은 것

`node:22-slim` 을 직접 쓰는 `arcade`, `arcade-kit`, `norimadang`(게임 서버)은 아직 예전 방식 그대로다. `rn-shorts` 의 안드로이드 빌드(JDK 17, NDK)는 틀이 없다.