const path = require('path')
const os = require('os')
const fs = require('fs')
const AdmZip = require('adm-zip')
const Archiver = require('../src/archiver')

async function makeSampleZip(p) {
  const zip = new AdmZip()
  zip.addFile('page001.jpg', Buffer.from('fake-image-1'))
  zip.addFile('page002.jpg', Buffer.from('fake-image-2'))
  zip.writeZip(p)
}

async function run() {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'zipenstein-test-'))
  const zpath = path.join(tmp, 'sample.cbz')
  await makeSampleZip(zpath)
  console.log('Wrote sample CBZ:', zpath)
  const list = await Archiver.listArchive(zpath)
  console.log('Archive list:', list)
  // test createZipFromArchive by renaming and saving
  const out = path.join(tmp, 'edited.cbz')
  const modifications = list.map(f => ({ origName: f.name, newName: f.name.replace('.jpg', '.jpeg'), deleted: false }))
  await Archiver.createZipFromArchive(zpath, out, modifications)
  console.log('Wrote edited archive:', out)
  const list2 = await Archiver.listArchive(out)
  console.log('Edited archive list:', list2)
}

run().catch(e => { console.error(e); process.exit(1) })
