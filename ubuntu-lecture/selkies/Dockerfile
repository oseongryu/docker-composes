FROM lscr.io/linuxserver/baseimage-selkies:debiantrixie

ENV TITLE=lecture
ENV PIXELFLUX_WAYLAND=false
ENV TZ=Asia/Seoul
ENV PYTHONUNBUFFERED=1
ENV AUDIO_SOURCE=output.monitor

RUN apt-get update && apt-get install -y --no-install-recommends \
        curl ca-certificates gnupg libnss3-tools locales \
        ffmpeg fonts-noto-cjk fonts-noto-color-emoji fonts-dejavu \
        fcitx5 fcitx5-hangul fcitx5-frontend-gtk3 \
        xterm xdotool scrot x11-utils gnome-screenshot xclip \
    && sed -i 's/^# *\(ko_KR.UTF-8\)/\1/' /etc/locale.gen \
    && locale-gen \
    && rm -rf /var/lib/apt/lists/*

COPY novnc/certs/ /usr/local/share/ca-certificates/extra/
RUN update-ca-certificates
ENV SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
ENV REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
ENV NODE_EXTRA_CA_CERTS=/etc/ssl/certs/ca-certificates.crt

RUN if [ "$(dpkg --print-architecture)" = "amd64" ]; then \
        curl -fsSL -o /tmp/chrome.deb https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
        && apt-get update && apt-get install -y --no-install-recommends /tmp/chrome.deb \
        && ln -s /usr/bin/google-chrome /usr/local/bin/browser && rm /tmp/chrome.deb; \
    else \
        apt-get update && apt-get install -y --no-install-recommends chromium \
        && ln -s /usr/bin/chromium /usr/local/bin/browser; \
    fi \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://deb.nodesource.com/setup_20.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/* \
    && npm install -g @anthropic-ai/claude-code

COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv
ENV UV_PYTHON_INSTALL_DIR=/opt/python
RUN uv venv --python 3.12 --seed --system-site-packages /opt/venv \
    && uv pip install --python /opt/venv/bin/python --no-cache \
        faster-whisper==1.2.1 av==17.0.0 openpyxl==3.1.5 requests==2.32.3 websockets==14.1 \
        pyautogui==0.9.54 pyscreeze==1.0.1 pillow==10.0.1 opencv-python-headless==4.13.0.92 pyperclip==1.11.0 \
    && chmod -R a+rX /opt/python /opt/venv
COPY novnc/sitecustomize.py /opt/venv/lib/python3.12/site-packages/sitecustomize.py

COPY novnc/shell.sh /etc/profile.d/lecture.sh
COPY novnc/fcitx5/ /etc/xdg/fcitx5/
COPY novnc/app /app
COPY selkies/root/ /
RUN chmod +x /usr/local/bin/lecture-autostart /usr/local/bin/lecture-browser \
        /etc/s6-overlay/s6-rc.d/init-lecture/run /etc/s6-overlay/s6-rc.d/svc-notes/run \
    && chmod 644 /etc/profile.d/lecture.sh \
    && echo '. /etc/profile.d/lecture.sh' >> /etc/bash.bashrc \
    && printf '%s\n' '*faceName: DejaVu Sans Mono' '*faceNameDoublesize: Noto Sans Mono CJK KR' '*faceSize: 11' '*inputMethod: fcitx' >> /etc/X11/app-defaults/XTerm

ENV LANG=ko_KR.UTF-8
ENV LANGUAGE=ko_KR:en
ENV LC_ALL=ko_KR.UTF-8

EXPOSE 3000 8090