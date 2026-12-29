# Windows playtests, public builds and personal progress

This workspace keeps three uses separate.

| Use | Launch from the workspace | Data |
|---|---|---|
| Personal playtest | `Play Zero Depth <label>.cmd` or `Playtests/<label>/Play Preview.cmd`. For safe rendering use `Playtests/<label>/Play Safe.cmd`. | Every private playtest uses the same `PlayerData/ZeroDepth/Roaming/Zero Depth 090 Boost`. |
| Practice | A numbered command in `Playtests/<label>/Encounters`, then Continue | A new `Practice Sessions` folder for each launch. Unlocks stay with that session. |
| Public installation | Extract the release ZIP, then use `ZeroDepth.exe` or the public `Play Safe.cmd`. | The player's own Windows account and the standard Boost application data folder. |

The personal root in this workspace is **`D:\zerodepth\PlayerData\ZeroDepth`**. Keep the existing folder and its profile in place across versions, checkout changes and new exports. The personal profile has already been migrated. Do not copy it again, reset it, replace it with an older one or seed it from a test. Keep earlier backups. If another migration is ever needed, take and check a new backup of the profile, current run and other persistent data before starting.

Personal launchers are generated separately from the public directory. They point directly at the shared root, with local caches and temporary files on D:. Before the first interactive launch of a new pack, a private launcher takes a one-time snapshot in `PlayerData/ZeroDepth/Backups`, excluding logs, performance traces and the shader cache. It compares the profile and any active run byte for byte. A missing profile or interrupted snapshot stops launch. Preserve a partial backup for investigation. The check-only mode exits before accessing personal data.

Earlier private previews may use a junction under `Preview Data/Campaign/Roaming`. Never follow it during cleanup, copying, packaging or QA. Do not recurse into those old preview trees. Current playtest commands need no junctions. Preserve the earlier launchers for their original builds.

## Build the local playtest

Use the [Boost export procedure](README.md#how-to-export) first. Use a standard game export with the correct Windows profile, poses, native library and recorded shaders. Keep Studio and art previews on their own profiles. From the project root, run the following with Python 3.11 or newer. The packaging tool reads the game version from the project and checks the actual exported profile and version. Supply a new short suffix for every private preview.

```powershell
python -B scripts/delivery/package_boost.py --workspace D:/zerodepth --preview playtest-a
```

The example creates a launch command at the workspace root and two private commands under `Playtests/<version>-playtest-a`. The binaries go into a new `Game` folder there. A working directory, raw export, F5 run or public package does not select personal data automatically. Always give the owner the generated local launch command.

## Package the release

A final delivery omits `--preview` and supplies the folder of reviewed notices. Use the actual verified export with `--player` when it is staged outside the checkout. The default is `build/parallel`.

```powershell
python -B scripts/delivery/package_boost.py --workspace D:/zerodepth --licenses D:/zerodepth/Godot-4.8/Players/4.8-Tuned/Licenses
```

The only Windows file to redistribute is `Builds/<version>/ZeroDepth-<version>-Windows-Boost.zip`, optionally accompanied by its SHA-256 file. This contains the three matching player files, a portable safe-rendering command, a readme, two patch notes, eight license notices and a checksum list. All 16 files are verified in the ZIP. Packaging reads a fixed file list, rejects unexpected members and refuses linked inputs. It never bundles the workspace root. The matching personal launchers are installed separately under `Playtests/<version>`. Any practice kit is installed there only after the clean ZIP is complete. Keep private launchers, personal paths, campaigns, backups, fixtures, reviews and source handoff files out of the public distribution.

## Verify without using personal data

- Run `python -B scripts/delivery/test_package_boost.py -v` with TEMP, TMP and TMPDIR pointing to a private, writable test folder on D:. These tests substitute inert files in a temporary directory.
- Check personal launchers only with `--verify`. Never start them in automated tests or inspect the owner's real profile as a test fixture.
- Use new private APPDATA, LOCALAPPDATA, cache and temp folders for every unrelated test. Run the extracted game with one empty Windows profile and one synthetic existing Boost profile. Confirm the new account starts with zero progress and no Continue. Confirm the existing account retains its progress and Continue. Leave all real Windows accounts untouched.
- Verify the archive and all executable hashes against the tested build. Check the game pack index and the public materials for saves, machine paths or private scripts. Test the private kit on disposable copies, including repeated entry. Never use a junction to a real profile for a test.
- A rollback needs its own compatible data. Keep older builds intact and use a separate copy of a compatible backup when downgrading for diagnosis. Avoid opening a current campaign in an older player.
