# Personal full helmet ZIP (Mac and Steam Deck)

GitHub contains generator code and a placeholder catalog. A normal source ZIP
does not contain the models. Generate a personal ZIP from your licensed GAMMA.
Do not publish generated meshes, extracted archives, reports or personal paths.
The tool reads MO2 and game inputs; it never changes a profile or installed mod.

Use Python 3.9+ and Git. Clone this branch and commit any addon changes before
packaging: package.py deliberately packages committed gamedata. Stop MO2 edits
while taking the input snapshot. Supply the same modlist and base on each machine.
MO2 modlist.txt lists highest priority first; overwrite is read before active mods.
The base may be the installed Anomaly/gamedata directory. With --db, the builder
unpacks ../configs/configs.db0 before discovering any actor_visual assignments.
Active configs override that extracted base by relative file name. Without archives,
supply a complete loose/unpacked configs/ base and optionally meshes/.

```sh
python3 tools/build_local.py --mo2 "$MO2" --profile "$PROFILE" \
  --base "$BASE_GAMEDATA" --extracted "$EXTRACTED_ACTORS" \
  --extracted "$EXTRACTED_MESHES" --work "$NEW_PRIVATE_OUTPUT" --version 0.2.0
```

Each extracted root contains meshes/actors/... . Stock Anomaly archives are
Anomaly/db/meshes/meshes_actors.db0 and meshes.db0. Instead of --extracted, use
`--db "$ANOMALY/db/meshes" --converter "$ANOMALY/tools/converter.exe"`
with `--wine "$WINE" --winepath "$WINEPATH"` on Mac/Deck. Use the same Wine
prefix for both commands. Absolute POSIX input/output paths are translated with
winepath -w before invoking converter.exe. No raw POSIX path is passed to it.
The stock command is `converter.exe -unpack -xdb ARCHIVE -dir OUTPUT`.
Config extraction always runs first when --db is supplied; override the config
archive location with --configs-db PATH. Mesh extraction runs only on missing
models, into the new private work directory, first meshes_actors.db0, then meshes.db0. A failed converter aborts the build.
On Windows omit --wine. --configs-db also works with --extracted and --converter
when only the config archive needs extraction. If converter is unavailable, extract these two archives
with the locally supplied supported converter and pass their roots explicitly.

On this managed Mac all full generation/extraction must run through the single
heavy slot: create a private shell script containing the above command, then from
the orchestration v02 directory run
`YA_MAC_TRY=1 python3 mac-heavy 7 helmet-run /absolute/build-script`.
Exit 75 means occupied: stop, do not poll or retry. No game launch is needed.

The inventory is built afresh from every actor_visual assignment in the active
overlaid config files (including base/inherited sections), never the old 155-model
catalog. Paths are normalized and resolved case insensitively on Deck/Linux;
ambiguous case names fail. Each requested outfit and all 25 donors must resolve.
The Deck reference is 201 unique bodies with 25 head choices each (201 OGF files,
not 5025); 189 were active, 12 came from archives. These source counts can vary
with the installation. `actor_visuals.txt` records the exact sorted inventory;
use `--expected-list` with a reviewed Deck list for strict composition equality.
Defaults require 201 bodies and 25 choices. A different installation must review
the inventory before explicitly setting --expected-models; count alone cannot
prove equality with the Deck set. Configs that retain obsolete assignments can
produce an explicit count mismatch; investigate the input rather than hiding it.

`sources.json` records every resolved source and hash, missing files, counts and
completion. Missing sources, failed remapping, an unexpected count or mismatched
catalog abort before ZIP publication. A fresh --work prevents stale files masking
failures. Output is dist/0.2.0-local/YaruncleAddons-0.2.0-local.zip, with files.sha256
and SHA256SUMS beside it. package.py validates model child counts and ZIP CRCs.
Repeat builds with identical committed code and inputs produce identical ZIPs.
Install this complete ZIP above the addon source mod on both peers. Do not install
only the script patch. Visual/network acceptance is a separate manual check.

MCM uses one trio_pose page: face, voice, voice_key (C), keybind (End), health_key
(F8). Voice storage remains trio_voice/voice. Face remains visible with Auto when
no generated catalog is present; it becomes functional after the full ZIP loads.
Quick checks: `python3 tests/local_build.py`, `luajit tests/head.lua`, and
`luajit tests/helmet_mcm.lua` from the checkout root.

A real Mac build on 2026-12-21 passed with the stock converter in an isolated
CrossOver prefix: 201 outfit models, 25 head choices, 189 active outfit sources
and 12 archive outfit sources. All 201 generated OGF files matched their catalog
child counts and the fresh config inventory. The ZIP contained matching generated
bytes and invisible.dds, and passed CRC checks (323,276,338 bytes). The earlier
loose-only 48-model result was caused by missing configs.db0, now unpacked first.
No game or MO2 launch was used; visual and network acceptance remain manual.

The actual build command used these variables (keep their values private):

```sh
python3 tools/build_local.py --mo2 "$MO2" --profile "YA 0.2.0 test" \
  --base "$ANOMALY/gamedata" --db "$ANOMALY/db/meshes" \
  --converter "$PRIVATE/converter.exe" --wine "$PRIVATE/wine-private" \
  --winepath "$PRIVATE/winepath-private" --work "$NEW_PRIVATE_OUTPUT" \
  --version 0.2.0
```

For CrossOver, copy converter.exe outside the installed bottle. Use a separate
prefix containing copied registries, cxbottle.conf and drive_c/windows; clone
files with macOS `cp -cR` to avoid sharing writable files. Its dosdevices/c: points
to its own drive_c and z: to /. Do not symlink its Windows tree to the installed
bottle. The two private executable wrappers contain:

```sh
# wine-private (replace PREFIX with the absolute private prefix path)
exec /Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine \
  --bottle "$PREFIX" --no-update "$@"
# winepath-private
exec /Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine \
  --bottle "$PREFIX" --no-update winepath.exe "$@"
```

Run the build via the Mac heavy slot described above with a finite deadline.
The resolver caches directory case lookups and resolved model paths for this
single input snapshot, so repeated donor/body reads do not rescan every mod.
