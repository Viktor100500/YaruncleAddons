# Personal full helmet ZIP (Mac and Steam Deck)

GitHub contains generator code and a placeholder catalog. A normal source ZIP
does not contain the models. Generate a personal ZIP from your licensed GAMMA.
Do not publish generated meshes, extracted archives, reports or personal paths.
The tool reads MO2 and game inputs; it never changes a profile or installed mod.

Use Python 3.9+ with NumPy and Pillow, and Git. Clone this branch and commit any addon changes before
packaging: package.py deliberately packages committed gamedata. Stop MO2 edits
while taking the input snapshot. Supply the same modlist and base on each machine.
MO2 modlist.txt lists highest priority first; overwrite is read before active mods.
The base may be the installed Anomaly/gamedata directory. With --db, the builder
unpacks ../configs/configs.db0 before discovering any actor_visual assignments.
Active configs override that extracted base by relative file name. Without archives,
supply a complete loose/unpacked configs/ base and optionally meshes/.

```sh
python3 tools/build_local.py --mo2 "$MO2" --profile "$PROFILE" \
  --base "$BASE_GAMEDATA" --extracted-configs "$EXTRACTED_CONFIGS" \
  --extracted "$EXTRACTED_ACTORS" \
  --extracted "$EXTRACTED_MESHES" --work "$NEW_PRIVATE_OUTPUT" --version 0.2.0-rc.7 --expected-heads 37 --lua-runner luajit
```

EXTRACTED_CONFIGS contains configs/; each extracted mesh root contains meshes/actors/... . Stock Anomaly archives are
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
`YA_MAC_TRY=1 python3 mac-heavy 7 helmet-test /absolute/build-script`.
Exit 75 means occupied: stop, do not poll or retry. No game launch is needed.

The inventory is built afresh from every actor_visual assignment in the active
overlaid config files (including base/inherited sections), never the old 155-model
catalog. Paths are normalized and resolved case insensitively on Deck/Linux;
ambiguous case names fail. Each requested outfit and all reviewed donors must resolve.
The earlier Deck reference had 201 unique bodies with 25 head choices each;
the current reviewed build has 37 choices (201 OGF files, not one file per pair).
The reference used 189 active bodies and 12 archive bodies. These source counts can vary
with the installation. `actor_visuals.txt` records the exact sorted inventory;
use `--expected-list` with a reviewed Deck list for strict composition equality.
The default requires 201 bodies; the current reviewed donor map determines the head count.
Use --expected-heads only to pin an independently reviewed exact count. A different installation must review
the inventory before explicitly setting --expected-models; count alone cannot
prove equality with the Deck set. Configs that retain obsolete assignments can
produce an explicit count mismatch; investigate the input rather than hiding it.

`sources.json` records every resolved source and hash, missing files, counts and
completion. Missing sources, failed remapping, an unexpected count or mismatched
catalog abort before ZIP publication. A fresh --work prevents stale files masking
failures. Output for the current version is dist/0.2.0-rc.7-local/YaruncleAddons-0.2.0-rc.7-local.zip, with files.sha256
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

For a fresh extraction with the current 37-head map, use these variables
(keep their values private); the cached-extraction example supports the current RC7 build:

