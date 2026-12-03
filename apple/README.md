# Home Status: iPhone and Mac widget, and Mac desktop panel

The same render, on your Home Screen and desktop. **Read-only**: it only fetches states. No analytics, no third-party code.

![Example widget and panel with a made-up flat](../images/apple.png)

> Everything pictured is fictional, drawn with the real view code over a plain gradient.

- **iPhone and Mac widgets:** small, medium, large. In the system's Clear or Tinted style, Apple supplies the glass.
- **Mac desktop panel:** truly see-through, behind your windows, works with changing wallpapers. Put it
  [anywhere on your desktop](../docs/panel.md) from its menu-bar icon, which also sets the size and Open at Login.
- **One clear iPhone widget** (optional): iOS has no per-widget Clear style, so `make_wall.py` draws the wallpaper behind
  the medium widget. It only lines up in that exact spot, and not while swiping.

## Build

Needs Xcode 26 or later (layered icon; built with 27.2), iOS 18 / macOS 15 or later, and any Apple account.

```sh
python3 apple/make.py --config example/apple.json --render out    # after the render step in the main README
open out/apple/Floorplan.xcodeproj
```

For yours: copy `example/apple.json` to `my-home/`, set `name`, `bundle_id`, `ha_host` and your entities, and point `--config`
and `--render` at your own files (add `--wall my-home/wall_medium.png` if you made one). In Xcode, choose your team for **both**
targets, pick your Mac or iPhone, and Run. Put the Mac app in /Applications. Re-running `make.py` resets the project, so
pass `--team` to keep your team.

Then, in the app's Settings (Mac: menu-bar icon), enter your Home Assistant address and a token.

- **Free Apple accounts:** apps expire after 7 days and need rebuilding. iPhones also need Developer Mode, and your certificate
  trusted under Settings > General > VPN & Device Management.
- **Events** are optional: connect a calendar [privately](../docs/calendars.md), add [upcoming.yaml](upcoming.yaml), or set `"events": []`.

## Privacy and safety

- Make a **separate non-admin Home Assistant user** for the token. It can still control ordinary devices, so keep it private.
  Use one token per device so you can revoke one.
- The token stays in that device's Keychain, shared only by the app and its widget, and isn't synced or moved to other devices.
- The last reading, event titles included, is cached on the device, and titles show on your Home Screen, desktop and screen shares.
- Plain `http` is allowed only to `ha_host`, and is unencrypted on your network. Away from home, use `https` or a VPN. Don't
  expose Home Assistant to the internet for this.
- `out/` then holds your home's picture and entities. It's gitignored; keep it that way, and don't ship a personal build.

## Tested

Both platforms build (unsigned, Xcode 27.2) from this example. The app it's based on runs on a real Mac and iPhone; **this generic
version hasn't been run on a device**, though `upcoming.yaml` has been run on a real Home Assistant
with test entity names. The panel's placement code was run on a Mac
with one display: all nine positions at both sizes, exact spots, restart and reset. Calendar tests are listed [here](../docs/calendars.md#tested).

## Icon

A play on the Home Assistant logo, used under its own licence: see [ICON.md](ICON.md).
