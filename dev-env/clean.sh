# clean.sh : 쌓이기만 하는 빌드 캐시를 지우고, 사용량과 규칙 밖 볼륨을 보여 준다
# 지우는 것은 2주 넘게 쓰지 않았고 어떤 이미지에도 속하지 않는 캐시뿐이다. 이미지, 볼륨, 컨테이너는 건드리지 않는다
# 규칙 밖 볼륨 = 이름이 <프로젝트>_node_modules, <프로젝트>_gradle, <프로젝트>_venv 가 아닌 것
docker buildx prune -f --filter until=336h --filter 'private=""' | tail -1
docker system df
echo "규칙 밖 볼륨:"
docker volume ls --format '{{.Name}}' | grep -vE '_(node_modules|gradle|venv)$' || echo "없음"