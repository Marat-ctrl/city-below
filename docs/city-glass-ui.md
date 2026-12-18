# City Below interface

The HUD shares a blue-charcoal palette, 1 px edge light and rounded corners. Its backgrounds are translucent; labels, route symbols and status colors are not. The 2D map uses a denser blue base so geographic lines and station labels stay distinct. No part of the production UI reads the framebuffer or uses blur.

- The arrivals board retains three trains per direction, the boarding/off-map labels, express badges and the wait action.
- Tab keeps its existing pages, shortcuts and exclusions. F2 still opens the station/line picker. M and Shift+M remain map and audio controls.
- The mini-map stays lower-left and turns with the player. The full map remains north-oriented, with the player arrow rotating over it. Entrances remain wayfinding markers.

The common theme lives in `scripts/ui/city_glass_theme.gd`. `assets/ui` contains [Inter v4.1](https://github.com/rsms/inter/releases/tag/v4.1), licensed under the SIL OFL. The arrival clock uses tabular figures; the game can fall back to a system monospace.
