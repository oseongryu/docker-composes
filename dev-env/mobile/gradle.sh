#!/bin/sh
# 사용 (android 컨테이너, 앱 저장소에서): sh /mobile/gradle.sh <앱> <판> apk|aab
# 판을 정본과 견주고 Gradle 로 묶어 out/ 에 둔다. 마지막 줄이 만든 파일이다. 캐시를 여러 앱이 함께 써서 한 번에 하나만 돈다
# 디버그 키를 따로 두지 않은 앱도 늘 같은 키로 서명해, 깔린 시험판 위에 덮어 깔린다
set -e
case $3 in
  apk) task=assembleDebug made=apk/debug/app-debug.apk out=out/$1-$2-debug.apk ;;
  aab) task=bundleRelease made=bundle/release/app-release.aab out=out/$1-$2-unsigned.aab ;;
  *) echo "실패 apk 나 aab 를 준다"; exit 1 ;;
esac
node /mobile/apply.js --check .
mkdir -p out "$HOME/.android"
[ -f "$HOME/.android/debug.keystore" ] || cp /mobile/debug.keystore "$HOME/.android/"
rm -f "$out" "android/app/build/outputs/$made"
(cd android && flock "$HOME/.gradle/app.lock" ./gradlew --no-daemon --console=plain "$task")
cp "android/app/build/outputs/$made" "$out"
echo "$out"