```sh
python3 tools/build_local.py --mo2 "$MO2" --profile "YA 0.2.0 test" \
  --base "$ANOMALY/gamedata" --db "$ANOMALY/db/meshes" \
  --converter "$PRIVATE/converter.exe" --wine "$PRIVATE/wine-private" \
  --winepath "$PRIVATE/winepath-private" --work "$NEW_PRIVATE_OUTPUT" \
  --version 0.2.0-rc.7 --expected-heads 37 --lua-runner luajit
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

The all-equipment build reads a fresh inherited LTX inventory from system.ltx,
including active MO2 overrides and DLTX patches. inventory.json records playable
equipment sections, service templates, restrictions and every outfit/helmet pair.
Static eligibility does not establish loot availability or upgrade-time behavior.
No game restrictions are changed: integrated-helmet outfits keep their own model.

Each wearable helmet section must have an explicitly reviewed donor mapping.
Missing sections abort by default. For a deliberately partial local test only,
repeat --allow-unavailable SECTION for the exact full missing set; sources.json
records coverage_complete=false and lists all exclusions. Unknown helmets retain
the original outfit model; no missing helmet is silently replaced by a face.
Donor analogues and limitations are documented in the generator mapping.

The generator also reads nine head textures (textures/act/*.dds) to tint the necks
like the cheeks. They resolve like models: active mods first, then textures/ under
each --extracted ROOT. The results go to textures/trio/face_*.dds of the output.

--extracted-configs ROOT accepts an existing private archive extraction containing
configs/ for fast repeat builds; --extracted ROOT supplies existing meshes/.
Both remain lower priority than installed active mod files. Do not edit the inputs.

--lua-runner luajit is required for full packaging. It runs tests/head_catalog.lua
against the generated catalog and real inventory before writing a ZIP. The test
checks key/apply, every permitted mapped pair, every face for open helmets, body
part visibility, helmet removal, outfit removal and blocked combinations. Shader
API stubs are not engine/animation/network acceptance. Existing tests/head.lua
retain the protocol and avatar ownership regression checks.

Use a separate version such as 0.2.0-rc.7: output is
dist/0.2.0-rc.7-local/YaruncleAddons-0.2.0-rc.7-local.zip, a private test artifact.
Do not overwrite a prior accepted archive or publish game resources.

The source inventory may contain more actor_visual assignments than the playable
equipment list: the reviewed GAMMA snapshot has 161 outfit sections using 155
unique visuals, while all assignments yield 201 generated models (46 extras).
The builder checks the generated section-to-donor map, head order, part counts
and open-face flags independently against the Python donor extraction before
packaging. Real-catalog Lua counters then verify rendering across the item pairs.

Bandana and cloth-mask variants are fitted fabric adaptations on the actor
skeleton, not exact transfers of the standalone item mesh. Their distinct fitted
surfaces use the existing fabric texture; no game resource is embedded in Git.
M50 always uses a full player face under the mask to preserve the back of the head.
Manual visual acceptance must check fit over f07 for steel, exo, ACH-7, GP-10,
M50, PPM-88 and both fabric adaptations, with posture changes and a remote peer.

The complete all-equipment Mac build on 2026-12-22 generated a private rc.5-local
ZIP with 201 OGF files and 37 heads (21 faces, 16 helmet variants for 21 sections).
The fresh inventory has 161 outfit sections, 155 playable body visuals and 3381
allowed outfit/helmet pairs, with no unavailable sections or blocked pairs.
The real-catalog Lua check passed 2,665,491 assertions, including all 3381 pairs,
40,572 open-face cases and 6,762 removal operations. An independent check of the
actual ZIP also passed 71,001 directed same-body transitions over all 3381 pairs,
with 34,370,219 assertions for local, legs and safe-avatar API stubs, open faces
and removal. No game was launched.

The private ZIP is 581,003,493 bytes; SHA256:
`f8289bf99cd85978c732158325e8c1a809d588433b2af2ff1127c8b62d206ff7`.
All 201 source models resolve (189 active, 12 archive); the previous accepted
archive and interrupted work directory remain unchanged.

Automated checks validate the catalog, source identity, preserved body vertices,
weights/materials, skeleton/IK metadata, archive bytes and CRC. Some source body
vertices contain NaN values; preservation checks compare packed vertex bytes
rather than floating-point equality. Preservation does not certify source quality.

Historical RC5 visual findings: the dolg face source lacks the back of the head;
f07 intersects steel, GP-10, PPM-88, ACH-7 and exo helmet geometry. These confirmed
geometry findings are not repaired by catalog/runtime validation. Army2/3/4 shapes
may be bandana ends; without textures they are not confirmed defects. Fabric
variants are adaptations and other donor analogues retain their documented limits.
Gameplay, posture/animation and remote-peer appearance still require acceptance.

RC6 applies donor-local clearance once, before bone transfer, to steel, GP-10,
PPM-88, ACH-7 and exo geometry. Topology, UVs and skin weights are retained.
The Dolg repair closes the original largest 45-vertex rear contour in the same
material part, keeping the original face vertices, UVs and weights byte-identical.
The seam test permits new open edges only below the lower-neck cutoff (-0.075
in donor head coordinates). The new surface uses the existing fabric atlas and
head weights. This is a generated reconstruction, not a new donor. Since version 4
of the helmets that face sits on another soldier's whole head instead (FITS).

For a repeat local build use a fresh --work directory, --version 0.2.0-rc.7,
--expected-models 201 --expected-heads 37 and the configured --lua-runner.
Keep rc.5-local intact. Run python3 tests/helmet_geometry.py for the clearance
fixture.

The complete RC6 Mac ZIP was generated from source commit
`b6ed4ca0090978c9217ce4eafe23fa6a44c6e080` on 2026-12-22. RC6 is a historical
complete verified private archive; the RC5 archive and its results above remain
preserved as history. RC6 contains 201 OGF models, 37 heads and 103 rest poses,
using 189 active and 12 archive body sources. Its inventory retains 161 outfits,
21 helmet sections, 155 playable visuals and 46 discovery-only models.

The RC6 real-catalog Lua check passed all 3381 allowed pairs, 40,572 open-face
cases and 6,762 removals (2,665,491 assertions; no blocked/unavailable pairs).
Independent validation of the actual RC6 ZIP passed 71,001 directed same-body
transitions including self-transitions and 34,370,219 assertions for local,
legs and safe-avatar API stubs. No game was launched.

The private RC6 ZIP is 581,222,543 bytes; SHA256:
`3604abbae663c6978ff0ed1786172f4502ea39ad8a70d57f414ba11c63d75211`.
Postchecks passed exact inventory and source identity, preserved body packed
vertices/weights/triangles and skeleton/IK metadata, ZIP bytes and CRC. Dolg
reconstruction matched expected packed float32 geometry in all 201 models;
the other 55 soldier_b head parts matched the reviewed clearance reference with
zero maximum error. Runtime scripts/configs retain the RC5 behavior.

Single-sided local previews show the repaired rear head without the former
visible mouth/teeth; the original front face is preserved. Angular fabric folds
and a thin crown edge remain. The geometry checks do not establish smoothness,
animated clearance or in-game appearance. Army2/3/4 shapes and documented donor
analogue limitations still require visual review. Gameplay, posture/animation
and remote-peer appearance remain manual acceptance steps. Only source, tests
and instructions are published; the generated ZIP stays private.


RC7 preserves a reviewed native skin/cloth head (including trenchcoat hoods and
masks) when no helmet is equipped, even with an explicit MCM face selection.
The wire key is unchanged. Hard helmets and sealed assemblies retain the chosen
face policy; unknown helmets and externally owned visuals still fail closed.
Helmet/outfit removal and actor/legs shader resets are covered by API stubs.

Each generated body receives a separate opaque, closed cloth collar bound to
neck/head bones. The catalog marks collar=true; original skin-neck parts are
hidden with either a face or this collar. Older catalogs without that flag keep
the RC6 closed-helmet behavior. Original retained body vertices are not moved.
The steel donor's verified disconnected neck fragment is removed independently
of its helmet and straps. Collar topology, outward winding, skin weights and
radial opacity are checked without game resources by tests/helmet_neck.py.

RC7 reduces the ecologist SSP-99 assembly about its cranial centre and raises
PPM-88 and M50 in donor head coordinates. GP5 receives a native canister from a
compatible GP5 donor with reviewed topology, alignment and head binding. The
required donor is actors/stalker_neutral/stalker_neutral2c_gp5_w_filter,
material gasmask01 (175 vertices, 228 triangles). It must resolve from the
active profile or supplied source roots; missing input aborts with the donor
path instead of publishing an empty valve. Keep the continuous SSP-99 donor
cloth through the head/neck seam before fitting at 90%; clip after fitting and
continue the hem through three tapered fabric rows into the opaque body collar.
Interpolated UVs and head/neck skin weights follow the continuous cloth. These
are generated adaptations; fit, textures, posture and remote-peer appearance
remain manual acceptance steps. Run python3 tests/helmet_geometry.py and,
optionally, --gp5-donor PATH with the private compatible canister source.
Use a fresh --work, --version 0.2.0-rc.7, --expected-models 201 and
--expected-heads 37. Preserve the historical RC5 and RC6 archives.
Earlier RC5 and RC6 counters remain historical.


The complete RC7 Mac ZIP was generated on 2026-12-22 from source commit
`73d6261dc2790502b4f05623ab49bed0181370a3`. It contains 201 OGF models,
37 heads, 103 rest poses, 161 outfits and 21 helmet sections. Real-catalog Lua
passed 2,714,684 assertions: 3381 allowed pairs, 40,572 open-face cases and
6,762 removals, with no blocked or unavailable pairs. The final actual-ZIP audit
passed all 3381 playable pairs and 4221 model/helmet pairs, 6030 static collar
projection samples, original packed body/skeleton preservation, donor UV/weights,
archive manifest/SHA/CRC and the exact runtime/catalog semantic comparison.
The accepted runtime fixture covers 71,001 directed transitions and 38,337,044
assertions; the final ZIP matches its tested runtime and semantic catalog exactly.

The lower SSP-99 visor receives a closed internal cloth insert (170 vertices,
336 triangles), retaining the existing continuous cloth and three tapered rows.
It samples one opaque fabric atlas position, UV (0.52, 0.65), so its texture is
plain rather than a reconstructed detailed surface. Static reviewed images and
geometry checks do not prove animated clearance, texture/alpha behavior in the
engine, every camera angle, gameplay or remote-peer appearance. No game was
launched. Only source, tests and instructions are published; this ZIP is private.

The final private RC7 ZIP is 584,851,610 bytes; SHA256:
`c26f5c88e5132ff13fabca02b7b958178c2c94d1986fd39e7746eb6cb86c393c`.
The earlier pre-visor RC7 ZIP and historical RC5/RC6 artifacts remain preserved.
