extends RefCounted

## A fresh regional pack can take 5,800 ticks to kill the idle Blade on STAGE_SEED.
## Keep this bounded separately from the much shorter death-to-panel delay.
const IDLE_DEATH_FRAMES := 7200


## End-menu checks still use a real idle death. Preserve the seed, enemy attacks and full
## delay. Stop on the first frame of the actual panel so the next input reaches its buttons.
static func wait_for_end(e: E2e, limit := IDLE_DEATH_FRAMES) -> EndPanel:
	var main := e.main
	var test := e.test
	var death := -1
	for k in limit:
		await e.frames(1)
		if main.driver == null:
			continue
		var r := main.driver.reader
		if death == -1 and r.outcome() == 2:
			death = r.tick()
		var panel := main.get_node_or_null("UI/EndPanel") as EndPanel
		if panel != null:
			test.assert_gte(death, 0, "standing still must end in a real player death")
			return panel
		if death >= 0 and r.tick() > death + Main.END_PANEL_DELAY_TICKS + 3:
			test.fail_test("the death recap did not appear after its normal delay")
			return null
	if main.driver != null:
		var r := main.driver.reader
		test.fail_test("idle timeout at tick %d with %d HP" % [r.tick(), r.player_hp()])
	return null
