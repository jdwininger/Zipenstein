# Zipenstein — macOS (SwiftUI)

This folder contains a native macOS SwiftUI scaffold for the Zipenstein application. The goal is feature parity with the Electron scaffold: open CBZ/CBR archives, list contents, rename/delete items and save back (CBZ/RAR). Important notes below.

How to open and run
- Open this directory in Xcode (recommended): File -> Open and select the `macos-swift` folder. Xcode 14+ understands Swift Packages and should allow you to run the `Zipenstein` executable target.
- Alternatively, you can build with SwiftPM in a terminal (use Xcode for UI testing usually):

```bash
cd macos-swift
swift build
swift run Zipenstein
```

Notes/limitations
- ZIP handling is implemented using ZIPFoundation and is cross-platform.
- RAR handling relies on the external `unrar` / `rar` CLI tools to list/extract/create RAR files.
- This scaffold is intended to be opened in Xcode for further macOS UI work — SPM builds may vary by system.

Next steps
- Polish UI for thumbnails and better file editing flows.
- Add testing harness + Xcode project template if desired.

