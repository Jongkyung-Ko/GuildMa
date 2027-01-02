# GuildMaster browser build

Open `index.html` to play this branch, including the 15 core job skills.

This pack is smaller than the full game so it can be hosted: pictures are reduced, and music is not included. The project source still has the full art and audio.

`index.wasm` is the Godot 4.3 web template. Its TLS stack stores PEM parser labels, not real keys. After each export, run `python3 tools/sanitize_godot_web_wasm.py play/index.wasm` so those labels are rewritten before hosting.
