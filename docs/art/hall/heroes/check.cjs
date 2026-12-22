// Validate the local game against this capture session. No Godot or third-party packages required.
const fs = require('node:fs')
const path = require('node:path')
const { createHash } = require('node:crypto')
require('./catalog.js')
const { sources, icons, heroes, media, clips, tests } = globalThis.CAST
const root = path.resolve(__dirname, '../../../..')
const errors = []
function checkFile(base, file, check) {
  try {
    const input = fs.readFileSync(path.join(base, file))
    if (!check(input)) errors.push(file + ' differs from the capture manifest')
  } catch (e) {
    errors.push(file + ' · ' + (e.code || e.message))
  }
}
function digest(input) {
  return createHash('sha256').update(input).digest('hex')
}
for (const [file, hash] of Object.entries(sources)) {
  checkFile(root, file, data => digest(data.toString('utf8').replace(/\r\n/g, '\n')) === hash)
}
for (const row of icons) checkFile(root, row.icon, data => digest(data) === row.sha256)
for (const file of tests) checkFile(root, file, data => data.length > 0)
for (const id of media) {
  checkFile(__dirname, 'plates/' + id + '.webp', data =>
    data.toString('ascii', 0, 4) === 'RIFF' && data.toString('ascii', 8, 12) === 'WEBP')
}
for (const [id, , poster] of clips) {
  if (!media.includes(poster)) errors.push(id + ' has no poster')
  checkFile(__dirname, 'clips/' + id + '.mp4', data => data.toString('ascii', 4, 8) === 'ftyp')
}
for (const hero of heroes) {
  if (!media.includes(hero.reference) || !sources[hero.rig]) errors.push('Incomplete study for ' + hero.name)
}
if (errors.length) {
  console.error('Review affected captures before treating these images as current.\n' + errors.join('\n'))
  process.exitCode = 1
} else {
  console.log(Object.keys(sources).length + ' sources, ' + icons.length + ' cards, ' +
    media.length + ' plates, ' + clips.length + ' clips and ' + tests.length + ' test paths verified.')
}
