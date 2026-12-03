# Lessons learned

## Modelling

- **Overlay the plan on a top-down render before anything else.** Our first model was mirrored and looked
  convincing until it was compared with the plan.
- **Split walls by side.** Full-height back walls and low front walls keep every room visible.
- **Overlapping walls flicker black** where faces share a plane. The example offsets each wall by a millimetre or two.
- **Say what is decorative.** A baked glow doesn't change when a light does.

## The image

- **Keep full-colour PNG.** A 256-colour version was seven times smaller and put visible bands in the glow.
  Transparent WebP is far smaller if your setup accepts it.
- **Embed or upload?** Embedding (what this does) keeps the image inside the dashboard, but makes it about a
  third bigger than the PNG, and the whole dashboard is downloaded whichever tab you open. The phone layout
  embeds the image a second time, so a smaller phone PNG is worth making. Uploading keeps the dashboard tiny,
  but check who can fetch the file: image links may not need a sign-in.
- **There is a message size limit.** The script stops at 3 MB.

## Home Assistant quirks

- `state-label` has 8 px of padding, so text doesn't line up with your background until you shift it back.
- Weather icons are tinted by state. `state_color: false` plus `--state-icon-color` makes them match.
- An explicit `icon` on a `person` replaces their picture.
- `sensor.date` shows `2030-01-01` style dates.
- Text in `vw` follows the *window*, but the canvas is narrower because of the side menu. Preview with that space reserved.
- Names drawn in the background don't follow renames in Home Assistant. Rebuild after renaming.

## Being kind to small hardware

On a Raspberry Pi with 1 GB of memory or less:

- Let Home Assistant's own dashboard do the live updates where you can.
- If you write a separate page, use `subscribe_entities` with only the entities you show, not every
  `state_changed` event. In our case the first download went from 66 KB to 6 KB.
- Close the connection when the tab is hidden, and back off when reconnecting.
- Check response times before and after you deploy.

## Not breaking someone's dashboard

- Read the live dashboard, back it up, change one part, save, then read it back and compare.
- Refuse to save if it changed since you last looked. People edit dashboards while you work.
- Check the address. Two machines on a network can both be called `homeassistant`, and you don't want to send
  your token to the wrong one.

## iPhone and Mac

- **Clear is all or nothing.** iOS applies its Clear style to every icon and widget, and a widget can't choose it for itself.
  A Mac app's own window can be truly transparent, which suits changing wallpapers better than a widget.
- **Glass tints everything.** In Clear or Tinted, colours become white: mark the picture `.widgetAccentedRenderingMode(.fullColor)`
  and show on/off by shape (ringed dot or open ring), not colour. Give the widget a removable `containerBackground`.
- **Don't draw a rim.** The system already adds one.
- **White text on an unknown wallpaper** needs weight and a soft shadow. It's still weakest on pale ones.
- **Signed builds only share a Keychain** when app and widget have the same team and access group. Unsigned builds prove
  compilation, not token storage.
- **First launch on an iPhone fails** until the certificate is trusted on the phone. That isn't a broken build.
- **Widgets refresh when the system decides.** Show the time of the last reading when it's stale.

## Calendars

- **Remote calendars refresh only every 24 hours**, so add your own hourly `homeassistant.update_entity`.
- **A refresh isn't always a state change.** An unchanged calendar keeps its `last_updated`; look at `last_reported`.
- **iCloud has no secret read-only link.** It's a public link or CalDAV; see [calendars](calendars.md).
