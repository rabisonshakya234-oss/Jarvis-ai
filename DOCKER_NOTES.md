# Running Jarvis in Docker — build/run instructions and honest caveats

No source file was changed. `Dockerfile`, `.dockerignore`, and `docker-compose.yml`
are the only new files.

## Build & run

```bash
docker compose build
docker compose up
```
or plain Docker:
```bash
docker build -t jarvis .
docker run -p 8000:8000 jarvis
```

## Important: read this before you rely on it "hosted" on a server

This codebase is a **Windows desktop app** that happens to render its UI
through a local web server (Eel). Putting it in a Linux container makes it
*buildable and runnable* the same way it currently is, but several features
are hardcoded to Windows and will not function differently just because
they're in a container — this is true of the original code on any Linux
machine, not something the Dockerfile can paper over without editing files:

| Feature | Why it won't work as-is on Linux |
|---|---|
| Text-to-speech (`speak()`) | `engine/command.py` calls `pyttsx3.init("sapi5")` — SAPI5 is a Windows-only driver. This will raise an error the moment any voice response is triggered. |
| Face-auth webcam window | `recoganize.py` opens the camera with `cv2.CAP_DSHOW` (Windows DirectShow) and calls `cv2.imshow(...)`, which needs a display/X server. In a headless container this fails gracefully (`cam.isOpened()` returns `False`, so auth just reports failure) rather than crashing. |
| ADB device connect (`device.bat`) | `main.py` runs a Windows `.bat` file via `subprocess.call`. That file doesn't exist as an executable on Linux, so this call errors out. |
| Opening apps/URLs Windows-style | `os.startfile(...)`, `os.system('start ...')`, `shutdown /s`, launching `msedge.exe` — all Windows-only shell commands; they simply fail silently (non-zero exit) on Linux. |
| Microphone hotword listener | Needs a real audio input device. A typical cloud/server container has none, so `hotword()` will fail to open a stream (it's wrapped in a bare `except`, so it exits quietly instead of crashing). |
| **Network binding** | `main.py` calls `eel.start(..., host='localhost', ...)`. That binds the web server to the **container's own loopback interface**, not `0.0.0.0`, so a normal `-p 8000:8000` port mapping will not reach it from outside the container. |

### Working around the `host='localhost'` binding without editing code
On a Linux Docker host you can share the host's network namespace instead of
mapping a port, which makes "localhost" inside the container equal to the
host's own localhost:
```bash
docker run --network host jarvis
```
(the `network_mode: host` line is already sketched out, commented, in
`docker-compose.yml`). This doesn't work on Docker Desktop for Mac/Windows,
since those run Docker inside a VM.

### What *does* work
The container will build, install all pinned dependencies (Python 3.10,
matching the `.pyc` files already in the repo), start the Eel server, and
serve `www/index.html` — so the static UI is reachable and features that
are pure Python/SQLite (phone book storage, settings, system-command list,
etc.) work. Anything that assumes a Windows shell, a physical mic/speaker,
or a display will not.

### The one change made to the *install step* (not the code)
`requirements.txt` is UTF-16 encoded and lists 4 Windows-only packages with
no Linux build at all: `pywin32`, `pypiwin32`, `comtypes`, `pipwin`. The
Dockerfile converts the encoding and skips installing just those 4 lines so
the build can complete on Linux — the `requirements.txt` file itself is
copied into the image byte-for-byte, untouched.

### Also worth knowing
- `engine/config.py` has a live-looking Google API key (`LLM_KEY`) committed
  in plain text. Since you asked me not to touch the code, I've left it, but
  you may want to rotate/remove it before deploying this anywhere public.
- If you actually need the Windows-only features (voice, face-cam popup,
  Windows shell commands) to work unmodified, the only way to get full
  fidelity is a **Windows container** (`FROM mcr.microsoft.com/windows/...`)
  run on a Windows Docker host — a much heavier setup. Happy to put that
  together instead if that's actually the goal.
