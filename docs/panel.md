# Place the Mac desktop panel

The panel sits on the desktop, behind your windows and icons, and clicks pass through it.

## From the menu

Click the house icon in the menu bar, then:

- **Position:** snap to any corner, edge or the center. With more than one display, pick the display too.
- **Move panel…:** drag it anywhere, then **Done moving**.
- **Size:** Medium or Large. The top-left corner stays put.
- **Position > Reset to default:** back to the place in your config.

It remembers its place. If that display is unplugged, it returns to the main one.

## In your config

Set where it *first* appears with `panel` in your copy of [apple.json](../example/apple.json), then run `make.py` again:

```json
"panel": {"size": "large", "position": "top-left", "margin": 24}
```

| Key | Values |
|---|---|
| `size` | `medium` (345 × 163 points) or `large` (345 × 372) |
| `position` | `top-left`, `top`, `top-right`, `left`, `center`, `right`, `bottom-left`, `bottom`, `bottom-right` |
| `margin` | Gap from the screen's edges, menu bar and Dock, in points |
| `x`, `y` | Optional exact spot: the panel's top-left corner, in points from the main display's top left. Overrides `position` |

For an exact spot, drag the panel there, choose **Position > Copy position**, and paste the result:

```json
"panel": {"size": "large", "x": 60, "y": 300}
```

A place you've already chosen wins over the config, so use **Reset to default** after changing it.

## From Terminal

Moves it once, and it stays there. Quit the app first, and use your app's own name:

```sh
open "/Applications/Floorplan.app" --args -panelTopLeft "60,300"
```

## In place of a widget

Put the panel where the widget is, then right-click the widget > **Remove Widget**. The panel is drawn behind it, so it
shows once the widget is gone. macOS doesn't keep widgets away from the panel, so leave that space free.
