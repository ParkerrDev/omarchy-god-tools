# God Tools for Omarchy

Click the cross in the bar, press **Super+Ctrl+F7**, or search for **God Tools** with **Super+Space**. Right-click the cross for a word. The four God tools run locally in TempleOS 5.03 through HEMU.

![God Tools showing a word returned by TempleOS](GodTools.png)

| Action | In the panel | From the desktop |
| --- | --- | --- |
| Word | F7 | Super+F7, or Super+F5 if taken |
| Bible passage | Shift+F7 | Super+Shift+F7, or Super+Shift+F5 if taken |
| Song | F6 | Super+F6 |
| Doodle | Shift+F6 | Super+Shift+F6 |
| Local TempleOS | T | Choose it in the panel |
| [TempleOS Web](https://templeosweb.netlify.app/) | F8 | Super+F8 |
| Start or stop TempleOS | S | Choose it in the panel |

If you already use the TempleOS oracle, **Super+F7** and **Super+Shift+F7** still type at the cursor, and its `god` command asks this TempleOS first. Use **Super+F5** and **Super+Shift+F5** to see results in the panel instead. The installer checks each shortcut independently and leaves occupied keys alone.

The panel always shows the answer first. Press **Ctrl+C** to copy it, **Delete** to clear it or **Esc** to close. Navigate with the arrow keys, Tab or J/K and select with Enter.

**Song** opens the TempleOS song form. Use Tab to move between fields and Esc to accept a selection. Press Esc on the timing prompts to generate both parts. The song starts playing when `<Song>` appears in the focused TempleOS document. **Doodle** skips the help dialog. Tap Space repeatedly to draw. Esc accepts the finished drawing or cancels an unfinished one. **Ctrl+Q** closes the TempleOS window. TempleOS keeps running behind it, so a later Song, Doodle or Open TempleOS returns to the same window and machine.

## One TempleOS that keeps its work

A user service, `io.github.parkerrdev.godtools.service`, keeps one TempleOS running in the background from login. Words and passages come back in about 40 ms. It uses about 700 MB of memory and no processor time while no window shows it.

TempleOS saves its memory and its disk to `~/.local/share/omarchy-god-tools/TempleOS.hemu` when it stops, a second after its window closes and every ten minutes while something changed. The next start continues from there, with files, programs and windows as they were. Press **S** in the panel, or run `systemctl --user stop io.github.parkerrdev.godtools.service`, to save and stop it. Start it the same way. Any God tool starts it when it is stopped. Delete the save file while the service is stopped to begin again from a fresh TempleOS. A save that cannot be read is kept beside it as `TempleOS.hemu.broken`.

## Install

Use a running Omarchy desktop with the Quickshell bar, Qt 6.8 or newer, Lua keybindings, Node.js 22.19 or newer and PipeWire's `pw-play` for sound. Tested on Omarchy 4.6. The archive includes the complete offline runtime. Extract it and run the following in the extracted folder.

```sh
./install.sh
```

The installer validates the plugin, adds it to the bar, registers one application launcher and the user service, and adds only free bindings. It saves previous configuration files under `~/.local/state/omarchy-god-tools/`. Run `./install.sh uninstall` from the same folder to remove the plugin, launcher, service and its own shortcuts. Uninstalling keeps the saved TempleOS.

## Build and check

A source checkout can generate the runtime with `./build.sh`. This uses the pinned commits of [HEMU](https://github.com/ParkerrDev/HEMU) and [HolyC-wasm](https://github.com/ParkerrDev/HolyC-wasm) from adjacent checkouts when available, fetching missing commits with Git. No npm packages are required. The installer runs this step if the runtime is absent.

```sh
./build.sh
./check.sh
./package.sh
```

On a machine with `agent-ws` and ImageMagick, `tests/display.sh` checks the rendered desktop for black flashes on an isolated test desk. It dismisses the tour to verify that new frames still arrive.

TempleOS selects the word or eight lines of Bible text using the HolyC in `Engine/Oracle.HC`, which reads the Bible once and keeps an index of its lines. Song and Doodle send TempleOS keyboard scancodes directly into the background machine. The panel never injects input into other applications. These local actions work offline. TempleOS Web opens or focuses the project's site using Omarchy's web app launcher and needs a supported Chromium-based browser.

For custom bindings, use `omarchy-shell io.github.parkerrdev.godtools word`. The other methods are `passage`, `song`, `doodle`, `desktop`, `web`, `start`, `stop` and `status`. Toggle the panel with `omarchy-shell shell toggle io.github.parkerrdev.godtools`.
