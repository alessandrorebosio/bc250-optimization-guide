# 8. Gaming setup

- **MangoHud:** in Game Mode use the performance overlay level from Steam's quick-access menu (mangoapp). ⚠️ Do **not** create `~/.config/MangoHud/MangoHud.conf` without `no_display`: in Game Mode the overlay would then appear at the start of every game. [`config/home/MangoHud.conf.optional`](../config/home/MangoHud.conf.optional) is only for desktop use with `mangohud %command%`.
- **Proton-GE:** download `GE-Proton*-x86_64.tar.gz` and its `.sha512sum` from GitHub (`GloriousEggroll/proton-ge-custom`), verify with `sha512sum -c`, extract to `~/.local/share/Steam/compatibilitytools.d/` and restart Steam. Then, per game: Properties -> Compatibility.
- **Shader pre-caching:** leave it on in Steam (usually already is).
- **FSR:** in Game Mode, from the gamescope quick menu.
- **Maximized Chromium (Flatpak):** copy [`config/home/chromium-flags.conf`](../config/home/chromium-flags.conf) to `~/.var/app/org.chromium.Chromium/config/`.
- **Decky:** *PowerTools* is **not** needed, as it would conflict with the governor. ProtonDB Badges and SteamGridDB are useful.

## GTA V Enhanced (Heroic) save data

```
~/Games/Heroic/Prefixes/Grand Theft Auto V Enhanced/drive_c/users/steamuser/Documents/Rockstar Games/GTAV Enhanced/
  Profiles/<ID>/SGTA5xxxx (+ .bak)   story saves
  settings.xml                        graphics settings
```

To back up, compress `Profiles` and `settings.xml` (the `Settings` folder only holds shader caches, which regenerate).

Next: [9. Thermal paste & pads](09-thermal.md)
