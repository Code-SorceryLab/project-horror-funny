# Puppet Combo deep dive: design rules for OTU Closed House

Research pass, 2026-12-18. Scope: Puppet Combo (Ben Cocuzza, not "Cockerham" [24][25]), its Torture Star Video label, and briefly Chilla's Art. Principles only; we copy no assets, logos, UI layouts or text.

- Numbered citations map to URLs at the end. "Unconfirmed" means no fetched source states it.
- No source gives frame timings, turn rates, UI colours or fonts. Numbers marked **(target)** are OTU design targets, not Puppet Combo measurements.
- Night at the Gates of Hell is by Jordan King and Henry Hoare, published by Torture Star Video, not by Puppet Combo [18][28].

## 1. Jumpscares and deaths

**What the sources show**

- **Nun Massacre.** A barbed-wire death does not cut to game over: you flail, the nun rises slowly into view and stares, then stabs [3]. Her motion detector reads only movement, so she can stand still mid-room; you open the door, lock eyes, she charges [4]. Deaths cost a life; no saves [4].
- **Murder House.** The Easter Ripper can burst through any door. About three hits trigger a varying death cutscene, after which the 2020 PC build closed the app [6]; Switch returned to the main menu [8]. Hiding can fail: you find him beside you, staring, before he drags you out [6]. Key moments split the screen into several angles [7]. Saves cost limited pencils [10].
- **Stay Out of the House (SOOTH).** Capture is not game over: you wake caged the next day, the house gains cameras and traps, and day three ends badly [14][16]. You can lose your inventory [15].
- **Night at the Gates of Hell.** One hit plays an automatic death sequence, then an instant reset to moments earlier with no loading [17]. Its jumpscares read as purposeful, not cheap [17].
- **The Glass Staircase.** Each day a mundane chore becomes a scary sequence ending in a jump scare [20].
- **Christmas Massacre.** Getting caught restarts a short section instantly [19].
- **Power Drill Massacre.** The killer appears when you hit a dead end, by design: Cocuzza finds a stalker who waits for your vulnerable moment the scariest thing [2]. SVG credits it with some of gaming's best jump scares [23].
- **Feed Me Billy.** First-person tone piece through a clown mask [23]; scare staging unconfirmed.

Cocuzza's method: let the player clear a room and relax, then send a scripted threat through the door [1].

**Beyond loudness:** a held, silent look at the killer before the attack [3][4][6]; placement after a safe beat [1][20]; real cost (limited saves, lost day, new traps) [6][14]; varied death scenes [6]. Murder House was praised for placing scares more precisely than earlier games' shrill chase noise [6].

**Unconfirmed:** pre-scare silence or cues in Puppet Combo games, hold durations, game-over text and colour.

## 2. Controls and movement feel

**Camera and control scheme per game**

- **Murder House.** Tank controls with fixed cinematic angles, built for a controller. The Steam page warns players who dislike tank controls [10]. A first-person camera is in the menu [7]. Cocuzza calls the fixed cameras the "Silent Hill Camera" [6]. Running drains a stamina bar [6].
- **Babysitter Bloodbath.** Defaults to tank controls with fixed cameras, plus third-person and first-person modes. Cocuzza prefers fixed cameras with tank controls, but gives each mode its own work rather than bolting it on [2].
- **The Glass Staircase.** Tank controls with a sensitivity setting [20].
- **Nun Massacre.** First person [3], with stamina management [23].
- **SOOTH.** First person, with an FOV slider [13].

**What players praise and complain about**

- Praise: imprecise tank movement adds panic in a chase [7], and clumsy controls add intensity [9].
- Murder House complaints: on a D-pad the tank controls snag on walls and get you killed, and sometimes the camera stays put while you walk off into a dark hallway [8].
- SOOTH complaint: looking around feels sluggish, and there is no setting to change it [14].
- Babysitter Bloodbath complaint: SVG calls its controls plodding [23].

**Numbers:** turn rates, speeds and any quick turn are unconfirmed. Values in an early build: turn 150°/s, walk 0.92 m/s, run 2.3 m/s, back 0.55 m/s.

## 3. Inventory and item UI

