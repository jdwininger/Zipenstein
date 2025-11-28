const fileListBody = document.querySelector('#file-list tbody')
let currentArchivePath = null
let currentFiles = []

function formatSize(bytes) {
  if (!bytes && bytes !== 0) return ''
  if (bytes < 1024) return bytes + ' B'
  const units = ['KB','MB','GB']
  let v = bytes / 1024
  let i = 0
  while (v >= 1024 && i < units.length-1) { v /= 1024; i++ }
  return v.toFixed(1) + ' ' + units[i]
}

function renderFiles(files) {
  fileListBody.innerHTML = ''
  files.forEach((f, idx) => {
    const tr = document.createElement('tr')
    tr.dataset.index = idx
    const nameHtml = f.deleted ? `<s style="opacity:.6">${f.name}</s>` : f.name
    tr.innerHTML = `<td>${nameHtml}</td><td>${formatSize(f.size)}</td><td>${f.type}</td>`
    tr.addEventListener('contextmenu', (ev) => {
      ev.preventDefault()
      showContextMenu(ev.clientX, ev.clientY, idx)
    })
    fileListBody.appendChild(tr)
  })
}

function showContextMenu(x, y, index) {
  // remove existing
  const existing = document.querySelector('.context-menu')
  if (existing) existing.remove()

  const div = document.createElement('div')
  div.className = 'context-menu'
  const btnRename = document.createElement('button')
  btnRename.textContent = 'Rename'
  btnRename.onclick = () => { promptRename(index); div.remove() }
  const btnDel = document.createElement('button')
  btnDel.textContent = 'Delete'
  btnDel.onclick = () => { deleteFile(index); div.remove() }
  div.appendChild(btnRename)
  div.appendChild(btnDel)
  document.body.appendChild(div)
  div.style.left = x + 'px'
  div.style.top = y + 'px'
}

function hideContextMenu() {
  const existing = document.querySelector('.context-menu')
  if (existing) existing.remove()
}

async function loadArchive(archivePath) {
  currentArchivePath = archivePath
  const files = await window.api.listArchive(archivePath)
  currentFiles = (files || []).map(f => ({ name: f.name, origName: f.name, size: f.size || 0, type: f.type || '', deleted: false }))
  renderFiles(currentFiles)
}

function promptRename(index) {
  const f = currentFiles[index]
  const newName = prompt('Rename file', f.name)
  if (newName && newName.trim() !== '') {
    currentFiles[index].name = newName.trim()
    renderFiles(currentFiles)
  }
}

function deleteFile(index) {
  if (confirm('Delete ' + currentFiles[index].name + '?')) {
    currentFiles[index].deleted = true
    renderFiles(currentFiles)
  }
}

// Save - for now we will only repackage as a zip (cbz) and prompt for location
async function saveArchive() {
  if (!currentArchivePath) { alert('No archive loaded'); return }

  // default output will be the same filename suffixed with .edited.cbz
  const defaultOut = currentArchivePath.replace(/(\.cbr|\.cbz|\.zip|\.rar)$/i, '.edited.cbz')
  const ok = confirm('Save edited archive to: ' + defaultOut + ' ?')
  if (!ok) return
  const modifications = currentFiles.map(f => ({ origName: f.origName, newName: f.name, deleted: f.deleted }))
  try {
    const ext = currentArchivePath.replace(/^.*\./, '').toLowerCase()
    if (ext === 'zip' || ext === 'cbz') {
      await window.api.saveModifiedZip(currentArchivePath, defaultOut, modifications)
    } else {
      // cbr/rar
      try {
        await window.api.saveModifiedRar(currentArchivePath, defaultOut, modifications)
      } catch (e) {
        throw new Error('Saving RAR archives requires the `rar` CLI to be installed and on PATH. ' + e.message)
      }
    }
    alert('Saved to ' + defaultOut)
  } catch (e) {
    alert('Error saving: ' + e.message)
  }
}

// global close context menu
document.addEventListener('click', hideContextMenu)

window.api.onOpenArchive((p) => loadArchive(p))
window.api.onSaveArchive(() => saveArchive())
