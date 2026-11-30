# Tests

Headless GDScript tests for Fragmented Sky (test-v-1). No addon, no CI, no generated fixtures:
each suite is a plain script that runs inside the engine and exits non-zero on failure.

```bash
./scripts/test.sh                     # everything (~2 s)
./scripts/test.sh --filter=map        # suites whose filename contains "map"
GODOT=/path/to/godot ./scripts/test.sh
```

Exit codes: `0` all passed, `1` failures (or a suite that will not load, or one that asserts
nothing), `124` timeout, `127` engine not found.

## Layout

| Path | Role |
|---|---|
| `scripts/test.sh` | wrapper: resolves the project, runs headless, propagates the exit code |
| `tests/run_all.gd` | `SceneTree` runner: discovers `tests/test_*.gd`, runs each suite, prints the rollup |
| `tests/harness.gd` | assertion + bookkeeping base class every suite extends |
| `tests/test_*.gd` | suites; anything not matching `test_*.gd` is ignored by discovery |

One engine process runs every suite, in alphabetical order.

## Writing a suite

```gdscript
extends "res://tests/harness.gd"

const MENU_SCENE := "res://src/scenes/menu.tscn"


func run(t) -> void:
	var menu: Node = load(MENU_SCENE).instantiate()
	t.tree.root.add_child(menu)
	await t.frames(2)                      # let layout and deferred calls settle

	t.check("root is a Control", menu is Control)
	t.equal("root name", menu.name, "Menu")
	t.skip("not applicable yet", "reason")

	t.discard(menu)                        # always clean up: the next suite shares this tree
```

Rules that keep the suite trustworthy:

- **Name it `test_<subject>.gd`.** The runner discovers `tests/test_*.gd` only.
- **Assert at least once.** A suite with zero checks is reported as a failure — silence is not a pass.
- **`await t.frames(n)` instead of `await process_frame`.** Containers, `call_deferred` and
  one-shot signal connections all need a frame or three before measurements are stable.
- **Clean up with `t.discard(node)`.** Every suite shares one `SceneTree`; a leftover node
  changes what the next suite sees.
- **Test behaviour, not pixels.** There is no golden-image or audio comparison — it is flaky
  without CI, and this project has no CI by design.
- **A green run is not enough on its own.** The runner only counts typed checks, so a runtime
  error inside a suite shows up as `SCRIPT ERROR` on stderr: read stderr, not just the rollup.

## Harness API

| Call | Purpose |
|---|---|
| `t.check(label, ok, detail := "")` | the primitive; everything else delegates here |
| `t.equal(label, actual, expected)` | strict `==` with both values echoed on failure |
| `t.near(label, actual, expected, tolerance := 2.0)` | float comparison, default ±2.0 |
| `t.truthy(label, value)` / `t.falsy(label, value)` | variant-safe; a freed object reads as false |
| `t.skip(label, reason := "")` | counted and printed, never fails |
| `await t.frames(count := 3)` | await N process frames |
| `t.discard(node)` | detach and `free()` a node the suite added |
| `t.tree` | the runner's `SceneTree` (`root`, `current_scene`, `push_input`, …) |

## Current suites

| Suite | Guards |
|---|---|
| `test_project_integrity` | main-scene UID resolves; every scene loads and instantiates; every `res://` ext_resource exists; scene script UIDs match their `.uid` files; every script has a `.uid` |
| `test_menu` | hub layout and labels; `Map` wired to `_on_map_pressed`, `Combat Encounter` to `_on_combat_pressed`; NPC still a deliberate stub; pressing each opens its scene; installs the hand cursor |
| `test_hand_cursor` | 96 px open/fist textures, hotspots inside the image, grabbing toggle, restore clears the installed state |
| `test_combat_view` | first-person staging: 12-frame idle loop, 8-frame hurt and 15-frame attack one-shots, dimmed slime centred, 3D sword bottom-left with tip angled inward and blade rolled 50 degrees toward the slime, 3D lantern bottom-right inside the bag and rolled 50 degrees on its base, energy top-right showing 20, phase label, hidden bag panel, interactive sword/bag/lantern, vignette covers the screen and sits under the HUD, full-screen 6-frame claw overlay above the vignette and below the HUD with a tint material, hidden end overlay with default defeat text, centred panel, drawn last, hand cursor installed |
| `test_combat_actions` | combat rules: 8 energy, 5 slime HP, sword spends 1 and removes 1 HP, the whole sword container raises above the slime, chops down across it, and returns, the claw drains 1 when it appears (clamped at 0), zero energy always loses even on the killing blow and skips the retaliation, slime hurt then attack then one-second claw overlay, fifth hit kills the slime and fades it out into victory, the lantern is needed to fund the fifth swing, four swings without it end in defeat, the whole lantern container rises off-centre, holds at its peak, and returns, lantern nets +2 but only once per combat and does not end the turn, bag free/toggles/layout, busy lock, animations return to base, zero energy ends in defeat with a return-to-menu button, grabbing cursor |
| `test_scroll_container` | snap-to-bottom contract for `scroll_container.gd`; clamp at zero for short content; horizontal scrolling disabled in `map_screen.tscn` |
| `test_map_pan` | acceptance: viewport fit, scroll range, opening at the bottom, drag distance, horizontal lock, overdrag clamp, wheel scrolling, drag cancelled on focus loss |
| `test_map_generator` | graph invariants over 200 seeds: fixed boss/start slots, legal slots, 2–3 nodes per row, full reachability both ways, rest rules, determinism |
| `test_map_view` | icon per node and correct type art, one line per edge, icons are visual-only, regenerate button rebuilds, session keeps the map across reopens, Escape returns to the menu |
