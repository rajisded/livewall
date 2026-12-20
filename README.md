<div align="center">

# LiveWall

[![npm version](https://img.shields.io/npm/v/@rajisded/livewall?color=cb3837)](https://www.npmjs.com/package/@rajisded/livewall)

**A live wallpaper that moves with your Mac’s audio.**

macOS 14+ &nbsp; · &nbsp; Swift 6 &nbsp; · &nbsp; Metal &nbsp; · &nbsp; [MIT License](LICENSE)

[Get started](#get-started) &nbsp; · &nbsp; [Visualizers](#visualizers) &nbsp; · &nbsp; [Controls](#controls) &nbsp; · &nbsp; [Troubleshooting](#troubleshooting)

</div>

![Fluid Waveform — a glowing blue ribbon across a dark desktop](docs/images/fluidWaveform.jpg)

LiveWall runs in the menu bar. Play a song in Music, start a Spotify playlist, or watch a video in your browser. The visualizer fades in behind your desktop icons and fades out when playback stops.

## Get started

### Install with [npm](https://www.npmjs.com/package/@rajisded/livewall)

On macOS 14 or later with Node.js 20+, run the following command. No Xcode is needed.

```sh
npx @rajisded/livewall@latest install
```

Open **LiveWall** from your home folder’s **Applications** directory and follow the welcome screens. [Installation and update guide](docs/npm.md#install-after-publication)

> [!IMPORTANT]
> Version 1.0.0 is ad hoc signed and has no Apple notarization. If macOS blocks the app, you can build it locally with Xcode.

### Build from source

You’ll need **macOS Sonoma 14 or later** and **Xcode 16 or later** to build from source.

```bash
git clone https://github.com/rajisded/livewall.git
cd livewall
open LiveWall.xcodeproj
```

1. In Xcode, select **LiveWall** and **My Mac**, then press **⌘R**. If Xcode requests a signing team, choose one under **Signing & Capabilities**.
2. Follow the welcome screens. Click **Grant Access**, allow **Screen Recording** in System Settings, then return to LiveWall and click **Get Started**.
3. Play audio and click the **waveform icon** in the menu bar to choose a visualizer.

> [!NOTE]
> LiveWall uses ScreenCaptureKit to analyze system audio. It doesn’t use your microphone. Turning off the wallpaper stops audio capture and media polling.

## Visualizers

The banner shows **Fluid Waveform**. All five previews use LiveWall’s Metal shaders with simulated audio.

| Circular Bars | Particle Field |
| :---: | :---: |
| ![Cyan bars radiating from a central ring](docs/images/circularBars.jpg) | ![A field of softly glowing blue particles](docs/images/particleField.jpg) |
| **Glowing Orbs** | **Flowing Gradients** |
| ![Violet and blue halos on a dark background](docs/images/glowingOrbs.jpg) | ![Lavender and gold color fields in light mode](docs/images/flowingGradients.jpg) |

## Controls

<p align="center">
  <img src="docs/images/menu.png" width="336" alt="LiveWall menu in dark mode showing the wallpaper switch, visualizer picker and sensitivity slider">
</p>

- **Menu bar** — Toggle the wallpaper, switch modes, or adjust sensitivity from 0.3× to 2.5×.
- **Settings → Visual** — Match colors to album artwork or audio, choose a light or dark background, and tune glow, particle density, and fade duration. Choose **30 FPS** for lighter rendering, **60 FPS** by default, or **120 FPS** on supported displays.
- **Settings → General** — Launch at login, show the wallpaper on one or all displays, and check capture status.

## Troubleshooting

<details>
<summary><strong>The wallpaper doesn’t appear</strong></summary>

Check that LiveWall is switched on and audio is playing. Open **Settings → Permissions** to check Screen Recording access. If you just granted access, relaunch LiveWall. If the menu shows **Retry Audio Capture**, click it.

</details>

<details>
<summary><strong>Track details or album colors are missing</strong></summary>

Metadata depends on the player and macOS version. LiveWall uses the private MediaRemote framework and player notifications. When artwork is unavailable, it derives colors from the audio spectrum.

</details>

<details>
<summary><strong>Xcode can’t find the Metal compiler</strong></summary>

Run `xcodebuild -downloadComponent MetalToolchain` in Terminal, then build again.

</details>

<details>
<summary><strong>Developer checks</strong></summary>

From the repository root, run `bash Tests/check.sh` for stereo audio and FFT tests. Run `bash Tests/check.sh --graphics` in a logged-in desktop session to also test the UI, media polling, all five Metal modes, and window teardown. The graphics checks briefly open windows.

</details>
