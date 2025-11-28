const AdmZip = require('adm-zip')
const fs = require('fs')
const path = require('path')
const os = require('os')
const { Extract } = require('node-unrar-js')
const { spawnSync } = require('child_process')

async function listArchive(archivePath) {
  const ext = path.extname(archivePath).toLowerCase()
  if (ext === '.zip' || ext === '.cbz') {
    const zip = new AdmZip(archivePath)
    const entries = zip.getEntries().map(e => ({ name: e.entryName, size: e.header.size, type: path.extname(e.entryName).replace('.', '') }))
    return entries
  }

  if (ext === '.rar' || ext === '.cbr') {
    try {
      const data = fs.readFileSync(archivePath)
      const extractor = Extract(data) // node-unrar-js returns extract helper when called
      const list = extractor.getFileList() || []
      // list may be of the form {fileHeader: {name, fullSize}} -- normalize
      const parsed = (list.fileHeaders || list).map(h => {
        const name = h.name || h.fileHeader && h.fileHeader.name || h.fileName || ''
        const size = h.unpSize || h.fileHeader && h.fileHeader.unpSize || 0
        return { name, size, type: path.extname(name).replace('.', '') }
      })
      return parsed
    } catch (e) {
      console.error('RAR list error', e)
      return []
    }
  }

  return []
}

async function extractToTemp(archivePath) {
  const ext = path.extname(archivePath).toLowerCase()
  const tmpdir = fs.mkdtempSync(path.join(os.tmpdir(), 'zipenstein-'))
  if (ext === '.zip' || ext === '.cbz') {
    const zip = new AdmZip(archivePath)
    zip.extractAllTo(tmpdir, true)
    return tmpdir
  }

  if (ext === '.rar' || ext === '.cbr') {
    // node-unrar-js can extract streams but for simplicity call out to 'unrar' if available
    let which = spawnSync('which', ['unrar'])
    if (which.status === 0) {
      const res = spawnSync('unrar', ['x', '-y', archivePath, tmpdir])
      if (res.status !== 0) throw new Error('unrar failed: ' + res.stderr.toString())
      return tmpdir
    }

    // fallback: attempt to use node-unrar-js (less tested)
    try {
      const data = fs.readFileSync(archivePath)
      const extractor = Extract(data)
      const extracted = extractor.extractAll() // will return extracted files in memory
      // Save files to tmpdir
      if (extracted && extracted.files) {
        extracted.files.forEach(f => {
          const outPath = path.join(tmpdir, f.fileHeader.name)
          fs.mkdirSync(path.dirname(outPath), { recursive: true })
          fs.writeFileSync(outPath, f.extraction)
        })
      }
      return tmpdir
    } catch (e) {
      throw new Error('Cannot extract RAR: missing `unrar` tool and node-unrar-js failed: ' + e.message)
    }
  }

  throw new Error('Unknown archive format')
}

async function createZip(outPath, files) {
  const zip = new AdmZip()
  files.forEach(f => {
    // f: { name, content }
    zip.addFile(f.name, Buffer.isBuffer(f.content) ? f.content : Buffer.from(f.content || ''))
  })
  zip.writeZip(outPath)
  return true
}

async function createRarUsingCli(outPath, files) {
  // Must have rar binary available to create rar archives. We'll write a temp directory of files and call rar a
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'zipenstein-'))
  for (const f of files) {
    const fp = path.join(tmp, f.name)
    fs.mkdirSync(path.dirname(fp), { recursive: true })
    fs.writeFileSync(fp, Buffer.isBuffer(f.content) ? f.content : Buffer.from(f.content || ''))
  }
  // check for rar
  const which = spawnSync('which', ['rar'])
  if (which.status !== 0) throw new Error('`rar` CLI not found; cannot create RAR archives')
  // rar a outPath <files>
  const args = ['a', '-ep1', outPath, '.']
  const res = spawnSync('rar', args, { cwd: tmp })
  if (res.status !== 0) throw new Error('rar failed: ' + res.stderr.toString())
  return true
}

module.exports = {
  listArchive,
  extractToTemp,
  createZip,
  createRarUsingCli
}

async function createZipFromArchive(archivePath, outPath, modifications) {
  // extract to temp
  const tmpdir = await extractToTemp(archivePath)

  // Apply mods
  for (const m of modifications) {
    const orig = path.join(tmpdir, m.origName)
    if (m.deleted) {
      try { fs.unlinkSync(orig) } catch (e) { /* skip */ }
      continue
    }
    if (m.newName && m.newName !== m.origName) {
      const dest = path.join(tmpdir, m.newName)
      fs.mkdirSync(path.dirname(dest), { recursive: true })
      try { fs.renameSync(orig, dest) } catch (e) { /* skip */ }
    }
  }

  // Repackage tmpdir into ZIP
  const zip = new AdmZip()
  function addDir(d, base) {
    const items = fs.readdirSync(d)
    for (const it of items) {
      const full = path.join(d, it)
      const rel = path.relative(base, full)
      const st = fs.statSync(full)
      if (st.isDirectory()) addDir(full, base)
      else zip.addLocalFile(full, path.dirname(rel), path.basename(rel))
    }
  }
  addDir(tmpdir, tmpdir)
  zip.writeZip(outPath)

  // cleanup tmpdir
  try { fs.rmSync(tmpdir, { recursive: true, force: true }) } catch (e) {}
  return true
}

module.exports.createZipFromArchive = createZipFromArchive

async function createRarFromArchive(archivePath, outPath, modifications) {
  // extract to temp
  const tmpdir = await extractToTemp(archivePath)

  // Apply mods
  for (const m of modifications) {
    const orig = path.join(tmpdir, m.origName)
    if (m.deleted) {
      try { fs.unlinkSync(orig) } catch (e) { /* skip */ }
      continue
    }
    if (m.newName && m.newName !== m.origName) {
      const dest = path.join(tmpdir, m.newName)
      fs.mkdirSync(path.dirname(dest), { recursive: true })
      try { fs.renameSync(orig, dest) } catch (e) { /* skip */ }
    }
  }

  // check for rar binary
  const which = spawnSync('which', ['rar'])
  if (which.status !== 0) throw new Error('`rar` CLI not found; cannot create RAR archives')

  // call rar to archive all files in tmpdir
  const res = spawnSync('rar', ['a', '-ep1', outPath, '.'], { cwd: tmpdir })
  if (res.status !== 0) throw new Error('rar failed: ' + res.stderr.toString())

  try { fs.rmSync(tmpdir, { recursive: true, force: true }) } catch (e) {}
  return true
}

module.exports.createRarFromArchive = createRarFromArchive
