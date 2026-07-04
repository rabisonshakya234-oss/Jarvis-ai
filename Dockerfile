# ============================================================================
# Jarvis - Dockerfile
#
# IMPORTANT: This packages the application EXACTLY as provided - no Python,
# HTML, JS, or other source files were modified. See DOCKER_README.md for a
# full explanation of what will and will not work when this Windows-desktop
# assistant is run inside a Linux container.
# ============================================================================

FROM python:3.10-slim-bookworm

# Python 3.10 is used because the app's own compiled __pycache__/*.pyc files
# are cpython-310, and a pinned dependency (google-generativeai==0.8.4)
# requires Python >=3.9 anyway - Python 3.8 (named in the original blank
# Dockerfile stub) cannot satisfy the pinned requirements.txt at all.
ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    DISPLAY=:99

WORKDIR /app

# ----------------------------------------------------------------------------
# System dependencies
#   - build-essential/cmake: compile C-extension python packages
#   - libgl1/libglib2.0-0/libsm6/libxext6/libxrender1: opencv runtime libs
#   - portaudio19-dev: required to build/run PyAudio (mic input)
#   - ffmpeg: audio decoding used by several audio libs
#   - xvfb + python3-xlib: pyautogui imports Xlib on Linux and needs a
#     display server just to be *imported* (the code imports pyautogui at
#     module load time), so a virtual framebuffer display is started.
#   - pulseaudio + alsa-utils: give `playsound` a working (dummy) audio sink
#     so the unconditional playAssistantSound() call in main.py does not
#     crash the app on startup inside a container with no real sound card.
#   - android-tools-adb: so `adb` (used by device.bat / helper.py) exists on
#     PATH, even though there is no real Android device attached to the host.
# ----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    pkg-config \
    git \
    curl \
    wget \
    libgl1 \
    libglib2.0-0 \
    libsm6 \
    libxext6 \
    libxrender1 \
    portaudio19-dev \
    libasound2 \
    libasound2-plugins \
    ffmpeg \
    xvfb \
    x11-utils \
    python3-xlib \
    pulseaudio \
    alsa-utils \
    android-tools-adb \
    && rm -rf /var/lib/apt/lists/*

# ----------------------------------------------------------------------------
# Python dependencies
#
# requirements.txt ships from the Windows dev machine as UTF-16 text, which
# pip cannot parse directly, so it is converted to UTF-8 here at BUILD TIME
# (the original requirements.txt file in the repo is left untouched).
#
# A handful of pinned packages are Windows-only and have no Linux wheel at
# all (pywin32, pypiwin32, comtypes) - pip install would fail immediately if
# we tried to install them on Linux, so they are excluded from the Linux
# install list. Every other package is installed exactly as pinned.
# ----------------------------------------------------------------------------
COPY requirements.txt /app/requirements.txt

RUN iconv -f UTF-16LE -t UTF-8 /app/requirements.txt | tr -d '\r' > /app/requirements_utf8.txt \
    && grep -viE '^(pywin32|pypiwin32|comtypes)==' /app/requirements_utf8.txt > /app/requirements_linux.txt \
    && pip install --no-cache-dir --upgrade pip setuptools wheel \
    && pip install --no-cache-dir -r /app/requirements_linux.txt

# ----------------------------------------------------------------------------
# Application code - copied in verbatim, nothing edited
# ----------------------------------------------------------------------------
COPY . /app

# Entrypoint script that brings up Xvfb + a dummy pulseaudio sink before
# handing control to the unmodified application entrypoint.
COPY docker-entrypoint.sh /docker-entrypoint.sh
RUN chmod +x /docker-entrypoint.sh

# Eel/bottle serves the UI on this port (see main.py's eel.start(...))
EXPOSE 8000

ENTRYPOINT ["/docker-entrypoint.sh"]
CMD ["python", "run.py"]
