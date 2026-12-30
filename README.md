# Lyric Canvas

[简体中文](README.zh-CN.md) · macOS 14+ · Windows x64 preview · Chinese interface

Lyric Canvas follows Spotify or Apple Music on your Mac and displays the current line in lettering inspired by the album. Keep the full lyrics open, float a translucent line above your windows, or pin it to the desktop.

![Lyric Canvas showing the built-in silent demo](docs/images/demo.png)

## 2.0 preview

[macOS DMG](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/download/v2.0.0-beta.1/LyricCanvas-2.0.0-universal.dmg) · [Windows x64 ZIP](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/download/v2.0.0-beta.1/LyricCanvas-2.0-preview-windows-x64.zip) · [Release notes and checksums](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/tag/v2.0.0-beta.1)

The 1.9 download below is the original Mac release. Use the 2.0 preview or build the current source for the new players and Windows support.

| Source | macOS | Windows x64 |
| --- | --- | --- |
| Spotify and Apple Music | Desktop app automation | Windows media sessions |
| YouTube Music and NetEase Cloud Music web | Chrome extension | Chrome extension |
| NetEase desktop | Experimental Accessibility reader, try the mini player | Requires a media session with a usable timeline |

Select **自动识别** to switch when another player starts and the current one pauses. If two sources play simultaneously the current source stays selected. Manual selection is also available. For the Mac NetEase client, select **网易云音乐 · 客户端** and grant Accessibility access in System Settings → Privacy & Security. If metadata, timing or seeking is unavailable, try the web player. Client integration varies by release.

### Connect Chrome

1. Install the app in its final location. Select **配置 Chrome 扩展** in the Mac source menu or **连接 Chrome** on Windows. This registers the native messaging host for the current user and opens the Browser folder.
2. Visit `chrome://extensions`, enable Developer mode and use Load unpacked to select that folder.
3. Reload the music tab and start playback. Repeat setup after moving the app and reload the extension after updates.

The extension matches only `music.youtube.com` and `music.163.com`. Track metadata, playback state and artwork URLs travel via native messaging. Temporary snapshots use LyricCanvasBrowser under the system temp directory. Artwork can load from the service’s image hosts. Page changes, ads and background throttling may affect timing and controls. No music account credentials are required. Remove the extension to disconnect.

### Windows quick start

Extract the entire portable ZIP and run the top-level `Start.cmd`. Target systems are Windows 10 22H2 or Windows 11 x64. From source, use Python 3.12 x64 with Tk and Python Launcher, then run [Windows/Start.cmd](Windows/Start.cmd). The first source launch installs dependencies online into a per-user environment. See [Windows instructions](Windows/INSTALL.txt).

The Windows preview includes a draggable click-through overlay, scale and opacity controls, local LRC, optional LRCLIB and 41 album presets with font substitutions. The Mac AI tools, external assistant and desktop layer are not included. Live Windows and real music site validation are pending.

Run `python3 Windows/package.py` with Python 3.12+ to download verified runtime dependencies and build the portable ZIP. Tests use `node Tests/browser.cjs`, `python3 Tests/cross_platform.py` and, in a graphical session, `python3 Tests/desktop_preview.py`. On Mac, run `./build.command` first. The Mac window test `./test-windows.command` exports `work/styles.json` to compare with `Windows/styles.json`.

## Download the stable Mac release

[Download Lyric Canvas 1.9 for Mac](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/download/v1.9/LyricCanvas-1.9-universal.dmg) · [SHA-256 checksum](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/download/v1.9/LyricCanvas-1.9-universal.dmg.sha256)

The universal DMG includes Apple silicon and Intel builds for macOS 14 or later. Open it, drag **Lyric Canvas** into Applications, eject the disk image and launch the app from Applications. No Xcode installation is needed.

The app is ad hoc signed and has not been notarized by Apple. If macOS cannot verify the developer, check the download source first. Only if you trust the app, follow [Apple’s guide](https://support.apple.com/en-us/102445) to use **Open Anyway** in System Settings → Privacy & Security.

## Build from source (optional)

Use a Mac with the macOS 26 SDK and Swift compiler from Xcode 26 or matching Command Line Tools. The build script compiles the app and signs it locally. No API key is required for the demo.

```sh
git clone https://github.com/Emil-Stampfly-He/LyricCanvas.git
cd LyricCanvas
./build.command
open "Lyric Canvas.app"
```

Run `./package.command` to generate the universal DMG and checksum in `work/releases/`.

## First steps

1. Press **⌘D** to explore three silent demos with the previous and next buttons.
2. Play a song in the Spotify desktop app or Music on the same Mac. In Lyric Canvas, press **⌘L** for Spotify or **⌘7** for Music. Allow Automation access when prompted. You can revisit it in System Settings → Privacy & Security → Automation.
3. Choose **导入 LRC** to import a timestamped lyrics file, or **开启联网找词** to enable LRCLIB. Imported lyrics take priority. The players supply playback information. Their built-in lyrics are separate, so a song can have lyrics in the player and still lack a synced match here.
4. Click a line to seek. If the words appear late, choose **提前** in the timing menu. Use **延后** if they appear early. Adjustments are saved per song in 0.25-second steps up to ±30 seconds.

## Match the album

Open **⌘5** to compare presets. For an unfamiliar album, the app can examine cover lettering and promotional artwork. Vision runs text recognition locally. On supported Macs with Apple Intelligence available, the on-device model can help select a style. Custom logos may only have an approximate match.

![Album lettering samples](docs/images/lettering.png)

Use **⌘,** to adjust the style or import your own TTF, OTF or TTC font. Changes are remembered per album. Choose **恢复自动** to return to automatic matching.

## Desktop controls

Shortcuts work while Lyric Canvas is active. Closing the window leaves the menu bar controls available.

| Keys | Action |
| --- | --- |
| ⌘1 | Show the main window |
| ⌘2 / ⌘3 | Toggle the click-through overlay or desktop lyrics |
| ⌘4 | Unlock the overlay for dragging or lock it again |
| ⌘6 | Scale the entire overlay, including artwork and labels (30–100%), and adjust opacity (15–100%) |
| Space / ⌘Q | Play or pause / Quit |

## Network and local data

- **Artwork** · Spotify artwork can load from its CDN. Promotional image search is enabled by default. It can send artist and album names to Wikimedia Commons and English Wikipedia, and album titles to Universal Music Canada, Warner Music Canada and Turntable Lab. Turn it off under **字形与来源**.
- **Lyrics** · Online lookup is off by default. When enabled, LRCLIB can receive the track title, artist, album and duration.
- **External assistants** · The optional **AI 助手** workflow prepares a prompt and optional cover for an assistant you choose. A file-based assistant reads `request.txt` and optional `cover.jpg`, then writes `answer.json` in the same task folder. You can also paste a response manually. Review the proposed style before applying it. External assistants may process data in the cloud.
- **Storage** · A development build keeps local data in `Library/` in the project. A standalone copy in Applications uses `~/Library/Application Support/LyricCanvas/`. Local lyrics, settings and caches are excluded from Git.

## Development

After building, run `./test.command` for core checks and `./test-windows.command` in a graphical session for window tests. Optional model checks are in `./test-ai.command` and `./test-windows.command --test-ai`.

Thanks to [lyrics-bar](https://github.com/gabrielxie55/lyrics-bar) for inspiration and [LRCLIB](https://lrclib.net/) for synced lyrics lookup. Third-party font licenses are included in [Resources/Fonts](Resources/Fonts).

## License

Original project code is available under the [MIT License](LICENSE). Bundled third-party fonts retain their [individual licenses](Resources/Fonts).
