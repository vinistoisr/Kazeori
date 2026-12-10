# Kazeori (風折)

A pen-first paper-airplane puzzle for the **reMarkable 2** e-ink tablet. You don't steer the plane. You draw the wind.

Sketch sumi-ink strokes across a washi-paper sheet and the plane rides them like rails: ramps, hairpins, even full loop-the-loops. Thread it through origami stars and into the ensō ring, using as little ink as you can. Native Qt 6 / QML, offline, no cloud, launched by opening a document in *My files*.

<p align="center">
  <img src="docs/demo.gif" width="45%" alt="Kazeori demo: drawing wind strokes, the plane threading a ring and tearing through a shoji screen" />
</p>

<details>
<summary>More screenshots (drawing wind, shredding the shoji, win card)</summary>
<p align="center">
  <img src="docs/gameplay.png" width="31%" alt="Sheet I: a wind stroke and the live dotted preview" />
  <img src="docs/shred.png" width="31%" alt="Sheet II: a firm stroke aimed at the shoji screen" />
  <img src="docs/win.png" width="31%" alt="Win card with star rating" />
</p>
</details>

> Images are captures of the real app running on a PC (offscreen Qt render with simulated pen input), not photos of the tablet. On the device the e-ink panel refreshes more slowly and in partial updates.

> **Status:** an experiment, not a finished game. Works on the author's reMarkable 2 with a Marker Plus. Other models and firmware versions are untested. Independent open-source project, not affiliated with reMarkable AS.

## How it plays

- **Draw wind.** Each stroke becomes an airflow rail the plane follows while it is in the ink and glides off when it leaves. Pen **pressure** sets the strength (light = gentle breeze, firm = gale) and how much ink the stroke costs.
- **Throw the plane.** Pull the paper airplane back like a slingshot to set angle and speed, then let go. Or tap **Throw** to reuse your last aim.
- **Keep drawing mid-flight.** You can brush wind under the plane while it is flying.
- **Draw a circle** to conjure a rising updraft.
- **Flip the stylus** (Marker Plus eraser end) to erase strokes.
- **Ink is limited.** Each sheet has a par mark on the ink bar for the 3-star rating.
- **Two folds:** *Glider* (floaty) and *Dart* (fast, punches through paper).

### World pieces

Tear through shoji paper at speed (`SHRED!`), snip lantern cords (`SNIP!`), ring temple bells to open gates, thread boost hoops, bounce off silk canopies, ride incense thermals and fan crosswinds, collect origami stars (they refill ink).

12 hand-built sheets, from *I. First Flight* to *XII. Origami Toybox* (unlimited-ink sandbox). Progress is saved on the tablet in `/home/root/kazeori/save.ini`.

## Install on reMarkable 2

Same zero-SDK approach as [ReSmushAble](https://github.com/vinistoisr/ReSmushAble): Qt 6 `epaper` backend already on the tablet, a tiny ARMv7 launcher cross-compiled with Zig.

### Prerequisites
- reMarkable 2 over USB with Developer Mode / SSH enabled (default `root@10.11.99.1`).
- On your computer: [`uv`](https://docs.astral.sh/uv/) (fetches Zig as the cross-compiler), `node`, `ssh`, `scp`.

### 1. Build and deploy

```sh
git clone https://github.com/vinistoisr/Kazeori.git
cd Kazeori
./deploy.sh root@10.11.99.1     # or just ./deploy.sh with a "Host remarkable" ssh alias
```

This compiles the launcher, pen bridge, tap helper and watcher, runs the physics tests, copies everything to `/home/root/kazeori`, and enables `kazeori-watcher.service`.

### 2. Upload the launch document (one time)

Enable **Settings > Storage > USB web interface** on the tablet, then:

```sh
curl -F "file=@Kazeori.pdf;type=application/pdf" http://10.11.99.1/upload
```

Open **Kazeori** in *My files*. After a few seconds the app takes over the screen. Tap **Exit** to go back to your notes. It also exits on its own after 10 minutes of inactivity.

### Uninstall

```sh
ssh root@10.11.99.1 'systemctl disable --now kazeori-watcher; rm -f /etc/systemd/system/kazeori-watcher.service; systemctl daemon-reload; rm -rf /home/root/kazeori'
```

Delete the **Kazeori** document from *My files* too.

## How it works

| Part | Role |
|---|---|
| `app/main.qml`, `app/Btn.qml` | Full-screen 1404x1872 UI, three-layer rendering (static scenery, ink, small sprites) so e-ink only refreshes tiny regions during flight |
| `app/engine.js` | Paper-airplane physics, streamline surfing, sheets, scoring |
| `launcher/launcher.c` | Minimal Qt QML launcher |
| `launcher/penbridge.c` | Reads the Wacom digitizer (pressure, eraser end) from evdev and feeds it to the app, since the `epaper` Qt backend only listens to touch |
| `launcher/watcher.c` + `kazeori-watcher.service` | Sleeps until the Kazeori document is opened (a row of 12 marker squares on the PDF page), then starts the app. No idle CPU wakeups |
| `launcher/tap.c` | Closes the launch PDF cleanly |
| `run.sh` | Stops `xochitl`, runs the app, always restores `xochitl` on exit |
| `gen/make_doc.py` | Generates `Kazeori.pdf` (needs `reportlab`) |

## Development

```sh
node test/engine.test.js                                   # physics and mechanics tests
uv run --with PySide6 python test/render.py shot.png       # offscreen render on PC
uv run --with PySide6 python test/demo.py out/             # re-record the docs images
```

The PC render uses `QT_QPA_FONTDIR`, or falls back to `C:/Windows/Fonts` or `/usr/share/fonts/truetype`. Without fonts, text shows as placeholder boxes.

## Safety

`run.sh` stops the stock `xochitl` UI while Kazeori runs and restarts it on exit. It waits for `xochitl` to be up for 30 s first to avoid boot loops. Use at your own risk, and back up anything important first.

## License

MIT. See [LICENSE](LICENSE).
