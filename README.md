# Pixel Polo: Water Polo Dynasty

Retro-style college water polo. Take a program from the bottom of the conference to a national
title: you run the program, and you play every attack.

**▶ Play it in your browser: https://lbaumann8.github.io/pixel-polo-game/**

No install needed. It runs on desktop browsers and on phones (best in landscape).

![Pixel Polo](web/icon-192.png)

## How to play

The game is built for touch. In a desktop browser **the mouse acts as your finger**: click to
tap, click and drag to swipe.

**On attack** (you play every possession)

| Action | Control |
| --- | --- |
| Pass | Tap a teammate. Tap open water to pass to that spot. |
| Shoot | Use the **shooting stick** on the left: drag its knob back for power, up to aim low, down to aim high, then let go. |
| Call a play | Tap **DRIVE▾** (on top of the shooting stick) and pick LEFT, MIDDLE or RIGHT. That player drives at the goal. |

**On defense** you're the goalkeeper. When their shooter winds up, tap the top, middle or bottom
of your goal to dive that way. Timing matters as much as direction: too early or too late and it
goes in. Before their attack you can also pick your defensive formation.

**Keyboard (optional):** `Esc` closes most pop-ups. `Enter` / `Space` move through tutorial
cards. A built-in tutorial runs at the start of every new career.

## Features

- **Play every possession:** pass, shoot, call drives, pick your defensive formation, and make
  every save as the keeper.
- **Water polo rules:** shot clock, counterattacks, exclusions, penalties and shootouts.
- **Build a dynasty:** coach one of 30 fictional college programs across 5 conferences, and climb
  the Road to Glory to unlock bigger schools.
- **Run the program:** recruiting, training, player development, coaching, scouting and
  facilities.
- **Seasons that matter:** conference tournaments, a weekly national Top 20, championships,
  awards, record books and a trophy room.
- **Short games:** 2 to 5 minute quarters. Your career saves as you go (in the browser, saves are
  kept in that browser's local storage).
- **Pixel art:** a 480×270 canvas, scaled with nearest-neighbour filtering so pixels stay crisp.

## Technologies

- [Godot Engine 4.7.2](https://godotengine.org/) with GDScript, using the GL Compatibility renderer
- Web export: WebAssembly + WebGL 2, single-threaded (no special server headers required)
- GitHub Actions + GitHub Pages for the live build
- Native extras that are **not** part of the web build: iOS/Android exports, Bluetooth plugins
  (`plugins/`), and an optional online multiplayer relay on Cloudflare Workers (`relay/`)

## Run it locally

You need **Godot 4.7.2** ([download](https://godotengine.org/download/archive/4.7.2-stable/)).

```bash
git clone https://github.com/lbaumann8/pixel-polo-game.git
cd pixel-polo-game

# Play from the editor / desktop
godot --path game

# Run the headless test suite (exits 1 on failure)
godot --headless --path game -- --test all
```

### Build the web version yourself

Install the Godot 4.7.2 export templates (Editor → Manage Export Templates), then:

```bash
GODOT=/path/to/godot tools/export_web.sh   # writes build/web/
cd build/web && python3 -m http.server 8000  # open http://localhost:8000
```

Browsers won't load the game from `file://`, so serve it over HTTP as shown.

## Deployment

Every push to `main` runs [.github/workflows/deploy-pages.yml](.github/workflows/deploy-pages.yml).
It downloads Godot 4.7.2, exports the **Web** preset with `tools/export_web.sh`, and publishes the
result to GitHub Pages. You can also start it by hand from the repo's **Actions** tab (**Run
workflow**).

## Project layout

```
game/              the Godot project (project.godot, src/, assets/, locale/, tests/)
web/               web app manifest + icons copied into the web build
tools/             build, export and asset scripts
docs/              DESIGN.md (detailed design notes and the full test list), SPEC.md
app_store_release/ iOS App Store release notes and checklists
plugins/, relay/   Bluetooth plugins and the online multiplayer relay (native builds only)
```

For an in-depth look at the game's mechanics and code, see [docs/DESIGN.md](docs/DESIGN.md).

All schools and players in the game are fictional.
