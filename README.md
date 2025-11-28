# Zipenstein (CBZ/CBR)

A minimal Electron-based utility to open comic-book archive files (.cbz / .cbr) and list their contents. This project is a scaffold for a single-pane GUI that supports:

- Open CBZ (ZIP) and CBR (RAR) archives
- Show files in a list with columns: Name, Size, Type
- Alternating row colors for readability
- Context menu with Rename and Delete actions (works in UI)
- File menu entries for Open and Save

- Important notes and limitations
- CBZ (.zip) reading + writing is supported by the app using adm-zip.
- CBR (.rar) reading is supported via node-unrar-js (or using an external 'unrar' tool if available). Writing/creating RAR archives typically requires the proprietary `rar` CLI (not always available by package manager). If you need to save back as RAR, install `rar` from RARLAB (or equivalent distribution) and ensure it is on PATH.

Note: This workspace does not include npm or Node runtime — you'll need Node (>=16) and npm locally to run and test the app. On macOS, a common way to get Node is via Homebrew or the official Node installer.

Getting started

1. Install dependencies

```bash
npm install
```

2. Run the app

```bash
npm start
```

3. Run tests (node must be installed)

```bash
npm test
```

Files of interest
- `main.js` — Electron main process (menus, window, IPC)
- `preload.js` — safely exposes APIs to the renderer
- `renderer.js` — UI interactions (list, rename/delete)
- `src/archiver.js` — helpers for listing/extraction and creating ZIPs

Next steps
- Finish robust extraction/repackaging of file contents
- Implement full save functionality for RAR with tests using `rar` CLI
- Add sample archives and automated tests
