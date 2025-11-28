const { app, BrowserWindow, Menu, dialog, ipcMain } = require('electron')
const path = require('path')
const Archiver = require('./src/archiver')

function createWindow () {
  const win = new BrowserWindow({
    width: 900,
    height: 600,
    title: 'Zipenstein',
    webPreferences: {
      preload: path.join(__dirname, 'preload.js')
    }
  })

  win.loadFile('index.html')

  const template = [
    {
      label: 'File',
      submenu: [
        {
          label: 'Open',
          accelerator: 'CmdOrCtrl+O',
          click: async () => {
            const { canceled, filePaths } = await dialog.showOpenDialog(win, {
              title: 'Open CBZ or CBR',
              properties: ['openFile'],
              filters: [
                { name: 'Zipenstein archives', extensions: ['cbz', 'cbr', 'zip', 'rar'] },
                { name: 'All Files', extensions: ['*'] }
              ]
            })
            if (!canceled && filePaths && filePaths[0]) {
              win.webContents.send('open-archive', filePaths[0])
            }
          }
        },
        {
          label: 'Save',
          accelerator: 'CmdOrCtrl+S',
          click: async () => {
            win.webContents.send('save-archive')
          }
        },
        { type: 'separator' },
        { role: 'quit' }
      ]
    }
  ]

  const menu = Menu.buildFromTemplate(template)
  Menu.setApplicationMenu(menu)
}

app.whenReady().then(() => {
  createWindow()

  app.on('activate', function () {
    if (BrowserWindow.getAllWindows().length === 0) createWindow()
  })
})

app.on('window-all-closed', function () {
  if (process.platform !== 'darwin') app.quit()
})

// IPC handlers to talk to the archiver module
ipcMain.handle('list-archive', async (event, archivePath) => {
  return await Archiver.listArchive(archivePath)
})

ipcMain.handle('extract-to-temp', async (event, archivePath) => {
  return await Archiver.extractToTemp(archivePath)
})

ipcMain.handle('create-zip', async (event, outPath, files) => {
  return await Archiver.createZip(outPath, files)
})

ipcMain.handle('save-modified-zip', async (event, archivePath, outPath, modifications) => {
  return await Archiver.createZipFromArchive(archivePath, outPath, modifications)
})

ipcMain.handle('save-modified-rar', async (event, archivePath, outPath, modifications) => {
  return await Archiver.createRarFromArchive(archivePath, outPath, modifications)
})
