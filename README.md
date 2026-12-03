# A lit 3D floorplan for Home Assistant

Model your home in Blender, light it, cut it out as a transparent PNG, and put live, tappable
Home Assistant devices on top. **Built-in cards only**: no HACS, no custom JavaScript.

![Example dashboard with a made-up flat](images/dashboard.png)

> Everything here is fictional: the flat, the names, the readings and the entities. The picture above is
> the local preview, so fonts and some icon colours differ slightly in Home Assistant.

## How it works

```
home.json ──> Blender ──> home.png  (transparent cut-out)
                     └──> pins.json (where each device is in that picture)
                                │
config.json ────────────────────┴──> dashboard.py ──> preview.html ──> Home Assistant
```

1. **One camera makes both the picture and the pins.** Blender projects each device's position through the
   camera that renders the image, so pins never need nudging by hand.
2. **An orthographic camera** keeps the scale the same everywhere.
3. **A transparent film** gives you a cut-out house that floats on any background.
4. **One SVG background** draws the slate, panels, headings and names. Home Assistant only lays live icons
   and values over it, which is how it looks like a designed page using only the `picture-elements` card.
5. **Two layouts:** the canvas on wide screens, ordinary stacked cards under 1200 px, switched with card
   `visibility`.

## What you need

- [Blender](https://www.blender.org/) (tested with 4.5 LTS) and Python 3.
- [uv](https://docs.astral.sh/uv/) for the deploy step.
- Home Assistant (the layout was built on 2026.11) and, for the clock, its **Time & Date** integration with
  `time` and `date` added (Settings > Devices & services).

## Try the example

Nothing here contacts Home Assistant. The preview page loads its icons from a public CDN.

```sh
blender --background --factory-startup --python example/render.py -- example/home.json out
python3 example/dashboard.py --config example/config.json --render out
open out/preview.html        # xdg-open on Linux
```

On macOS, `blender` is `/Applications/Blender.app/Contents/MacOS/Blender`.

## Make it yours

Work in `my-home/`, which is gitignored:

```sh
mkdir my-home && cp example/home.json example/config.json my-home/
```

1. **Measure.** Trace a floor plan, a tape measure or a phone scan into `my-home/home.json`, in metres.
   `x` runs left to right and `y` front to back. The camera looks from the front left, so keep those two
   outer walls low.
2. **Check it before styling it.** Compare the render with your plan. Is it mirrored? (Image `y` goes down,
   Blender `y` goes up, so this is the classic mistake.)
3. **Light it.** Warm lamps plus a dim blue world make the evening look. More `watts` = more glow.
4. **Place devices** under `pins`. If you don't know where something is, leave it out rather than guess.
5. **List your entities** in `my-home/config.json`. Pick icons from [MDI](https://pictogrammers.com/library/mdi/).
6. **Preview** until you like it, then deploy.

## Deploy

Make a token under your Home Assistant profile > Security > Long-lived access tokens.

```sh
export HA_URL=http://homeassistant.local:8123
read -rs HA_TOKEN && export HA_TOKEN      # paste; it stays out of your shell history
uv run --with websocket-client example/dashboard.py --config my-home/config.json --render out --deploy
```

The script:

- only touches the dashboard named in your config (default `floorplan-3d`);
- stops if an entity doesn't exist, or if that dashboard exists and you didn't pass `--replace`;
- saves a backup to `backups/` before replacing, and reads the result back to check it.

Delete it under Settings > Dashboards. **If you also edit it in Home Assistant, `--replace` overwrites those
edits**; the backup has them.

## iPhone and Mac

![Example widget and panel with a made-up flat](images/apple.png)

**Home Status** (optional) turns the same render into widgets and a see-through Mac desktop panel. See [apple/](apple/README.md).

## More

- [Lessons learned](docs/lessons.md): the things that went wrong, and the Home Assistant quirks
- [Place the Mac panel](docs/panel.md): snap, drag or set an exact spot
- [Calendars, privately](docs/calendars.md): Google and iCloud without publishing them
- [Privacy checklist](docs/privacy.md): read before you share your own version

## What was tested

For the iPhone and Mac app, see [its own notes](apple/README.md#tested); for calendars, [theirs](docs/calendars.md#tested).

The example was rendered and previewed on macOS. The deploy script ran against a **simulated** Home Assistant
(create, refuse, replace, wrong token, missing entity). The layout it is based on runs on a real one, but this
exact example has not been deployed there.

## License

MIT, except the app icon (CC BY-NC-SA 4.0, see [apple/ICON.md](apple/ICON.md)). Dashboard icons are Material Design Icons,
loaded at runtime and not included here. Unofficial; not affiliated with or endorsed by Home Assistant.
