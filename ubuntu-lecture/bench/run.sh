#!/bin/bash
# 사용: ./run.sh [라벨=호스트이름]
#   SECS=30  DPRS="1 2"  CLIPS="lecture motion"  VARIANTS="novnc selkies"  BENCH_BROWSER=chrome|chromium  KEEP=1(측정 인스턴스 남김)
# 측정 전용 인스턴스(lecture-bench-*)를 임시 데이터로 띄워 재고 지운다. 결과는 results/<시각>_<라벨>.md
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
label=${1:-$(hostname -s)}
SECS=${SECS:-30}
DPRS=${DPRS:-"1 2"}
CLIPS=${CLIPS:-"lecture motion"}
VARIANTS=${VARIANTS:-"novnc selkies"}
export BENCH_BROWSER=${BENCH_BROWSER:-chrome}

python3 -c "import playwright.sync_api" 2>/dev/null || {
    echo "playwright 없음: pip install playwright && python3 -m playwright install $BENCH_BROWSER" >&2
    exit 1
}

work=$(mktemp -d)
mkdir -p "$work/courses" "$here/results"
out="$here/results/$(date +%Y%m%d_%H%M)_${label}.md"

user_of() { [ "$1" = novnc ] && echo lecture || echo abc; }
screen_of() { [ "$1" = novnc ] && echo "http://127.0.0.1:16080/vnc.html?autoconnect=1&resize=scale" || echo "http://127.0.0.1:16180/"; }

compose() {
    local v=$1
    shift
    if [ "$v" = novnc ]; then
        NAME=lecture-bench-novnc DATA_DIR=$work/novnc COURSE_DIR=$work/courses BIND=127.0.0.1 \
            VNC_PORT=16080 CONSOLE_PORT=18090 RESOLUTION=1280x720x24 \
            docker compose -f "$root/novnc/docker-compose.yml" -p lecture-bench-novnc "$@"
    else
        NAME=lecture-bench-selkies DATA_DIR=$work/selkies COURSE_DIR=$work/courses BIND=127.0.0.1 \
            SCREEN_PORT=16180 CONSOLE_PORT=18190 \
            docker compose -f "$root/selkies/docker-compose.yml" -p lecture-bench-selkies "$@"
    fi
}

cleanup() {
    [ "${KEEP:-0}" = 1 ] && { echo "남김 $work"; return; }
    for v in $VARIANTS; do compose "$v" down >/dev/null 2>&1; done
    rm -rf "$work" 2>/dev/null || docker run --rm --entrypoint sh -v "$work:/w" oseongryu/lecture-selkies:latest -c 'rm -rf /w/*'
    rm -rf "$work" 2>/dev/null
}
trap cleanup EXIT

ready() {
    local ctr=$1 url=$2
    for _ in $(seq 1 120); do
        curl -sf -o /dev/null "$url" && docker exec "$ctr" curl -sf -o /dev/null http://127.0.0.1:9222/json/version && return 0
        sleep 1
    done
    echo "기동실패 $ctr" >&2
    return 1
}

echo 기동
for v in $VARIANTS; do compose "$v" up -d --build >/dev/null 2>&1 || { echo "기동실패 $v" >&2; exit 1; }; done
for v in $VARIANTS; do ready "lecture-bench-$v" "$(screen_of "$v")" || exit 1; done

echo 영상
first=""
for v in $VARIANTS; do
    ctr=lecture-bench-$v
    if [ -z "$first" ]; then
        docker cp "$here/clips.sh" "$ctr:/tmp/clips.sh" >/dev/null
        docker exec -u "$(user_of "$v")" "$ctr" bash /tmp/clips.sh >/dev/null || exit 1
        docker cp "$ctr:/tmp/bench" "$work/clips" >/dev/null
        first=$v
    else
        docker cp "$work/clips/." "$ctr:/tmp/bench" >/dev/null
    fi
    docker cp "$here/play.py" "$ctr:/tmp/bench/play.py" >/dev/null
done

sleep 20
idle=""
for v in $VARIANTS; do
    idle+=$(docker stats --no-stream --format "| $v | {{.CPUPerc}} | {{.MemUsage}} |" "lecture-bench-$v")$'\n'