**How the games handle inventory**

- **Nun Massacre.** The item screen closely resembles Silent Hill's, with a hard limit of three items [4]. The health display resembles the PS1 Resident Evil one [3].
- **SOOTH.** Five slots, raised to eight once you find a backpack. Items go on hotkeys, and players must guess what to drop; dropping a key item means backtracking past the killer [15]. Utility tools such as the light meter and motion detector take up slots [14].
- **Murder House.** Items are keys, weapons and pencils (the save tokens) [11]. When Emma examines something, she gives a voiced inner monologue [6].
- **Night at the Gates of Hell.** Kitchen knives act as escape tokens, up to three at a time. You cannot pick anything up while a weapon is drawn [17].

**Pickup signals:** SOOTH items glitter, but unreliably, causing pixel hunts, so players depend on the glint [15]. Chilla's Art items glow yellow [26]. Murder House doors blend into walls and get missed [6].

**Unconfirmed:** fonts, colours, whether items rotate in the menu, and any sound when the menu opens or closes.

## 4. Tutorials and onboarding

**What works**

- **SOOTH.** Night Shift is a prologue where you work a gas-station counter. It is where you learn the controls and mechanics before the main game [14], and it sets a baseline of suspense first [16]. Chapters can be replayed from the menu [14].
- **Christmas Massacre.** A brief prologue teaches crouching and using shadows. A fail there only restarts a short section [19].
- **Murder House.** After a short prologue, it lets you learn the house layout before the killer appears [9]. The light shifts from blue evening to yellow dusk as a warning that night is coming [12].
- **Babysitter Bloodbath.** Built in two acts: chores and exploring first, then the chase [2]. Its CD-ROM edition ships a 10-page manual [22].

**What fails:** SOOTH never explains its inventory puzzles or which item is needed next [15]; a Murder House reviewer wanted a nudge in one or two spots [6]; a Power Drill Massacre buyer asked how to play at all [21].

**Unconfirmed:** on-screen control prompts in any Puppet Combo game.

## 5. Menus, title screens and logos

**Logos and boot**

- Puppet Combo uses short animated logo stings in an 80s computer-graphics style [24]. They are framed 4:3, carry a VHS effect and play a synth cue; one variant is silent, and some games have no logo at all [24].
- The principle to take is a short, era-styled sting. Do not copy its imagery.
- Murder House boots like an old VHS tape starting [6].
- Doors play an RE-style transition: the door on black, with a creak [7][11]. The animations run long [6].

**Settings menus offer:** VHS, black-and-white or PSX image modes (Nun Massacre) [5]; filters with an off switch plus FOV (SOOTH) [13]; filter combinations, a clean image and tank sensitivity (Glass Staircase) [20]; a CRT filter that can be disabled or strengthened (Gates of Hell) [17]; first-person and filters (Murder House) [7]. SOOTH's heaviest VHS mode makes text unreadable [16]. Volume sliders: unconfirmed.

## 6. Environment dread

**What makes rooms feel wrong**

- **Faces that never resolve.** Low-poly faces never come into focus and textures are flat, so imagination fills the gaps [7]. Night at the Gates of Hell puts digitised photo faces on deformed bodies [17].
- **A killer who reads at a glance.** The Easter Ripper's purple rabbit suit and sickle form an iconic silhouette [25].
- **Systemic threats in SOOTH:** a wheelchair grandmother screams to summon the killer, who wrecks hiding spots if he finds her body [14]; cameras raise alarms and he lays bear traps [16]; a mutant baby in the vents sometimes only watches and follows [14].
- **Lighting.** Murder House changes the light before the killing starts [12]. The Glass Staircase uses candles and a chest flashlight that throws shadows [20].
- **Chilla's Art.** Its dread comes from ordinary night-shift work going wrong [26][27].

**Mistakes to avoid**

- Nun Massacre is full of doors that never open. They annoy players and break immersion [4].
- Murder House doors blend into the walls [6].

**Unconfirmed:** use of mannequins, TVs or written signs.

## 7. Audio

**Method**

- Cocuzza lists the scary sounds for each setting, puts a sound on everything, and leans on dissonance [2].

**Exploration**

