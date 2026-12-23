# Postcard creator

A web page for making print-ready 5×7 postcards (PDF, with or without 0.5 in bleed and crop marks, 300 dpi) and 1920×1080 slides: bold stripe patterns, a gradient, a title in BS Abriko and a riso print grain.

## Start

Needs Python 3, nothing to install.

```bash
python3 slide-maker-server.py
```

There are two pages, both from `slide-maker.html`:

- **Production:** http://127.0.0.1:8765. Only text, type size and colour for the front, drawing on the card to change the pattern (if Spine was saved), and the back of the card.
- **Dev:** http://127.0.0.1:8765/slide-maker.html. Every control, and saving.

## Use

- Type a title, then set its size, line height and alignment.
- Pick a font. Any `.otf`, `.ttf` or `.woff` dropped into `Fonts/` shows up after a reload.
- Pick a background, a stripe style and colours. In **Spine**, drag on the preview to draw the line the bands follow.
- Flip to **Back** to write the message: it fills the left column, then the right, in Medway, shrinking to fit. Name, date and location are stamped into the boxes below; **Stamp again** re-stamps them.
- Postcards export as two-page PDFs (front, then back): **PDF · 5×7** is the card at its final size; **PDF · bleed + marks** is the full sheet for the printer (0.5 in bleed, crop marks). Print at 100%, not "fit to page".
- In production, **Share postcard** puts both in one PDF (front, back, a "↓ For printing purpose ↓" page, then the printer's front and back) and opens the system share menu.
- Slides save as PNG.

## Saved settings

**Save to production** (dev page) saves every setting except the message and stamp texts; both pages then open with them. For the published site, commit and push `slide-maker-settings.json` afterwards.

These, the palettes and the riso patterns are saved in `slide-maker-settings.json`, which only the owner can change. Everyone else gets them read-only.

To make a machine the owner (this file is not in git; only the owner's page shows the server status and start command):

```bash
touch .slide-maker-owner.js
```

## Also here

- `make_presentation_background.swift`: the original script for the same backgrounds. Run `swift make_presentation_background.swift out.png [seed] [mesh|columns] [title]`.
- `Sketches/`: hand sketches for the Spine style.

## Publish on GitHub Pages

Push the repo and turn on Pages (Settings › Pages › Deploy from branch `main`, folder `/`). The main address opens the production page (the dev page is at `/slide-maker.html`, open to anyone who knows the address). Visitors can edit and export PDFs; saved palettes and riso patterns are read-only, from the committed `slide-maker-settings.json`. Commit `fonts.json` after adding fonts (the server rewrites it when it starts).

The fonts in `Fonts/` are trial versions: check their licences before publishing them.
