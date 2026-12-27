# dev-env

여러 프로젝트가 함께 쓰는 개발용 컨테이너 틀이다. 도구가 든 이미지와 기기별 설정은 여기서만 정의하고, 프로젝트의 `compose.yaml` 은 `extends` 로 가져다 쓴다.

## 틀

| 서비스 | 든 것 | 쓰임 |
| --- | --- | --- |
| `node` | node 24 | 개발 서버, 웹 빌드 |
| `check` | node, 크롬, 한글 글꼴, puppeteer-core | 헤드리스 검사, 화면 찍기 |
| `android` | node, JDK 21, 안드로이드 SDK | Capacitor 앱 빌드 |
| `claude` | node, git, ripgrep, python3, Claude Code | 다른 Claude 계정을 에이전트로 돌리기. `sv-git-graph` 의 `git graph agent` 가 이미지를 직접 쓴다 |

## 기기마다 한 번

```sh
cp env/windows.env env/local.env   # 맥은 env/mac-silicon.env
docker compose build
```

`env/local.env` 가 없으면 이 틀을 쓰는 컨테이너는 뜨지 않는다.

## 프로젝트에서 쓰기

`~/git/<프로젝트>/compose.yaml` 에는 그 프로젝트만의 것(명령, 포트, 볼륨)만 적는다.

```yaml
services:
  game:
    extends:
      file: ../docker-composes/dev-env/compose.yaml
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

- 볼륨 이름은 `<프로젝트>_node_modules`, `<프로젝트>_gradle`, `<프로젝트>_venv` 뿐이다. 프로젝트의 `compose.yaml` 이나 컨테이너를 만드는 스크립트에 적어 두고, `docker run -v 이름:/경로` 로 즉석에서 만들지 않는다
- postgres 처럼 스스로 볼륨을 만드는 이미지는 데이터 경로를 바인드로 지정한다. 지정하지 않으면 이름 없는 볼륨이 남는다
- `node_modules` 를 볼륨에 두는 것은 윈도우에서 바인드가 느리기 때문이다 (설치 7배, 읽기 5배). 볼륨을 지워도 `cache/npm` 덕에 인터넷 없이 다시 설치된다
- 파이썬 가상환경도 같다. 바인드에 두면 `import torch` 가 2초에서 33초로 늘어, 시간 제한이 있는 도구는 뜨지 못한다
- 규칙 밖으로 남겨 둔 볼륨은 `sv-platform_claude-state` 하나다. `sv-platform/docker/worktree/compose.windows.yml` 이 윈도우에서 바인드하면 권한·경로 문제가 난다는 이유로 볼륨을 쓰도록 정해 두었다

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

`arcade-defenses` 의 `arcade-defense-mobile:2`, `arcade-defense-check:4` 가 여기 `android`, `check` 와 같은 내용이다. 그 이미지를 쓰는 `arcade-defenses`, `norimadang` 과 `node:22-slim` 을 직접 쓰는 `arcade`, `arcade-kit` 은 아직 예전 방식 그대로다. `rn-shorts` 의 안드로이드 빌드(JDK 17, NDK)는 틀이 없다.