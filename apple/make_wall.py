#!/usr/bin/env python3
"""Cut the piece of wallpaper behind a medium iPhone widget, so only that widget looks clear.

  uv run --with pillow python apple/make_wall.py EMPTY_HOME_SCREEN.png X Y W H my-home/wall_medium.png

X Y W H: the widget's rectangle in pixels, measured from a second screenshot with the widget in place.
"""
import sys
from PIL import Image, ImageFilter
src, x, y, w, h, out = sys.argv[1], *map(int, sys.argv[2:6]), sys.argv[6]
Image.open(src).convert("RGB").filter(ImageFilter.GaussianBlur(0.6)).crop((x, y, x + w, y + h)).save(out)   # no metadata
