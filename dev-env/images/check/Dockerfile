# images/android 와 같은 node 이미지
FROM node:24.23.0-trixie-slim@sha256:83079001d4ca6bf276035aa1c7b819b9542fc87a858a4fdc52ccc014bbf92143

RUN apt-get update \
 && apt-get install -y --no-install-recommends chromium fonts-noto-cjk \
 && rm -rf /var/lib/apt/lists/*

# /app/checks 의 스크립트가 위로 올라가며 찾도록 / 에 둔다. 판은 image/ 의 잠금 파일대로 깔고, 설치 스크립트는 돌리지 않는다
COPY image/package.json image/package-lock.json /opt/check/
RUN cd /opt/check \
 && npm ci --ignore-scripts --no-fund --no-audit > /dev/null \
 && ln -s /opt/check/node_modules /node_modules

WORKDIR /app