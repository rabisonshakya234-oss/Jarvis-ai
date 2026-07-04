# Running Jarvis in Docker

This packages the app **exactly as provided** — no `.py`, `.js`, `.html`, or
`.db` file was modified. The only new files added are Docker plumbing:

- `Dockerfile`
- `docker-entrypoint.sh`
- `docker-compose.yml`
- `.dockerignore`
- this file

## Build & run

```bash
docker compose up --build
```

or without compose:

```bash
docker build -t jarvis .
docker run -p 8000:8000 jarvis
```

The Eel/Bottle web UI (`www/index.html`) will be reachable at
`http://localhost:8000`.

## Two build-time adjustments that were unavoidable

The original `requirements.txt` cannot be installed on Linux as-is, for
reasons unrelated to your app code:

1. **Encoding** — the file is saved as UTF-16 (a Windows/Notepad artifact).
   pip can't parse it directly. The Dockerfile converts a copy to UTF-8
   *at build time*; your original `requirements.txt` in the repo is
   untouched.
2. **Three Windows-only packages** — `pywin32`, `pypiwin32`, and `comtypes`
   have no Linux build at all (they wrap the Windows COM/WinAPI). Installing
   them on Linux isn't possible, so they're excluded from the Linux install
   list. Nothing else in requirements.txt was changed or re-pinned.

I also switched the base image in the (previously empty) Dockerfile stub
from Python 3.8 to **Python 3.10** — the app's own bundled `__pycache__`
files are compiled for cpython-310, and `google-generativeai==0.8.4` (pinned
in requirements.txt) requires Python ≥3.9, so 3.8 cannot install this
project's dependencies regardless of Docker.

## Why this app fights being containerized

Jarvis is written as a **Windows desktop assistant**, not a web service, and
several parts of the code call Windows-only APIs directly and unconditionally:

| Feature | What it calls | Effect in a Linux container |
|---|---|---|
| Text-to-speech (`engine/command.py`) | `pyttsx3.init("sapi5")` (Windows SAPI5) | Will raise an error every time `speak()` is called — there is no SAPI5 on Linux |
| App/browser launch (`main.py`) | `os.system('start msedge.exe ...')`, `os.startfile(...)` | Silently no-ops or errors; these are Windows shell verbs |
| Face auth camera (`engine/auth/recoganize.py`) | `cv2.VideoCapture(0, cv2.CAP_DSHOW)` | DirectShow backend doesn't exist on Linux; code already checks `isOpened()` and fails gracefully, returning "auth failed" instead of crashing |
| Wake-word mic listener (`engine/features.py`) | `pyaudio` mic stream | Needs a real microphone device passed into the container; none is attached by default |
| Voice commands (`engine/command.py`) | `speech_recognition.Microphone()` | Same — needs a real mic device |
| Android control (`device.bat`, `engine/helper.py`) | `adb` | `adb` binary is installed in the image, but there's no physical Android device to connect to |
| Shutdown/restart (`engine/features.py`) | `shutdown /s`, `shutdown /r` | These are Windows commands; they will simply fail on Linux |
| `playAssistantSound()` in `main.py` | `playsound()` on startup, unconditionally | Needs a working audio sink or the app crashes before the web server even starts |

**None of this can be fixed without changing the source code** — you asked
for the code to stay exactly as it is, so I didn't touch it. Instead, the
entrypoint script (`docker-entrypoint.sh`) starts two background shims purely
so the process doesn't crash on launch:

- **`Xvfb`** (virtual display) — `pyautogui` is imported at the top of two
  modules and requires a reachable X display just to *import* on Linux.
- **`pulseaudio` with a null sink** — so the unconditional `playsound()` call
  in `main.py` has somewhere to write audio instead of throwing on startup.

With these shims the container **will start and serve the web UI**, and
typed/clickable commands that don't depend on Windows APIs should work. Voice
input, spoken output, face-authentication, and Windows/Android automation
features are inherent to this codebase being a Windows desktop app — hosting
it in Docker doesn't change what APIs it calls.

## If you want mic/camera to reach the container

On a **Linux Docker host** you can uncomment the `devices:` block in
`docker-compose.yml` to pass `/dev/snd` and `/dev/video0` through. This is
not possible on Docker Desktop for Mac/Windows (no native device passthrough),
and even with the devices attached, the TTS (`sapi5`) and DirectShow calls
above will still fail since those specific APIs only exist on Windows.

## Note on the exposed API key

`engine/config.py` contains a hardcoded `LLM_KEY`. It hasn't been touched or
removed per your instructions, but since this is now going into a
containerized/hosted environment, you may want to rotate that key and load it
from an environment variable instead before this goes anywhere public.
