#!/bin/bash
# 컨테이너 안에서 /tmp/bench 에 테스트 영상 둘을 만든다 (1280x720 30fps 60초 + 소리)
#   motion.webm   화면 전체가 움직이는 색막대 (최악 조건)
#   lecture.webm  흰 슬라이드가 10초마다 바뀌고 오른쪽 아래 320x240 만 계속 움직임
set -e
F=/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc
mkdir -p /tmp/bench
cd /tmp/bench
enc=(-c:v libvpx-vp9 -deadline realtime -cpu-used 8 -c:a libopus -t 60)

ffmpeg -hide_banner -loglevel error -y \
  -f lavfi -i "testsrc2=size=1280x720:rate=30,format=yuv420p" \
  -f lavfi -i "sine=frequency=330:sample_rate=48000" \
  "${enc[@]}" -b:v 3M motion.webm

ffmpeg -hide_banner -loglevel error -y \
  -f lavfi -i "color=c=white:s=1280x720:r=30:d=60" \
  -f lavfi -i "testsrc2=s=320x240:r=30:d=60" \
  -f lavfi -i "sine=frequency=220:sample_rate=48000:d=60" \
  -filter_complex "[0]drawtext=fontfile=$F:text='Slide %{eif\:floor(t/10)+1\:d}':fontsize=64:x=80:y=60:fontcolor=black,drawtext=fontfile=$F:text='원격훈련 강의 화면 전송 비교용 본문':fontsize=40:x=80:y=200:fontcolor=0x222222,drawtext=fontfile=$F:text='- 항목 %{eif\:floor(t/10)*3+1\:d}  슬라이드는 10초마다 바뀐다':fontsize=32:x=100:y=300:fontcolor=0x444444,drawtext=fontfile=$F:text='- 오른쪽 아래만 계속 움직인다 (강사 화면)':fontsize=32:x=100:y=360:fontcolor=0x444444[bg];[bg][1]overlay=x=W-w-40:y=H-h-40[v]" \
  -map "[v]" -map 2 "${enc[@]}" -b:v 1M lecture.webm

chmod a+r /tmp/bench/*.webm
echo 영상생성