# Privacy checklist

A floorplan shows your doors, windows, rooms and who sleeps where. Before you share your own version:

- [ ] Use a made-up home for pictures. Don't recolour your real one; the shape gives it away.
- [ ] Use made-up people, rooms, device names and readings, and an arbitrary date.
- [ ] No tokens, addresses, hostnames, VPN names or `person`/phone entity IDs.
- [ ] No calendar links, calendar names or event titles. A secret iCal link works like a password.
- [ ] No photos, scans, blueprints, `.blend` files or dashboard backups. They can hold file paths and embedded images.
- [ ] Keep personal app builds private: they contain your home's picture and entity IDs, and maybe a piece of your wallpaper.
- [ ] Keep Apple team IDs, real bundle IDs and Home Screen or desktop screenshots out of tracked files.
- [ ] Strip image metadata. Blender writes the file path and date into PNGs by default; `render.py` turns that off.
- [ ] Check git **history**, not just the current files. Deleting a file later doesn't remove it.
- [ ] Search everything for your name, street, city, usernames and IP addresses.

Keep tokens in environment variables or a password manager. If one is ever sent to the wrong machine or
committed, revoke it and make a new one.
