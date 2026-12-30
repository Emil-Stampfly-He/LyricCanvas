# Lyric Canvas

[简体中文](README.zh-CN.md) · macOS 14+ · SwiftUI & AppKit · Chinese interface

Lyric Canvas follows Spotify or Apple Music on your Mac and displays the current line in lettering inspired by the album. Keep the full lyrics open, float a translucent line above your windows, or pin it to the desktop.

![Lyric Canvas showing the built-in silent demo](docs/images/demo.png)

## Download and install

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