done

one() {
    local v=$1 clip=$2 dpr=$3 ctr=lecture-bench-$1 u
    u=$(user_of "$v")
    echo "측정 $v $clip x$dpr"
    python3 "$here/client.py" "$(screen_of "$v")" $((SECS + 14)) "$dpr" "$work/shot-$v-$clip-$dpr.png" &
    local cpid=$!
    sleep 6
    local tab
    tab=$(docker exec -u "$u" "$ctr" /opt/venv/bin/python /tmp/bench/play.py open "file:///tmp/bench/$clip.webm")
    [ "$v" = novnc ] && curl -s -o /dev/null --max-time $((SECS + 6)) http://127.0.0.1:18090/stream.mp3 &
    sleep 3
    local row st res
    row=$("$here/measure.sh" "$SECS" "$ctr" | grep "^$ctr" | cut -f2-)
    st=$(docker exec -u "$u" "$ctr" /opt/venv/bin/python /tmp/bench/play.py state "$tab" 2>/dev/null)
    docker exec -u "$u" "$ctr" /opt/venv/bin/python /tmp/bench/play.py close "$tab" >/dev/null 2>&1
    wait "$cpid"
    if [ "$v" = selkies ]; then
        local log applied size
        log=$(docker logs --since $((SECS + 40))s "$ctr" 2>&1)
        applied=$(echo "$log" | grep -oE "applied for '[a-z]+': [0-9]+x[0-9]+, [a-z0-9-]+ crf [0-9]+, [0-9]+ fps" | tail -1)
        size=$(echo "$log" | grep -oE "applied for '[a-z]+': [0-9]+x[0-9]+|resolution: [0-9]+x[0-9]+" | tail -1 | grep -oE "[0-9]+x[0-9]+")
        res=$(echo "$applied" | awk -v size="$size" '{gsub(",", ""); print size, $8 "fps", $5, "crf" $7}')
    else
        res="1280x720 고정"
    fi
    local dropped
    dropped=$(echo "$st" | grep -oE '"dropped": [0-9]+' | grep -oE "[0-9]+")
    echo "| $v | $clip | $dpr | $(echo "$row" | tr '\t' '|' | sed 's/|/ | /g') | ${dropped:--} | $res |" >> "$work/rows"
}

for v in $VARIANTS; do for clip in $CLIPS; do for dpr in $DPRS; do one "$v" "$clip" "$dpr"; done; done; done

{
    echo "# lecture 화면 송출 비교 — $label"
    echo
    echo "- 일시: $(date '+%Y-%m-%d %H:%M')"
    echo "- 머신: $(uname -sm), 도커 $(docker info --format '{{.NCPU}}코어 {{.MemTotal}}' | awk '{printf "%s %.1fGB", $1, $2/1073741824}')"
    echo "- 측정: 각 ${SECS}초, 컨테이너 화면 1280x720, PC 쪽 헤드리스 $BENCH_BROWSER 1280x720 (배율 = devicePixelRatio)"
    echo "- noVNC 는 소리 스트림(mp3 128kbps)을 같이 받는다. CPU 는 컨테이너 전체(영상 재생 포함), 코어당 100%"
    echo "- selkies 설정: $(docker exec lecture-bench-selkies env 2>/dev/null | grep -E '^SELKIES_(USE_CSS_SCALING|FRAMERATE|VIDEO_CRF|AUDIO_BITRATE)=' | sort | tr '\n' ' ')"
    echo "- 영상: lecture = 슬라이드 10초 전환 + 오른쪽 아래 320x240 움직임, motion = 화면 전체 색막대"
    echo
    echo "| 판 | 영상 | 배율 | CPU평균% | 메모리최대MB | 송신MB | Mbps | 재생누락프레임 | 송출 |"
    echo "|---|---|---|---|---|---|---|---|---|"
    cat "$work/rows"
    echo
    echo "유휴 (접속 없음, 기동 후)"
    echo
    echo "| 판 | CPU | 메모리 |"
    echo "|---|---|---|"
    printf '%s' "${idle%$'\n'}"
} > "$out"
echo "결과 $out"
cat "$out"