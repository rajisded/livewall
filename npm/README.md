# LiveWall for macOS

Audio-reactive wallpaper for macOS 14 or newer. Supports Apple silicon and Intel. Requires Node.js 20+ for installation. Xcode is not required.

> **Version 1.0.0** includes an ad hoc signed app without Apple notarization. macOS may block it from opening. [Build from source](https://github.com/rajisded/livewall#get-started) if needed.

Run `npx @rajisded/livewall install`, then open **LiveWall** in your home folder’s **Applications** directory. Allow Screen Recording for system audio, play music, and click the waveform in the menu bar.

Alternatively, install the CLI with `npm install -g @rajisded/livewall`, then run `livewall install` and `livewall open`.

To remove the app, quit LiveWall and move `~/Applications/LiveWall.app` to the Trash. To remove a global CLI, run `npm uninstall -g @rajisded/livewall`.

[Previews and controls](https://github.com/rajisded/livewall#visualizers)
