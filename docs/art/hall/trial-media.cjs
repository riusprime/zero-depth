'use strict'
// Repack only the staged Trial photos. Keep the historical audit sheets intact.
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const sharp = require('sharp')
const ages = require('./trial-casts.json')
const sets = require('./court-shots.json')
const input = path.resolve(process.argv.slice(2).find(a => a !== '--write') || path.join(__dirname, '../../../build'))
const output = path.join(__dirname, 'v014/media')
const write = process.argv.includes('--write')
const queue = new Map()

function add(src, name, width) {
  assert(/^[a-z0-9_-]+$/.test(name) && !queue.has(name), name)
  const file = path.join(input, src + '.png')
  assert(fs.existsSync(file), 'Missing game capture ' + file)
  queue.set(name, { file, width })
}

for (const [id, age] of Object.entries(ages)) {
  add('trial-studies/' + id + '-' + String(age).padStart(3, '0'), 'cast-' + id, 1280)
}
const court = (id, suffix = '') => add('trials2-' + id + suffix, 'court-' + id, 1600)
for (const id of ['hunt', 'blackout', 'double_trouble', 'flood', 'divide',
  'echoing_steps', 'crowns_gaze', 'gaze-active', 'tithe']) court(id)
for (let i = 0; i < 4; i++) {
  for (const age of [74, i === 0 ? 207 : 103]) court('seal-' + i + '-' + age)
}
for (const id of ['deal', 'draft', 'pause', 'five']) court(id, '-full')
for (const id of ['deal-last', 'draft-last', 'pause-last', 'duel-02', 'duel-07', 'duel-09']) court(id)
for (const [set, ticks] of Object.entries(sets)) {
  for (const tick of ticks) court(set + '-' + tick, '-hit')
}
async function run() {
  const mismatches = []
  for (const [id, { file, width }] of queue) {
    const target = path.join(output, id + '.webp')
    const { data, info } = await sharp(file)
      .resize({ width, withoutEnlargement: true, fit: 'inside' })
      .webp({ quality: 91, effort: 4, smartSubsample: true }).toBuffer({ resolveWithObject: true })
    assert.equal(info.width, width, id)
    assert.equal(info.height, width * 9 / 16, id)
    if (write) fs.writeFileSync(target, data)
    else if (!fs.existsSync(target) || !fs.readFileSync(target).equals(data)) mismatches.push(id)
  }
  assert.deepEqual(mismatches, [], 'Review these revised captures ' + mismatches.join(', '))
  console.log(queue.size + ' Trial photos ' + (write ? 'packed.' : 'verified.'))
}
run().catch(e => { console.error(e); process.exitCode = 1 })
