#!/bin/bash
# 사용: ./measure.sh [초=60] [컨테이너...=lecture-novnc lecture-selkies]
# 화면을 연 채 같은 강의를 재생하는 동안 컨테이너별 CPU 평균·메모리 최대·송신량을 잰다.
secs=${1:-60}
shift
[ $# -gt 0 ] || set -- lecture-novnc lecture-selkies

tx() { docker exec "$1" cat /sys/class/net/eth0/statistics/tx_bytes 2>/dev/null || echo 0; }

log=$(mktemp)
for n in "$@"; do echo "tx0 $n $(tx "$n")" >> "$log"; done
begin=$SECONDS
while [ $((SECONDS - begin)) -lt "$secs" ]; do
    docker stats --no-stream --format 'cpu {{.Name}} {{.CPUPerc}} {{.MemUsage}}' "$@" >> "$log"
done
elapsed=$((SECONDS - begin))
for n in "$@"; do echo "tx1 $n $(tx "$n")" >> "$log"; done

awk -v secs="$elapsed" '
$1 == "tx0" { t0[$2] = $3; order[++k] = $2 }
$1 == "tx1" { t1[$2] = $3 }
$1 == "cpu" {
    c = $3; sub(/%/, "", c); cs[$2] += c; cn[$2]++
    v = $4 + 0
    if ($4 ~ /GiB/) v *= 1024; else if ($4 ~ /KiB/) v /= 1024; else if ($4 !~ /MiB/) v /= 1048576
    if (v > mx[$2]) mx[$2] = v
}
END {
    printf "측정 %d초\n", secs
    printf "컨테이너\tCPU평균%%\t메모리최대MB\t송신MB\tMbps\n"
    for (i = 1; i <= k; i++) {
        n = order[i]; b = t1[n] - t0[n]
        printf "%s\t%.1f\t%.0f\t%.1f\t%.2f\n", n, (cn[n] ? cs[n] / cn[n] : 0), mx[n], b / 1048576, b * 8 / secs / 1000000
    }
}' "$log"
rm -f "$log"