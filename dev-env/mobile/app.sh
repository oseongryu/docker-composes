#!/bin/sh
# 사용 (호스트의 앱 저장소에서): sh ~/.svt/apps/docker-composes/dev-env/mobile/app.sh [apk|aab]
# apk 는 시험용, aab 는 스토어용이다. 만든 파일을 보관 폴더(윈도우 C:\app, 맥 /app/apk, RELEASE_ARCHIVE_DIR 로 바꾼다)에 복사한다
# aab 는 KEYS_DIR(기본 ~/keys)에 <앱>.jks 나 upload.jks 가 있으면 서명한다. 비밀번호는 같은 이름의 .pass 에서 읽고, 없으면 묻는다
set -e
here=$(cd "$(dirname "$0")" && pwd)
kind=${1:-apk}
case $(uname -s) in
  MINGW*|MSYS*) store=${RELEASE_ARCHIVE_DIR:-/c/app}; native() { cygpath -m "$1"; } ;;
  *) store=${RELEASE_ARCHIVE_DIR:-/app/apk}; native() { printf '%s' "$1"; } ;;
esac
image=$(sed -n 's/.*image: *\(dev-env-android:[0-9]*\).*/\1/p' "$here/../compose.yaml")

sign() {
  keys=${KEYS_DIR:-$HOME/keys}
  key=$1
  [ -f "$keys/$key.jks" ] || key=upload
  [ -f "$keys/$key.jks" ] || { echo "서명 없음 $keys 에 키가 없다. 스토어에는 올릴 수 없다"; return 0; }
  signed=${file%-unsigned.aab}.aab
  rm -f "$signed"
  if [ -f "$keys/$key.pass" ]; then set -- -storepass:file "/keys/$key.pass"; tty=; else set --; tty=-it; fi
  tool $tty -v "$(native "$keys"):/keys:ro" "$image" jarsigner -keystore "/keys/$key.jks" "$@" -signedjar "/$signed" "/$file" "${KEY_ALIAS:-upload}"
  tool "$image" jarsigner -verify "/$signed" | grep '^jar verified' > /dev/null || { echo "실패 서명 $signed"; exit 1; }
  file=$signed
}
tool() { MSYS_NO_PATHCONV=1 docker run --rm --network none -v "$(native "$PWD/out"):/out" "$@"; }

[ -f android/build.sh ] || { echo "실패 android/build.sh 없음. 앱 저장소에서 부른다"; exit 1; }
mkdir -p out
docker volume create dev-env_gradle > /dev/null
docker compose run --rm -T android sh android/build.sh "$kind" | tee out/app.log
file=$(tail -n 1 out/app.log)
case $file in out/*) ;; *) echo "실패 빌드 (out/app.log)"; exit 1 ;; esac
[ "$kind" != aab ] || sign "$(basename "$file" | sed 's/-[0-9].*//')"
[ -d "$store" ] || { echo "건너뜀 $store 없음 $file"; exit 0; }
name=$(basename "$file")
cp "$file" "$store/$name"
cmp -s "$file" "$store/$name" || { echo "실패 다름 $store/$name"; exit 1; }
echo "$store/$name"