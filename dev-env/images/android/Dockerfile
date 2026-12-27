# 판과 digest 로 고정한다. 올릴 때는 둘을 함께 바꾸고 ../../compose.yaml 의 이미지 태그를 올린다 (images/check 도 같은 줄을 쓴다)
FROM node:24.23.0-trixie-slim@sha256:83079001d4ca6bf276035aa1c7b819b9542fc87a858a4fdc52ccc014bbf92143

# aapt2 는 x86_64 판만 있어서 도커 VM 의 qemu binfmt 로 돌린다. 그래서 amd64 런타임을 둔다
RUN dpkg --add-architecture amd64 \
 && apt-get update \
 && apt-get install -y --no-install-recommends openjdk-21-jdk-headless git unzip curl ca-certificates libc6:amd64 libstdc++6:amd64 zlib1g:amd64 \
 && rm -rf /var/lib/apt/lists/* \
 && git config --system --add safe.directory '*'

ENV ANDROID_HOME=/opt/android-sdk
ENV PATH=$PATH:/opt/android-sdk/cmdline-tools/latest/bin
ARG CMDLINE_TOOLS=17093898
# Google 의 SDK 저장소 목록(repository2-3.xml)에 적힌 이 zip 의 SHA-1
ARG CMDLINE_TOOLS_SHA1=004febf4fc1c08a429c3a8bb9811ce5b48c69652
RUN mkdir -p $ANDROID_HOME/cmdline-tools \
 && curl -fsSL https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS}_latest.zip -o /tmp/tools.zip \
 && echo "${CMDLINE_TOOLS_SHA1}  /tmp/tools.zip" | sha1sum -c - \
 && unzip -q /tmp/tools.zip -d /tmp/tools \
 && mv /tmp/tools/cmdline-tools $ANDROID_HOME/cmdline-tools/latest \
 && rm -rf /tmp/tools /tmp/tools.zip \
 && (yes | sdkmanager --licenses > /dev/null) \
 && sdkmanager --install "platforms;android-37.0" "build-tools;36.0.0" "platform-tools" > /dev/null

ENV CAP_TELEMETRY_DISABLED=1

WORKDIR /app