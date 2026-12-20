# LiveWall

**LiveWall** is a native macOS menu bar app that transforms your desktop wallpaper into a live, cinematic audio visualizer whenever media plays anywhere on your system.

Built with SwiftUI, AppKit, Metal, and ScreenCaptureKit — targeting **macOS 14 Sonoma+** and **Xcode 16+**.

![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-blue)
![Swift](https://img.shields.io/badge/Swift-6-orange)
![Metal](https://img.shields.io/badge/Metal-GPU%20Accelerated-purple)

---

## Features

- **System-wide media detection** — Music.app, Spotify, browsers, VLC, and more via MediaRemote + distributed notifications
- **Real-time audio visualization** — ScreenCaptureKit captures system audio output for true reactive visuals
- **Five visualizer modes** — Fluid Waveform, Circular Bars, Particle Field, Glowing Orbs, Flowing Gradients
- **Dynamic theming** — Colors extracted from album artwork or audio spectrum
- **60 FPS Metal rendering** — GPU-accelerated shaders with smooth interpolation
- **Multi-monitor support** — Full-screen desktop-level windows on all displays
- **Menu bar app** — Minimal footprint, launch at login, beautiful settings UI
- **Graceful transitions** — Smooth fade in/out when media starts and stops

---

## Architecture

```
LiveWall/
├── App/                    # AppDelegate, AppState (coordination layer)
├── Models/                 # AppSettings, NowPlayingInfo, ColorTheme, VisualizerMode
├── Managers/
│   ├── MediaPlaybackManager    # Now Playing detection
│   ├── MediaRemoteClient       # Private framework bridge
│   ├── AudioCaptureManager     # ScreenCaptureKit audio tap
│   ├── WallpaperWindowManager  # Desktop-level NSWindows
│   └── PermissionsManager      # Screen Recording + Launch at Login
├── Renderers/
│   ├── MetalVisualizerView     # MTKView delegate and Metal pipelines
│   ├── VisualizerShaders.metal   # GPU fragment shaders (5 modes)
│   └── SpectrumAnalyzer        # Accelerate/vDSP FFT
├── Views/                  # MenuBar, Settings, Onboarding
└── Utilities/              # ColorExtractor, Constants, Extensions
```

### Data Flow

```
MediaPlaybackManager ──► AppState ──► WallpaperWindowManager
        │                    ▲              │
        │                    │              ▼
AudioCaptureManager ──► Spectrum ──► MetalVisualizerRenderer
        │                                   │
NowPlayingInfo ──► ColorExtractor ──► ColorTheme (GPU uniforms)
```

---

## Requirements

| Requirement | Version |
|---|---|
| macOS | 14.0 Sonoma or later |
| Xcode | 16.0 or later |
| Apple Silicon or Intel Mac | Either |

### Permissions

| Permission | Required | Purpose |
|---|---|---|
| Screen Recording | **Yes** | System-wide audio capture via ScreenCaptureKit |
| Microphone | No | LiveWall uses system output only |

---

## Building

### 1. Open the Project

```bash
cd livewall
open LiveWall.xcodeproj
```

### 2. Configure Signing

1. Select the **LiveWall** target in Xcode
2. Go to **Signing & Capabilities**
3. Set your **Team** (Apple Developer account)
4. Change the bundle identifier if needed: `com.livewall.app`

> **Note:** The app uses `com.apple.security.app-sandbox = false` because desktop-level wallpaper windows and MediaRemote require capabilities outside the sandbox. This is standard for utilities distributed outside the Mac App Store.

### 3. Build and Run

Press **⌘R** or:

```bash
xcodebuild -scheme LiveWall -configuration Debug build
```

### 4. First Launch

1. LiveWall appears in the menu bar (waveform icon)
2. Complete the onboarding flow
3. Grant **Screen Recording** permission when prompted
4. Play music in any app — the visualizer activates automatically

---

## Code Signing for Distribution

### Ad Hoc / Development

```bash
xcodebuild -scheme LiveWall -configuration Release \
  -archivePath build/LiveWall.xcarchive archive

xcodebuild -exportArchive \
  -archivePath build/LiveWall.xcarchive \
  -exportPath build/Release \
  -exportOptionsPlist ExportOptions.plist
```

### Notarization

```bash
# Create a ZIP
ditto -c -k --keepParent build/Release/LiveWall.app LiveWall.zip

# Submit for notarization
xcrun notarytool submit LiveWall.zip \
  --apple-id "your@email.com" \
  --team-id "YOUR_TEAM_ID" \
  --password "app-specific-password" \
  --wait

# Staple the ticket
xcrun stapler staple build/Release/LiveWall.app
```

## Verification

The app targets macOS 14 and uses Swift 6. Debug and Release builds were checked with Xcode 27.3 on macOS 27.3.

Run `bash Tests/check.sh` for synthetic stereo audio and FFT checks. In a logged-in graphical session, run `bash Tests/check.sh --graphics` to also build the Metal shaders, check the menu layout, draw each mode with Metal validation enabled and verify that interrupted fades release wallpaper views. This briefly creates desktop windows and does not require audio capture permission.

For a manual playback check, grant Screen Recording access, start and pause audio, switch modes, reconnect a display and disable the wallpaper. Confirm that capture stops and that the desktop returns after the configured fade.

---

## Configuration

Access settings via the menu bar popover → **Settings…**

| Setting | Description |
|---|---|
| Enable Live Wallpaper | Master on/off toggle |
| Visualizer Mode | Choose from 5 rendering modes |
| Sensitivity | Audio reactivity (0.3–2.5×) |
| Target FPS | 30, 60 or 120 FPS, subject to display refresh rate |
| Album Art Colors | Theme from artwork vs. spectrum |
| Glow / Particles | Fine-tune visual intensity |
| All Displays | Show on every connected monitor |
| Launch at Login | Auto-start via SMAppService |

---

## Technical Notes

### Media Detection

LiveWall uses a layered approach:

1. **MediaRemote** (private framework) — reads system Now Playing info from any app
2. **Distributed notifications** — Apple Music (`com.apple.Music.playerInfo`) and Spotify
3. **Audio activity fallback** — activates visualizer when system audio exceeds threshold even without Now Playing metadata (e.g., YouTube in browser)

> MediaRemote is a private API. Availability and metadata vary by macOS release. Audio activity detection works independently. This bridge is unsuitable for the Mac App Store.

### Audio Capture

System-wide audio is captured via **ScreenCaptureKit** (`SCStream` with `capturesAudio = true`). This is Apple's supported API for system audio access on macOS 14+ and requires Screen Recording permission.

Audio samples are processed through **Accelerate/vDSP FFT** to produce 64-band spectrum data and waveform samples, smoothed with exponential moving averages for buttery visuals.

### Wallpaper Rendering

The visualizer renders in **borderless NSWindows** at `kCGDesktopWindowLevel`, placing content behind desktop icons. Each display gets its own window with an `MTKView` running custom Metal fragment shaders.

### Performance

- Full-screen triangle rendering (no vertex buffer overhead)
- Frame-local Metal data to avoid overwriting GPU inputs
- 60 FPS default with 30 and 120 FPS options
- Particle simulation runs only in Particle Field mode, with instanced glow rendering
- With wallpaper disabled, media polling and audio capture stop. While enabled and authorized, LiveWall listens for audio even without media metadata. Silence skips FFT processing once levels decay.

---

## Troubleshooting

| Issue | Solution |
|---|---|
| Visualizer doesn't appear | Check Screen Recording permission in System Settings → Privacy |
| No media detected | Ensure a media app is playing; try Music or Spotify first |
| Audio not reactive | Re-grant Screen Recording; restart LiveWall |
| Wallpaper behind icons not visible | Some macOS versions layer desktop differently; try toggling Spaces |
| Build fails on Metal shaders | Run `xcodebuild -downloadComponent MetalToolchain` if the compiler is missing |

---

## License

MIT License — see LICENSE file.

---

## Acknowledgments

- Apple MediaRemote framework (private) for system Now Playing
- ScreenCaptureKit for system audio capture
- Metal shading language for GPU visualizations