- **Murder House.** Discordant 80s synth over a near-constant hum, with ear-splitting incidental hits [7]; industrial noise ramps toward something like screaming, and deliberately poor audio quality adds unease [9]. Fully voice-acted [6][23].
- **Power Drill Massacre.** Opens on the echo of a drill in the distance [21].
- **SOOTH.** You can hear the killer screaming in frustration rooms away [15].

**Proximity cues**

- In Nun Massacre, VHS tracking noise signals nearby danger, much like Silent Hill's radio [3].
- SOOTH's static cue sometimes fired or stayed on with no killer present, which undermined trust [15].

**Chase**

- Power Drill Massacre's shrill chase cacophony was criticised as obnoxious [6].
- Night at the Gates of Hell plays enemy sounds at full volume with no distance falloff, so they seem right beside you [17].

**Silence (Chilla's Art)**

- Some sounds are much louder than others [26].
- Peak suspense comes when all background noise drops out except footsteps [26].

**Unconfirmed:** voice processing (radio or tape EQ).

## Rules for OTU Closed House

Numbers are targets for OTU unless a source is cited for them.

1. **Cue before each scripted scare.** 1.0–1.5 s before it, duck music and ambience by at least 18 dB, leaving only footsteps and room tone (target; Chilla's Art silence [26]).
2. **Hold the look.** The professor is shown standing still, facing camera, for 0.6–1.0 s before he moves or any strobe fires (target; [3][4][6]).
3. **Hard-cut to a dedicated close-up camera for the hit.** FOV 35° or less, held 0.4–0.8 s. The strobe is an accent: 6 frames at most at 60 fps, and shake lasts no longer than 0.3 s (target; multi-angle cuts [7]).
4. **One sting, not a siren.** A single scream or tape-tear peaking near −3 dBFS and lasting 1.5 s at most, then back to room tone. No high-pitched loop longer than 2 s (target; [6]).
5. **Space the scares.** At least 90 s and one room change between scripted scares, and no more than one per room (target; [6][9]).
6. **Scare after safety.** At least one scare fires within 10 s of a solved puzzle, or of entering a room the player has already cleared (target; [1][20]).
7. **Deaths take time.** Play a 1.5–2.5 s grab with the professor's face in frame, then the game-over screen. Make at least two death variants (target; [3][6]).
8. **Retry in 3 s or less** from an autosave taken just before the encounter, behind a tape-rewind effect. Never close the app (target; [17], and the reaction to Murder House [6][8]).
9. **Make the camcorder an honest proximity cue.** Tracking static fades in only within 8 m of the professor. Test: zero static when he is farther away (target; [3][15]).
10. **Make the professor audible at range.** His idle and footstep sound carries two rooms, so players can plan (target; [15][21]).
11. **Tank feel.** Turn 150–180°/s, walk about 1.0 m/s, run 2.3 m/s with a visible stamina bar. Shift+S does a 180° quick turn in 0.35 s (target; stamina [6]; quick turn unconfirmed in Puppet Combo games).
12. **No wall snagging.** Holding W into a wall at 45° keeps the player sliding along it, never dead-stopped (target; [8]).
13. **No lost player.** In every camera the player stays in frame at 5% of screen height or more. A camera never holds on an empty corridor for more than 0.5 s (target; [8]).
14. **Door re-entry guard.** After a door transition, place the player at least 1.0 m past the far trigger, facing away from the door. Disarm door triggers for 0.75 s and require a fresh interact press. This fixes being sent back through the door after the stair cutscene (target; door transitions [7][11]).
15. **Pickup glint.** Every pickup gets an additive warm-yellow (#FFD34D) glint pulsing every 0.8 s, visible from every camera that frames it, and it is removed on pickup. Test: in each camera, visible glints = pickups in view (target; [15][26]).
16. **No fake openable doors.** Every door that looks openable either opens or plays a "locked" line and sound. Real exits get a lit frame (target; [4][6]).
17. **Inventory screen.** Pauses the game and shows the selected item as a 3D model rotating once per 6 s, its name and a one-line description, all 10 slots (empty ones as dim frames) and the status line. Open and close sounds are distinct, 0.3 s or shorter (target; Silent Hill-like screen [4]; tight caps [4][15]).
18. **Readable text.** All UI text is off-white (#EDEDED) with a 2 px black outline or a 60% black backing panel, at least 24 px at 1080p. No black text anywhere. The VHS filter never touches UI text (target; [16]).
19. **Safe prologue.** A threat-free opening of 2–3 minutes (closing up a campus lab) makes the player use W/S, A/D, Shift, interact, keys 1–0 and the camcorder at least once each. The professor cannot appear before then (target; [14][19][9]).
20. **First-use prompts.** Each verb gets a one-line prompt the first time it is needed, and never again. The terminal puzzle shows its goal and controls on its own screen (target; failure cases [15][6]).
21. **Telegraph the turn.** Shift the ambient light toward night and drop the ambience at least 30 s before the professor's first appearance (target; [12]).
22. **Logo sting.** An original OTU logo sting of 4 s or less: 4:3, with VHS tracking and a synth hit. Skippable after the first boot (target; principle from [24]).
23. **Settings menu:** master, music, SFX and voice volume; VHS filter 0–100%; brightness; turn speed 90–240°/s; strobe and flash reduction; subtitles (target; [5][13][17][20]).
24. **Examine lines.** Every key item and examinable object gets a one-line inner-monologue voice line. Use placeholder TTS until it is recorded (target; [6]).

## Sources

1. https://bloody-disgusting.com/interviews/3639670/interview-love-slashers-vhs-survival-horror-fuels-work-developer-puppet-combo/
2. https://www.gamespew.com/2018/04/puppet-combo-interview/
3. https://nintendoworldreport.com/review/60051/nun-massacre-switch-review
4. https://nichegamer.com/reviews/nun-massacre-review/
5. https://puppetcombo.itch.io/nun-massacre
6. https://www.dreadcentral.com/reviews/479968/murder-house-review-puppet-combo-still-killin-it-2/
7. https://kotaku.com/murder-house-is-everything-terrifying-about-low-poly-ho-1847950021
8. https://nintendoworldreport.com/review/58734/murder-house-switch-review
9. https://horrorobsessive.com/2020/10/26/puppet-combos-murder-house-brings-disturbing-vhs-horror-to-steam/
10. https://store.steampowered.com/app/1064460/Murder_House/
11. https://en.wikipedia.org/wiki/Murder_House_(video_game)
12. https://goombastomp.com/murder-house-game-blends-horror-with-the-easter-bunny/
13. https://bloody-disgusting.com/video-games/3766334/stay-out-of-the-house-review-why-the-retro-slasher-is-puppet-combos-best-game-to-date/
14. https://nichegamer.com/reviews/stay-out-of-the-house-review/
15. https://horrorobsessive.com/2022/10/17/stay-out-of-the-house-is-a-frustrating-nightmare/
16. https://web.archive.org/web/20250119145213/https://www.destructoid.com/reviews/review-stay-out-of-the-house-puppet-combo-pc-lofi-horror/
17. https://www.grimoireofhorror.com/the-banshee/night-at-the-gates-of-hell-2022-game-review/
18. https://www.dreadcentral.com/reviews/489723/night-at-the-gates-of-hell-review-giallo-jordan-strikes-again/
19. https://bloody-disgusting.com/video-games/3696351/review-puppet-combos-christmas-massacre-makes-scuzzy-festive-slasher-demented-score-attack-game/
20. https://nichegamer.com/reviews/the-glass-staircase-review/
21. https://puppetcombo.itch.io/pdm
22. https://puppetcombo.itch.io/babysitter-bloodbath
23. https://www.svg.com/650056/every-puppet-combo-game-ranked-worst-to-best/
24. https://www.avid.wiki/Puppet_Combo
25. https://www.dreadcentral.com/editorials/492858/monster-mania-the-iconography-of-puppet-combo-games/
26. https://foothilldragonpress.org/277753/a-latest/chillas-art-a-rising-duo-of-indie-horror-games/
27. https://mezha.ua/en/articles/vhs-gorori-310868/amp/
28. https://en.wikipedia.org/wiki/Puppet_Combo
