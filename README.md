# MAHADEV CRICKET 3D

A 3D cricket game for Windows PC, made in Godot 4.8.
Bat, bowl and field with 3D players in a full stadium. Play T10, T20, ODI, a
short Test, tournaments and a career.

## Run the game

1. Double-click `Play_Mahadev_Cricket_3D.bat` (it uses the Godot 4.8 editor on this PC).
2. Or open this folder in the Godot 4.8 editor and press F5.

The game starts on the main menu with a live 3D stadium behind it.

## Controls

| Action | Keys |
| --- | --- |
| Bat: cover drive | 1 |
| Bat: straight drive | 2 |
| Bat: pull / hook | 3 |
| Bat: cut | 4 |
| Bat: sweep | 5 |
| Bat: reverse sweep | 6 |
| Bat: defend | 7 |
| Bat: lofted shot | 8 |
| Aim the shot | Mouse left / right, or A / D |
| Bowl: line | A / D |
| Bowl: length | W / S |
| Bowl: type | 1 fast, 2 medium, 3 swing, 4 reverse swing, 5 off spin, 6 leg spin, 7 googly, 8 yorker, 9 bouncer, 0 slower ball |
| Bowl / release | Space |
| Camera | C |
| Pause | Escape |

Put the ball in the green part of the timing bar when you bowl.
When you bat, press a shot key as the ball reaches the bat.

## What is in the game

- Six stadiums with different pitches, stands, animated crowd, advertising boards,
  floodlights, pavilion, big screen, day, evening and night, four weather options.
- 3D players with faces, helmets, pads, gloves and bats. Each player has a jointed
  body with animations for walking, running, batting shots, bowling, catching,
  diving, throwing and celebrating.
- Batting: 8 shot types, aim, timing, edges, miss, bowled, caught, LBW, stumped.
  Each shot has real footwork: the front foot goes to the pitch for a drive,
  the back foot goes deep for a cut or pull. The batter steps out of the crease.
- Bowling: fast, medium, swing, reverse swing, off spin, leg spin, googly, yorker,
  bouncer, slower ball. Line, length, release timing, wides and no balls. The
  bowler jumps into the delivery stride and the ball starts in his hand.
- Fielding AI: nine fielders chase the ball, catch, dive, collect and throw. A
  catch needs the ball inside the fielder's reach, a high ball needs a jump, and
  a hard chance can be dropped ("DROPPED!") and the ball stays live.
- Batters run between the wickets while the ball is live, and a run-out catches
  them short of the crease.
- Nine cameras set like TV coverage and player eye views: broadcast from behind
  the bowler with a long lens, batter's eye view, over-the-shoulder bowling view,
  ball chase, a low shot camera that zooms with the ball, close catch camera,
  close stumps camera for a run-out, rope-level camera for a four or six, and a
  low replay camera. The game cuts to the close camera by itself for each event,
  and the capture run cycles through all nine.
- The batter stands upright, slightly side-on, with both hands on the bat and
  the bat straight down near the ground, as a real batter waits for the ball.
- Full rules: overs, wickets, extras, free hit, powerplay, innings, target,
  fours, sixes, bat and bowl scorecards, match summary.
- Ten international teams with fictional players and abilities.
- Modes: Quick Match, T10, T20, ODI, Test, World Cup, Tournament, Career, Practice.
- Settings for graphics, crowd, shadows, sound and difficulty, saved to disk.

## Project layout

```
project.godot            game settings and input map
scenes/Main.tscn         main menu with 3D stadium
scenes/Match.tscn        the match scene
scripts/game_data.gd     teams, players, stadiums, modes, settings
scripts/stadium_builder.gd  full stadium, crowd, floodlights, weather
scripts/character_builder.gd 3D player models with jointed body
scripts/animation_lib.gd 26 keyframed animation clips
scripts/player_actor.gd  player movement and animation control
scripts/ball.gd          ball physics, bounce, swing, trail
scripts/camera_rig.gd    six realistic camera modes
scripts/match_rules.gd   cricket rules engine (tested)
scripts/match_manager.gd batting, bowling, fielding, match flow
scripts/hud.gd           scoreboard, meters, commentary, summary
scripts/audio_bank.gd    synthesized bat, ball, crowd, stumps and voice sounds
scripts/dls.gd           Duckworth-Lewis-Stern rain rule table and maths
tests/rules_test.gd      headless rules test (all pass)
tests/dls_test.gd        headless DLS rain rule test (all pass)
tests/voice_test.gd      headless voice commentary test (all pass)
```

## Notes and limits

- All players, teams and badges are fictional. No licensed names or logos are used.
- The graphics are optimized for this PC (Intel GPU, 4 GB RAM). The default
  "Medium" setting uses a 0.86 render scale and no sun shadows. Choose "High" for
  shadows if your PC runs fast enough.
- Sound is synthesized in code. Voice commentary is also made in code: a
  small formant speech synth speaks the commentary line. Turn it off with the
  "Voice commentary" switch in Settings. Scores and over counts are spoken in
  words ("24/0" is "twenty four for zero"), player names are spoken in full,
  and a dot ball uses a short line.
- Fielding: the two nearest fielders chase the ball (one cuts it off, one covers
  the stumps) and the throw goes to the nearer end. The ball then flies through
  the air to the stumps, and the runs are judged only after it lands. A good
  throw saves a run, a wide throw costs one extra run ("OVERTHROW!"). A throw
  that hits the stumps can also run a batter out: a long, fast, accurate throw
  has the best chance, and the run-out gets "RUN OUT!" on screen. The maths
  lives in `scripts/fielding_ai.gd`. `--debug-match` prints
  `THROW START` and `THROW LANDED` lines, with the run-out chance.
- Camera capture helpers for checking views: `--capture` cycles all nine
  cameras and saves 14 frames, `--capture-four` saves one frame at a four, and
  `--capture-boundary` saves one frame at a six, then quits.
- Fielding test: `tests/fielding_test.gd` (headless, prints `FIELDING_TESTS_OK`).
- Test matches are a short 4-innings format with an aggregate result. DLS is not
  used in Test matches.
- A tie in a limited-overs match goes to a Super Over. Up to three Super Overs
  are played; if it is still tied, the match is called tied.
- Rain rule: the ICC Duckworth-Lewis-Stern Standard Edition table gives a revised
  target when rain cuts the chase, either before it starts or in the middle of it.
  Rain can come in the weather "Drizzle" and "Overcast". Test matches ignore it.
- Fielders use simple ball-chasing movement, not NavigationAgent3D pathfinding.

## Tests

```
"C:\Users\mahad\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path . --script tests/rules_test.gd
"C:\Users\mahad\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path . --script tests/dls_test.gd
"C:\Users\mahad\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path . --script tests/voice_test.gd
```

To see the spoken lines in a headless match log, add `--debug-voice` after `--`.
