<div align="center">

# LiveWall

[![npm version](https://img.shields.io/npm/v/@rajisded/livewall?color=cb3837)](https://www.npmjs.com/package/@rajisded/livewall)

**A live wallpaper that moves with your Mac’s audio.**

macOS 14+ &nbsp; · &nbsp; Swift 6 &nbsp; · &nbsp; Metal &nbsp; · &nbsp; [MIT License](LICENSE)

[Get started](#get-started) &nbsp; · &nbsp; [Visualizers](#visualizers) &nbsp; · &nbsp; [Controls](#controls) &nbsp; · &nbsp; [Troubleshooting](#troubleshooting)

</div>

![Dither Waves — concentric Bayer-dithered jewel-toned waves with an audio-reactive rim light](docs/images/ditherWaves.jpg)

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

The banner shows **Dither Waves**. All seven previews are rendered directly by LiveWall’s Metal shaders with simulated audio — featuring ordered Bayer dithering, crisp LED cell matrices, and white-hot peak illumination built in pure Swift 6, SwiftUI, and Metal.

| Fluid Waveform | Pixel Spectrum |
| :---: | :---: |
| ![Symmetric LED waveform columns layered over glowing silk ribbons](docs/images/fluidWaveform.jpg) | ![Stacked blue, violet, and golden amber LED spectrum columns with white-hot peaks](docs/images/pixelSpectrum.jpg) |
| **Circular Bars** | **Glowing Orbs** |
| ![Polar segmented LED halo radiating from a beaded inner ring](docs/images/circularBars.jpg) | ![Luminous harmonic orbs rendered through an LED pixel lattice](docs/images/glowingOrbs.jpg) |
| **Particle Field** | **Flowing Gradients** |
| ![Stardust pixel motes drifting over a subtle Bayer-dithered lattice](docs/images/particleField.jpg) | ![Domain-warped pastel liquid gradients with ordered dithering and shimmering contours](docs/images/flowingGradients.jpg) |

<details>
<summary><strong>Preview Flowing Gradients in dark mode</strong></summary>

![Domain-warped dark violet, sapphire, and amber gradients with ordered dithering](docs/images/flowingGradientsDark.jpg)

</details>

## Controls

LiveWall pairs its Metal shaders with tactile, pixel-inspired native SwiftUI controls — `PixelStatusLights`, `PixelDayNightSwitch`, `PixelToggle`, `PixelWaveformStrip`, `PixelModeSwitch`, `PixelSlider`, and `PixelMiniSpectrum`.

<p align="center">
  <img src="docs/images/menu.png" width="336" alt="LiveWall menu bar popover in dark mode with pixel status lights, day/night switch, power toggle, visualizer mode grid, and sensitivity slider">&nbsp;&nbsp;&nbsp;
  <img src="docs/images/controls.png" width="360" alt="LiveWall Visual Settings controls showing the day/night switch, FPS mode switch, ticked pixel sliders, and live mini spectrum">
</p>

- **Menu bar** — Check live capture status on the LED matrix, toggle dark/light appearance, switch the wallpaper on or off, pick from all seven modes, or tune sensitivity from 0.3× to 2.5× with the ticked slider.
- **Settings → Visual** — Match colors to album artwork or audio, toggle light or dark background, choose **30 FPS**, **60 FPS**, or **120 FPS** with the pixel mode switch, and dial in glow, particle density, audio sensitivity, and fade duration with a live mini spectrum preview.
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

From the repository root, run `bash Tests/check.sh` for stereo audio and FFT tests. Run `bash Tests/check.sh --graphics` in a logged-in desktop session to also test the UI, media polling, all seven Metal modes, and window teardown. The graphics checks briefly open windows.

</details>
