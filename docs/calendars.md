# Calendars, privately

Optional, for the upcoming events rows. Home Assistant fetches the calendar; Home Status only reads the text helpers it fills.

| | Google: secret iCal link | iCloud: CalDAV | iCloud: public link |
|---|---|---|---|
| **Sign-in** | None | App-specific password | None |
| **Home Assistant can change events** | No | It can add them | No |
| **Who can read it** | Anyone with the link | Whoever has the password | Anyone with the link |
| **Refresh** | Every 24 hours, or on your schedule | About every 15 minutes | Every 24 hours, or on your schedule |
| **If it leaks** | Reset the link | Revoke the password | Stop sharing; a new share should give a new link |

**A secret link is a password.** Don't put it in this repo, an issue, a screenshot, a chat or a public calendar viewer.

## Google

1. On a computer: Google Calendar > Settings > your calendar (under *Settings for my calendars*) > **Integrate calendar**.
2. Copy **Secret address in iCal format**. Not the *Public address*, and don't make the calendar public.
   On a work or school account, the administrator may have hidden it.
3. Home Assistant > Settings > Devices & services > Add integration > **Remote calendar**. Paste it there.

Repeat for each calendar. To revoke: **Reset** next to the secret address.

## Apple (iCloud)

iCloud has **no secret read-only link**. Its only link is **Public Calendar**, so choose:

- **CalDAV (nothing is made public).** Turn on two-factor authentication, make an app-specific password at
  [account.apple.com](https://account.apple.com), then add the **CalDAV** integration with `https://caldav.icloud.com/`,
  your Apple Account email and that password. Never use your normal password. App-specific passwords aren't limited to one
  calendar or to reading, so treat it as powerful, use it only here, and revoke it when you stop.
- **Public link (only for events you wouldn't mind strangers seeing).** Make a *separate* calendar, share it as a Public
  Calendar, and paste the `webcal://` link into **Remote calendar**, which accepts it. The link is hard to guess, but that
  is its only protection.

## Refresh a Remote calendar hourly

Remote calendars refresh every 24 hours. Add this automation (with your own entities), which runs a minute before
[upcoming.yaml](../apple/upcoming.yaml). The provider's own feed can lag too.

```yaml
alias: Refresh calendars hourly
triggers:
  - trigger: time_pattern
    minutes: "7"
actions:
  - action: homeassistant.update_entity
    target:
      entity_id: [calendar.family]
mode: single
```

CalDAV doesn't need it.

## What stays visible

- The provider sees your home's public IP address and when Home Assistant fetches. Home Assistant needs no incoming access for this.
- Links and passwords are stored in Home Assistant **and its backups**. Encrypt backups and limit who can reach them.
- Other Home Assistant users may be able to open the calendars, even if they aren't on a dashboard.
- Titles copied into text helpers are kept in Home Assistant's history, and show on your Home Screen, desktop and screen shares.
  For less, use a separate calendar with bland titles, or show one calendar only.

## Tested

On a real Home Assistant (2026.11):

- A Google secret link, in daily use.
- A public iCloud `webcal://` link (one of Apple's holiday calendars) in Remote calendar.
- The hourly refresh above and [upcoming.yaml](../apple/upcoming.yaml), saved with test entity names and run by hand.

Menus change; check the current ones.
