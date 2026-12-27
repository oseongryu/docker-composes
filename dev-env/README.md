# dev-env

여러 프로젝트가 함께 쓰는 개발용 컨테이너 틀이다. 도구가 든 이미지와 기기별 설정은 여기서만 정의하고, 프로젝트의 `compose.yaml` 은 `extends` 로 가져다 쓴다.

## 틀

| 서비스 | 든 것 | 쓰임 |
| --- | --- | --- |
| `node` | node 24 | 개발 서버, 웹 빌드 |
| `check` | node, 크롬, 한글 글꼴, puppeteer-core | 헤드리스 검사, 화면 찍기 |
| `android` | node, JDK 21, 안드로이드 SDK | Capacitor 앱 빌드 |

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

## 환경 설정

| 파일 | 내용 |
| --- | --- |
| `env/common.env` | 모든 기기에 같은 값 |
| `env/<기기>.env` | 기기마다 다른 값. 새 기기는 파일을 하나 더한다 |
| `env/local.env` | 이 기기가 쓰는 값. 위 파일 하나를 복사해 만든다 (git 제외) |

뒤에 적힌 것이 이긴다: `common.env` → `local.env` → 프로젝트 `compose.yaml` 의 `environment`.

## 이미지 고치기

`images/` 의 `Dockerfile` 을 고치면 `compose.yaml` 의 이미지 태그 숫자를 올리고 `docker compose build` 를 돌린다. 태그가 그대로면 다른 기기와 프로젝트가 옛 이미지를 계속 쓴다.

## 정리

```sh
sh clean.sh
```

2주 넘게 쓰지 않았고 어떤 이미지에도 속하지 않는 빌드 캐시만 지운다. 이미지, 볼륨, 컨테이너는 건드리지 않는다. 윈도우에서는 지워도 C 드라이브의 가상 디스크 파일이 줄지 않는다. 줄이려면 Rancher Desktop 을 끄고 디스크를 압축해야 한다.

## 아직 옮기지 않은 것

`arcade-defenses` 의 `arcade-defense-mobile:2`, `arcade-defense-check:4` 가 여기 `android`, `check` 와 같은 내용이다. 그 이미지를 쓰는 `arcade-defenses`, `arcade-camera`, `norimadang` 과 `node:22-slim` 을 직접 쓰는 `arcade`, `arcade-kit` 은 아직 예전 방식 그대로다. `rn-shorts` 의 안드로이드 빌드(JDK 17, NDK)는 틀이 없다.