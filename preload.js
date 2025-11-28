const { contextBridge, ipcRenderer } = require('electron')

contextBridge.exposeInMainWorld('api', {
  listArchive: (archivePath) => ipcRenderer.invoke('list-archive', archivePath),
  extractToTemp: (archivePath) => ipcRenderer.invoke('extract-to-temp', archivePath),
  createZip: (outPath, files) => ipcRenderer.invoke('create-zip', outPath, files),
  saveModifiedZip: (archivePath, outPath, modifications) => ipcRenderer.invoke('save-modified-zip', archivePath, outPath, modifications),
  saveModifiedRar: (archivePath, outPath, modifications) => ipcRenderer.invoke('save-modified-rar', archivePath, outPath, modifications),
  onOpenArchive: (callback) => ipcRenderer.on('open-archive', (e, payload) => callback(payload)),
  onSaveArchive: (callback) => ipcRenderer.on('save-archive', () => callback())
})
