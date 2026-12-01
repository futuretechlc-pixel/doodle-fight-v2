# Audio and effect asset licences — Package 4

No external, third-party or paid assets are used. Nothing was sampled,
recorded or copied from any existing game.

| Assets | Origin | Licence |
|---|---|---|
| `assets/audio/sfx_*/sfx_*_01.wav`, `_02.wav` (22 files, 11 identifiers) | Synthesised from noise and sine partials by `assets/audio/_source/generate_sfx.py` (written for this project) | Original project work; same terms as the rest of the VEILBREAK repository |
| `assets/effects/**/*.png` (8 textures) | Drawn procedurally by `assets/effects/_source/generate_textures.py` (written for this project) | Original project work; same terms as the rest of the VEILBREAK repository |

Both generators are deterministic: running them again reproduces the exact
files. They need Python 3 with `numpy` (and `Pillow` for textures); the
`_source` folders carry a `.gdignore` so Godot does not import them.

If a third-party sound or texture is ever added, list it here with its
author, source URL and licence before committing it.
