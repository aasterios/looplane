# Looplane

Looplane is a music app for your own library. A small server on your Windows PC
finds songs (YouTube, SoundCloud, Spotify links, podcasts) and saves the audio to
your PC. The Android and Windows apps sync with it and play everything offline,
without ads.

Everything stays on your own devices: there is no account, no cloud and no
central Looplane server. Each person runs their own server.

## Download

Get the latest version from [Releases](https://github.com/aasterios/looplane/releases):

- **Android**: `Looplane-x.y.z.apk`. Open it to install.
- **Windows**: `Looplane-Windows-x.y.z.zip`. Unzip it anywhere and run `Looplane.exe`.
- **Server**: `Looplane-Server-x.y.z.zip`. Unzip it and open `START-HERE.html`,
  which walks you through the setup step by step.

## Inspect before you download

Every release is built from the code in this repository. The tag of a release
(for example `v1.5.1`) points to the exact code that release was built from.

### What the server setup changes on your PC

`setup.ps1` (in `server-setup/` here, next to `START-HERE.html`; at the top of the server ZIP) only does the following:

- creates a Python virtual environment in `Looplane-Server\server\venv` and
  installs the libraries listed in `server/requirements.txt`;
- creates the folder `Desktop\music`, where your tracks, covers, settings
  (`config.json`, including your private access token) and logs are kept;
- makes the server start when you sign in to Windows: a scheduled task called
  "Looplane Server", or, if Windows refuses that, a shortcut in your own Startup
  folder (`server/install_autostart.ps1`);
- starts the server, which listens on port 5000 (`port` in `config.json`).

To undo it, run `powershell -ExecutionPolicy Bypass -File server\install_autostart.ps1 -Remove`
and delete the `Looplane-Server` folder (and `Desktop\music` if you no longer want your music).

### What the apps and the server connect to

- The apps talk to your own server: the address and token you pair with
  (QR code or typed in), or, on the PC that runs the server, `127.0.0.1`.
  The only other thing they load is cover pictures in search results, straight
  from the site the result comes from (YouTube, SoundCloud, Spotify). Wiki links
  open in your browser.
- The server contacts the music sources you search or paste links from:
  YouTube, SoundCloud, Spotify (track pages, for the title and artist only) and the
  iTunes search API (podcasts). It also reads the fan wikis of a few Roblox tower
  games for the optional tower-game feature.
- There is no analytics, telemetry or advertising code.

## Build it yourself

You need [Flutter](https://docs.flutter.dev/get-started/install) (stable),
Python 3.11 or newer and [FFmpeg](https://ffmpeg.org/).

```powershell
# Server
cd server
python -m venv venv
venv\Scripts\python -m pip install -r requirements.txt
venv\Scripts\python main.py

# App
cd app
flutter pub get
flutter run -d windows          # or: flutter build apk --release
```

Tests: `venv\Scripts\python -m pytest` in `server/`, and `flutter test` in `app/`.

## Repository layout

| Folder | Contents |
|---|---|
| `server/` | Python home server (Flask + waitress): SQLite library, downloads, search and the sync API. |
| `app/` | Flutter app for Android and Windows. |
| `app/third_party/` | Modified copies of two audio packages for Windows. |

Some code comments are in Polish.

## Licence

The code is under the [MIT License](LICENSE). The game artwork in
`app/assets/games/` and `app/assets/realms/` belongs to its creators and is
**not** covered by it. Fonts and third-party code keep their own licences.
See [LICENSE](LICENSE) for details.

Looplane is meant for your own personal library. Respect the terms of the
services you use and the rights of the artists.
