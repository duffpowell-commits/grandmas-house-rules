# The Winter We Keep

Godot 4.8 / GDScript. The source is public; this build has not been released or entered in a jam. Keep the original repository and application identifiers for save compatibility.

## Play
Select Play Ladder or Daily. Use WASD, arrows, D-pad or the left stick on screen to face and move. A (J, Z or Space) throws on release. Hold for greater size, speed, range and damage. B (K or X) rolls in your facing direction and cancels a charge. Enter advances cards, Tab selects daily or replay. Cards show the opponent perk and the rule shared by both players. Ice is the blue disk. Snowbanks block both players and shots unless No Hiding is active.

Little Cousin, Big Brother, Dad, Mom and Grandma each have one perk. The regular ladder starts with Slushy Snow, then samples four more rules without replacement. The three yards rotate in order. Both orientations preserve the same 358 by 520 playfield and simulation. A shared transform maps pointer and artwork positions.

## Local scores
Each win gives 1000 points plus remaining HP rounded up and one point per whole second saved against 120 seconds. One win earns bronze, three silver and five gold. Results save after each win and at elimination. Continue resumes the next opponent after a reload. Starting another run replaces the single checkpoint. Defeat and completing the cup clear it. A daily checkpoint expires when the UTC date changes, while an in-session retry retains its original day. Offline daily v1 uses the device UTC date. Replay retains the selected daily across midnight. Enter again from the menu to get a new daily. Versioned high scores live in user:// via replay.gd. Browser storage depends on site and browser settings. No leaderboard or network service.

## Build and verify
Use Godot 4.8 stable plus matching non-threaded Web templates. From the project root run

    godot --headless --editor --quit
    godot --headless --quit-after 10
    godot --headless --script tests/smoke.gd
    mkdir -p build/web
    godot --headless --export-release Web build/web/index.html
    python3 -m http.server --bind 127.0.0.1 --directory build/web 8080

Visit http://127.0.0.1:8080/ locally. The smoke scene disables score writes. It tests real rival hits and a controlled close-range player path through all five rounds. It does not establish balance, real-device playability or cross-browser storage. See SOURCES.md for credits and SOURCE.sha256 for file hashes.

## Private grouped correction
The rival now approaches, plants, charges visibly toward a target power and recovers after releasing. Quick Hands accelerates the same timed charge for both sides. Later rounds have shorter pauses. Each approaching shot gets one roll decision when the rival is free to react. Both fighters coast on center ice. Button hit tests read the actual atlas opacity. The in-game backyard overlay draws nearby snow over the three color blocks in the source background. All original art files remain unchanged.

The accompanying private evidence ZIP includes a normal-input touch driver, a separate cold-profile exercise and browser captures. Run these only with an isolated profile. The smoke suite in this repository never writes progress.

## Dec 29 private jam polish

The original music starts on first tap/key; the title menu Sound toggle (or M on the keyboard) mutes music and all effects and remembers the setting separately from score/Continue data. Sound pauses when the player leaves the game (another tab, a locked phone) and resumes on return. A release snaps toward the rival only within 23 degrees of facing, and the gold aim arrow previews that snap; movement, rolling, wind and cover still work the same. The existing stick and two action badges have larger touch footprints in portrait and landscape. Result copy and rule/perk cards use ordinary words without changing their data. See SOURCES.md for original audio and AI disclosure.

Rebuild the procedural audio only if necessary: `python3 tools/generate_audio.py` (Python, NumPy, FFmpeg). The rendered clips are committed, so Godot builds do not require the generator.
