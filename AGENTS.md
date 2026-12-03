# Guidance for coding agents

A public guide with a small, fictional example: Blender renders a home to a transparent PNG and pin
positions, and a script turns those into a Home Assistant dashboard. See [README.md](README.md).

## Map

- `example/home.json`: the made-up flat, in metres
- `example/render.py`: runs inside Blender; writes `home.png` and `pins.json`
- `example/config.json`: dummy entities, names and preview readings
- `example/dashboard.py`: preview by default, `--deploy` to Home Assistant
- `example/apple.json`, `apple/`: optional iPhone/Mac app; `make.py` assembles an Xcode project in `out/apple/`
- `apple/upcoming.yaml`: optional automation for the upcoming events rows
- `docs/`: lessons, panel placement, private calendar setup and the privacy checklist
- `my-home/`, `out/`, `backups/`: gitignored; someone's real home may live here

## Privacy: hard rules

- Everything committed is fictional. Never commit a real floor plan, photo, scan, render, name, address,
  hostname, IP, token or entity ID, and don't disguise a real home as an example.
- Don't copy anything from `my-home/`, `out/` or `backups/` into tracked files, issues or commit messages.
- Read tokens from the environment only. Never print, log or store them.
- Treat calendar links as passwords, and don't read out or save event titles.
- Keep PNG metadata off (`use_stamp*` in `render.py`). Regenerated `images/` come from the dummy example only.

## Home Assistant: ask first

- Preview freely; it doesn't contact Home Assistant. Run `--deploy` only when the person asks for it, and
  `--replace` only when they ask for that.
- Confirm that `HA_URL` is the person's own server before sending a token to it.
- Keep the safety steps: entity check, refusal to overwrite, backup, size limit, read-back comparison.
- Don't control devices, change other dashboards or edit integrations.

## Code

- Built-in cards only: no HACS, custom JavaScript or files in `/config/www`.
- `render.py` uses Blender's own Python only. `dashboard.py` uses the standard library, plus
  `websocket-client` for `--deploy`.
- The same camera must produce the image and the pins. Don't hand-tune pin positions.
- Say what was tested and what wasn't. Don't claim a real Home Assistant test that didn't happen.

## Apple app

- It stays read-only and has no analytics or third-party code. Tokens go in the Keychain, never in source, arguments or logs.
- Keep signing teams, real bundle IDs, hosts and wallpapers out of tracked files. The icon adapts the Home Assistant logo; keep
  the credit in `apple/ICON.md`.
- Don't sign, install or register anything with Apple unless the person asks.

## Calendars

- Follow `docs/calendars.md`. Let the person paste links and app-specific passwords into Home Assistant themselves.
- Don't make a calendar public, or add or remove one, unless the person asks.
- Test with a public holiday calendar and temporary helpers, then remove only what you created.

## Check before committing

```sh
blender --background --factory-startup --python example/render.py -- example/home.json out
python3 example/dashboard.py --config example/config.json --render out
git diff --check
git status --short
```

Look at `out/preview.html`, go through [docs/privacy.md](docs/privacy.md), and get the person's approval
before pushing.
