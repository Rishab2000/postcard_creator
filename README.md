# Postcard creator

A web page for making 1920×1080 postcards and slides: bold stripe patterns, a gradient, a title in BS Abriko and a riso print grain, saved as PNG.

## Start

Needs Python 3, nothing to install.

```bash
python3 slide-maker-server.py
```

Then open http://127.0.0.1:8765.

## Use

- Type a title, then set its size, line height and alignment.
- Pick a background, a stripe style and colours. In **Spine**, drag on the preview to draw the line the bands follow.
- **Download PNG** saves the slide.

## Saved settings

Palettes and defaults are saved in `slide-maker-settings.json`, which only the owner can change. Everyone else gets them read-only.

To make a machine the owner (this file is not in git):

```bash
touch .slide-maker-owner
```

## Also here

- `make_presentation_background.swift`: the original script for the same backgrounds. Run `swift make_presentation_background.swift out.png [seed] [mesh|columns] [title]`.
- `Sketches/`: hand sketches for the Spine style.
