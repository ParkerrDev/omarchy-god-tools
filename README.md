# God Tools for Omarchy

Use TempleOS from the Omarchy bar to get a word, read a passage or compose a song.

[Open TempleOS-Web](https://templeosweb.netlify.app/) · [Panel screenshot](assets/panel.png) · [Download the offline release](https://github.com/ParkerrDev/omarchy-god-tools/releases/latest)

<p align="center">
  <a href="https://templeosweb.netlify.app/">
    <img src="https://api.microlink.io?url=https://templeosweb.netlify.app/&amp;screenshot=true&amp;fullpage=true&amp;crop=center&amp;embed=screenshot.url" alt="TempleOS desktop" width="100%">
  </a>
</p>

[Watch the demo](https://raw.githubusercontent.com/ParkerrDev/omarchy-god-tools/master/assets/god-tools.mp4)

[![God Tools in the Omarchy bar with a word from TempleOS](preview.webp)](https://raw.githubusercontent.com/ParkerrDev/omarchy-god-tools/master/assets/god-tools.mp4)

<details>
<summary><a name="install"></a><b>Install</b></summary>

On Omarchy 4.6, choose Install in the marketplace when available or run

```sh
omarchy plugin add https://github.com/ParkerrDev/omarchy-god-tools.git --enable
```

Click the cross in the bar. The checkout includes about 51 MiB of pinned TempleOS disk data, the emulator and its WebAssembly modules. Nothing is fetched at first boot. The guest starts on the first request. It needs Node.js 22.19 or newer, Quickshell, Qt 6.8 or newer, and flock. Sound uses pw-play.

**Optional shortcuts and launcher.** Run `./install.sh` from the checkout to add the desktop entry and available key bindings. It uses Bash, jq, GNU coreutils, findutils, cmp and Hyprland with Lua bindings. It backs up the files it changes.

**Upgrading from 1.2.** If you used the old installer, run its `./install.sh uninstall` before updating. This stops the old login service and preserves the saved guest. If you have already updated, use the [1.2.3 installer](https://github.com/ParkerrDev/omarchy-god-tools/blob/v1.2.3/install.sh) from your previous checkout for removal. The new installer leaves existing services alone.

</details>

<details>
<summary><a name="use"></a><b>Use</b></summary>

Click the cross in the bar. With the optional shortcuts installed, press **Super+Ctrl+F7** or search for **God Tools** with **Super+Space**.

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

</details>

<details>
<summary><a name="one-templeos-that-keeps-its-work"></a><b>One TempleOS that keeps its work</b></summary>

The first tool starts one local TempleOS instance. It sleeps between requests and saves and exits after 15 minutes without an open viewer or a task. In local tests the running guest used about 700 MB of memory.

TempleOS saves its memory and disk to `~/.local/share/omarchy-god-tools/TempleOS.hemu` when it stops, a second after its window closes and every ten minutes while something has changed. The next start continues where you left off. Press **S** in the panel to start or stop it.

The local socket lives in your private `XDG_RUNTIME_DIR` or, if unavailable, `~/.local/state/omarchy-god-tools/run/`. The daemon accepts up to 24 connections with four viewers, 512 bytes per line and 16 outstanding guest jobs. Idle request connections expire after five seconds. An attached viewer can remain idle.

</details>

<details>
<summary><a name="remove"></a><b>Remove</b></summary>

Stop TempleOS from the panel first. If you added shortcuts, run `./install.sh uninstall` from the same checkout. Your saved machine stays on disk. Remove the standard checkout with

```sh
cd ~
omarchy plugin remove io.github.parkerrdev.godtools
```

</details>

<details>
<summary><a name="build-and-check"></a><b>Build and check</b></summary>

Run `./verify-runtime.sh` to compare every runtime file with the committed SHA-256 inventory. For an independent check, run `tests/reproduce.sh`. The [runtime check](.github/workflows/runtime.yml) starts without any packaged files, fetches the two pinned commits and rebuilds the guest. It compares `disk.wasm` and `hemu.wasm` byte for byte with the committed files, prints both hashes and checks the entire runtime. Developers can regenerate the runtime with `./build.sh`. This uses the pinned commits of [HEMU](https://github.com/ParkerrDev/HEMU) and [HolyC-wasm](https://github.com/ParkerrDev/HolyC-wasm) from adjacent checkouts when available, fetching missing commits with Git. No npm packages are required. The standard install uses the bundled runtime.

```sh
./build.sh
./check.sh
./package.sh
```

On a machine with `agent-ws` and ImageMagick, `tests/display.sh` checks the rendered desktop for black flashes on an isolated test desk. It sends a key to a private guest and verifies that the desktop updates.

TempleOS selects the word or eight lines of Bible text using the HolyC in `Engine/Oracle.HC`, which reads the Bible once and keeps an index of its lines. Song and Doodle send TempleOS keyboard scancodes directly into the background machine. The panel never injects input into other applications. These local actions work offline. TempleOS Web opens or focuses the project's site using Omarchy's web app launcher and needs a supported Chromium-based browser.

For custom bindings, use `omarchy-shell io.github.parkerrdev.godtools word`. The other methods are `passage`, `song`, `doodle`, `desktop`, `web`, `start`, `stop` and `status`. Toggle the panel with `omarchy-shell shell toggle io.github.parkerrdev.godtools`.

</details>

<details>
<summary><a name="license-and-credits"></a><b>License and credits</b></summary>

Andrew Parker Hunt licenses the plugin, original artwork and his HEMU and HolyC-wasm code bundled in `Runtime/` under [MIT](LICENSE). This includes the generated `disk.wasm` and `hemu.wasm` modules. Keep the copyright and license notice when redistributing these files. This grant covers the copies included in God Tools.

Terry A. Davis created TempleOS and HolyC. TempleOS is public domain. The runtime builds from [HEMU](https://github.com/ParkerrDev/HEMU/tree/470e2f7312d33caafc24a05456a1859234dc74b0) and [HolyC-wasm](https://github.com/ParkerrDev/HolyC-wasm/tree/41b03be27d8e6b493ba905c2322fdea190b607c5). The demo shows the plugin with a custom Omarchy theme. The bar icon and panel follow your theme.

TempleOS composed the music in the demo.

</details>
