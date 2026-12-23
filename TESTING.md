# Testing

How this Tales of Maj'Eyal (ToME) addon is tested and why.

## Intent

The most coverage and impact from a small number of tests. Each test should protect something that matters to players, ideally several things at once, and cost little to keep up to date. Cover what the addon is for first, then what could spoil a game, such as errors or bonuses that never go away. Skip rare cases with little effect, and anything another test already covers.

- **Test behavior:** a leprechaun can be created, every racial talent does what it says when used, its bonuses end when they should, and nobody else's saves change.
- **Don't test data:** repeating the race's stat bonuses or a talent's numbers in a test only means editing them twice.
- **Leave to playtesting:** how things look, balance, and the character creation screen.

## Running the checks

Run them before committing **and after every ToME update**.

Install LuaJIT with `winget install DEVCOM.LuaJIT`, and put [`luacheck.exe`](https://github.com/lunarmodules/luacheck/releases) in a folder on your PATH. Then this runs Luacheck, the unit tests and the integration tests:

```powershell
powershell -ExecutionPolicy Bypass -File ./Tools/Check.ps1
```

The integration tests look for ToME in the default Steam folder. If yours is elsewhere, set `TOME_DIR` to the folder that contains `t-engine.exe`. If ToME isn't found, they fail. No DLC is needed. Without the game, add `-SkipIntegration` to run everything else.

On Linux, `luacheck .` and `luajit tests/run.lua unit` run everything except the integration tests. Those are Windows only, because `tests/support/gamecode.lua` uses Windows paths and Windows' own `tar`. CI runs those two commands on every pull request, since ToME can't be put on a public server.

## Approach

**Load the real addon files.** Every behavior test loads the whole addon the way ToME does: `init.lua`, the `Combat.lua` superload, then the hook, which loads the race, talents and timed effect. `tests/support/engine.lua` does this. The addon's code isn't rearranged to suit the tests. Using a global with no stub is an error, not a silent `nil`.

**Run the same tests twice.** The danger with stubs is that ToME changes, they don't, and the tests keep passing. So the tests in `tests/cases/leprechaun_behavior.lua` are written once and run on two worlds from `tests/support/worlds.lua`:

- `simple` (unit): a short imitation of ToME's character creation, talents, timed effects, saves, critical hits, defense, inscriptions and healing.
- `real` (integration): ToME's own code for these, with its real halflings. A few things around it stay stubbed, such as stats, equipment, particles, and callbacks from other talents.

If the imitation goes stale, the two disagree. `tests/cases/game_assumptions.lua` checks the few remaining things the addon takes for granted, such as ToME loading its halflings before the addon.

**Read the game's files, don't start the game.** ToME's archives (`.team`, `.teae`, `.teaac`) are zip files. `tests/support/gamecode.lua` reads single files from them with Windows' own `tar`, and can compile individual ToME functions to run in a test. No game code is copied into this repo.

## Decisions

| Decision | Why |
|---|---|
| LuaJIT, not Lua 5.3 or later | ToME embeds LuaJIT 2.0.2 (Lua 5.1). Lua 5.3 and later accept code that breaks in the game. |
| `tests/`, `Tools/` and this file stay out of the released addon | Players don't need them. ToME loads only `init.lua`, `data`, `hooks`, `overload` and `superload`, so copy just those. |

## Adding a test

1. Add a test to `tests/cases/leprechaun_behavior.lua`, and it runs in both suites. For something ToME's files must contain, add to `tests/cases/game_assumptions.lua`, using `gamecode.assertHas`. Put a new test file in `tests/cases`, say at the top which suites it runs in, and add it to them in `tests/run.lua`.
2. If it needs a new stub, keep it to a few lines, and add ToME's real function to `real`.
3. **Break the addon on purpose and check that the test fails.** For a bug fix, check that it fails without the fix.

If an integration test fails after a ToME update, a `game_assumptions` failure names what changed. A `leprechaun_behavior` failure that the unit suite doesn't have means ToME's code no longer behaves like the imitation, or now uses something the tests don't stub. Fix the addon and its stub together, then playtest that feature.
