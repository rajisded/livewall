<div align="center">

# LiveWall

**A live wallpaper that moves with your Mac’s audio.**

macOS 14+ &nbsp; · &nbsp; Swift 6 &nbsp; · &nbsp; Metal &nbsp; · &nbsp; [MIT License](LICENSE)

[Get started](#get-started) &nbsp; · &nbsp; [Visualizers](#visualizers) &nbsp; · &nbsp; [Controls](#controls) &nbsp; · &nbsp; [Troubleshooting](#troubleshooting)

</div>

---

LiveWall runs in the menu bar. Play a song in Music, start a Spotify playlist, or watch a video in your browser. The visualizer fades in behind your desktop icons and fades out when playback stops.

## Get started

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

| Mode | What you’ll see |
| :--- | :--- |
| **Fluid Waveform** | A soft ribbon of light that follows the waveform |
| **Circular Bars** | A ring of bars that pulse across the frequency spectrum |
| **Particle Field** | Drifting points of light that speed up with the music |
| **Glowing Orbs** | Overlapping halos that expand and brighten with the beat |
| **Flowing Gradients** | Slow, shifting washes of color |

## Controls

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
