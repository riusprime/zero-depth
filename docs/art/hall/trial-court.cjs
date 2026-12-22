'use strict'
// Use the same calendar, names, on-screen advice and spell groups as the game.
// The images are staged examples of the whole group, never individual triggers.
const assert = require('node:assert/strict')
module.exports = function court(read, cards, add) {
  const dir = 'src/app/the_trials/'
  const stage = 'scripts/shots/trials_court.gd'
  const columns = read('locale/strings.csv')
  const labels = new Map()
  for (const [, id, quoted, bare] of columns.matchAll(/^(TR_(?:ARENA|SEAL|HAZARD)\w*),(?:"((?:[^"]|"")*)"|([^,\n]*)),/gm)) {
    labels.set(id, (quoted ?? bare).replaceAll('""', '"'))
  }
  const frame = name => 'v014/media/court-' + name + '.webp'
  function entry(id, title, kind, look, images, src, spells = []) {
    assert(title && look && images.length > 0, id)
    return add('Trial arena', 'court/' + id, title,
      [stage, ...src.map(f => dir + f)], images.map(frame), {kind, look, spells})
  }
  const calendar = read(dir + 'trial_calendar.gd')
  for (const [section, type] of [['EVENTS', 'Phase event'], ['CURSES', 'Crown curse']]) {
    const ids = calendar.match(new RegExp('^const ' + section + ' := (.+)$', 'm'))[1]
    const names = [...ids.matchAll(/&"(\w+)"/g)].map(m => m[1])
    assert.equal(names.length, section === 'EVENTS' ? 5 : 3)
    for (const id of names) {
      const key = 'TR_ARENA_' + id.toUpperCase()
      const stills = id === 'crowns_gaze' ? [id, 'gaze-active'] : [id]
      entry(id, labels.get(key), type, labels.get(key + '_GUIDE'), stills,
        ['trial_calendar.gd', 'trial_arena.gd', 'arena/court_magic.gd', 'trial_hud.gd'])
    }
  }
  const seal = read(dir + 'turning_seal.gd')
  for (const [pattern, key] of Object.entries({
    SWEEP: 'TR_SEAL', STARFALL: 'TR_HAZARD_STARS', ORBIT: 'TR_HAZARD_ORBIT', LANES: 'TR_HAZARD_LANES'
  })) {
    const n = seal.match(new RegExp('^const ' + pattern + ' := (\\d+)$', 'm'))[1]
    const stills = [74, pattern === 'SWEEP' ? 207 : 103].map(age => 'seal-' + n + '-' + age)
    entry('seal/' + pattern.toLowerCase(), labels.get(key), 'Seal · warning and strike',
      labels.get(key + '_GUIDE'), stills, ['turning_seal.gd', 'seal_view.gd', 'seal.gdshader'])
  }
  entry('last', 'One slot left', 'Reward screen',
    'Four spells are equipped. Meteor can fill the last slot. The five school icons still appear below the spell card. Compare this with the upgrade offered at five spells.',
    ['draft-last', 'pause-last', 'deal-last'], ['rewards/trial_reward_screen.gd', 'rewards/trial_rewards.gd', 'trial_menu.gd'], ['meteor'])
  entry('five', 'Five spells equipped', 'Keeper loadout',
    'The five slots are full. The starting spell occupies one of them.', ['five', 'pause'],
    ['trial_hud.gd', 'trial_menu.gd', 'trial_loadout.gd'])
  entry('draft', 'Rewards after the fifth pick', 'Reward screen',
    'The offer now upgrades an equipped spell. Compare the first deal with the selected card.',
    ['deal', 'draft'], ['rewards/trial_reward_screen.gd', 'rewards/trial_rewards.gd'])
  const champion = entry('duel', 'The Gatekeeper in phase 30', 'Champion fight',
    'The Gatekeeper arrives, lightning lands among the thorns, then three orange lanes mark its attack. For these staged views the Keeper is invulnerable and has five spells with both mutations.',
    ['duel-02', 'duel-07', 'duel-09'], ['trial_world.gd', 'trial_session.gd', 'trial_hud.gd', 'phase_director.gd'],
    ['fireball', 'venom_orb', 'blizzard', 'sky_strike', 'blood_thorns'])
  champion.src.push('src/presentation/world_view/boss_avatars.gd', 'src/presentation/world_view/shader_warmup.gd')
  const shots = require('./court-shots.json')
  const sets = read(stage).match(/const SETS := (\{[\s\S]*?\n\})/)[1]
  const titles = Object.fromEntries(cards.filter(c => !c.tier).map(c => [c.id, c.title]))
  const covered = new Set()
  for (const [, group, lines] of sets.matchAll(/"(\w+)": \[([^\]]+)\]/g)) {
    const spells = [...lines.matchAll(/&"(\w+)"/g)].map(m => m[1])
    assert.equal(spells.length, 3, group)
    for (const id of spells) { assert(titles[id], id); covered.add(id) }
    const names = spells.map(id => titles[id])
    const frames = shots[group].map(tick => group + '-' + tick)
    const row = entry('set/' + group, names.join(' · '), 'Staged spell combination',
      'Both mutations are equipped for each spell. These frames show the group in combat. Individual spells fire at different times.',
      frames, ['trial_world.gd', 'trial_hud.gd'], spells)
    row.src.push(cards.find(c => c.spell === spells[0]).ledger)
    row.src.push('src/presentation/world_view/attack_forms/trial_spell_fx.gd',
      'src/presentation/world_view/attack_forms/spell_shapes.gd', 'src/presentation/world_view/attack_forms/spell_crests.gd')
    row.src = [...new Set(row.src)]
  }
  assert.equal(covered.size, Object.keys(titles).length)
}
