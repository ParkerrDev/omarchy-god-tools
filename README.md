# God Tools for Omarchy

Use TempleOS from the Omarchy bar to get a word, read a passage or compose a song.

[Watch the demo](https://raw.githubusercontent.com/ParkerrDev/omarchy-god-tools/master/assets/god-tools.mp4) · [Panel screenshot](assets/panel.png) · [Download the offline release](https://github.com/ParkerrDev/omarchy-god-tools/releases/latest)

[![God Tools in the Omarchy bar with a word from TempleOS](preview.webp)](https://raw.githubusercontent.com/ParkerrDev/omarchy-god-tools/master/assets/god-tools.mp4)

<details>
<summary><b>Open TempleOS-Web</b></summary>

<p align="center">
  <a href="https://templeosweb.netlify.app/">
    <img src="https://api.microlink.io?url=https://templeosweb.netlify.app/&amp;screenshot=true&amp;fullpage=true&amp;crop=center&amp;embed=screenshot.url" alt="TempleOS desktop" width="100%">
  </a>
</p>

</details>

<details>
<summary><a name="install"></a><b>Install</b></summary>

God Tools needs Omarchy 4.6 with the Quickshell bar, Qt 6.8 or newer, Hyprland with Lua bindings, user systemd, Bash, jq, flock (util-linux), GNU coreutils, findutils, cmp and Node.js 22.19 or newer. Sound uses PipeWire's `pw-play`. Only the optional TempleOS Web shortcut needs a Chromium-based browser.

**Verified source build.** Use the exact commit in the [marketplace review](https://github.com/omacom/omarchy-plugin-marketplace/issues/18120), or another revision you have reviewed. Confirm that the commit printed below matches your chosen revision before running any scripts. If Omarchy already added the checkout, skip the first command. Otherwise leave it disabled until setup. Building requires Git, tar and an internet connection for missing dependencies.

```sh
omarchy plugin add https://github.com/ParkerrDev/omarchy-god-tools.git
cd ~/.config/omarchy/plugins/io.github.parkerrdev.godtools
git rev-parse HEAD
git status --short
```

Review the checkout and confirm that it has no unexpected local changes. Then build and install.

```sh
./build.sh
./install.sh
```

The build uses exact HEMU and HolyC-wasm commits. The checked-in [runtime inventory](runtime.sha256) pins the SHA-256 of every output file. The build, installer, checks and packager reject missing, extra or changed files and symbolic links. If an older cached runtime fails verification, rebuild with `./build.sh`.

**Offline installation.** To prepare a trusted archive, run `./package.sh` after the verified source build and transfer the resulting archive to the offline computer. Record its SHA-256 separately on the build computer. A release download and the checksum beside it can detect a damaged transfer, but the pair alone cannot authenticate the publisher. Compare the archive with a digest you already trust before extracting or executing it. To use the public release as a cache instead, copy just its `Runtime` directory into your reviewed source checkout and run `./verify-runtime.sh` from that checkout. Always use the installer and inventory from the reviewed checkout in that case.

```sh
sha256sum omarchy-god-tools-1.2.3.tar.gz
tar -xzf omarchy-god-tools-1.2.3.tar.gz
cd omarchy-god-tools
./install.sh
```

Choose one method. Review the code before installation. Setup adds the widget to your bar, installs a launcher and icon, starts a user service at login and adds only free shortcuts. It backs up the shell and keybinding configuration under `~/.local/state/omarchy-god-tools/`. If the widget fails to load or service activation fails, setup restores the previous installation and service state. It leaves a Git checkout at the revision you selected. Run setup again after an update. The Git version stays in its original checkout so you can use `omarchy plugin update io.github.parkerrdev.godtools`.

</details>

<details>
<summary><a name="use"></a><b>Use</b></summary>

Click the cross, press **Super+Ctrl+F7** or search for **God Tools** with **Super+Space**.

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

A user service, `io.github.parkerrdev.godtools.service`, keeps one TempleOS running in the background from login. On a warm machine, word and passage requests took about 40 ms in local testing. On the test machine the service used about 700 MB of memory. When the window is closed the emulator sleeps between requests.

TempleOS saves its memory and its disk to `~/.local/share/omarchy-god-tools/TempleOS.hemu` when it stops, a second after its window closes and every ten minutes while something changed. The next start continues from there, with files, programs and windows as they were. Press **S** in the panel, or run `systemctl --user stop io.github.parkerrdev.godtools.service`, to save and stop it. Start it the same way. Any God tool starts it when it is stopped. Each save replaces the current file atomically and retains the previous version as `TempleOS.hemu.prev`. If the primary file is missing or unreadable, startup tries that previous version and restores the primary. Invalid snapshots get a `.broken` suffix. Move both save files aside while the service is stopped to begin again from a fresh TempleOS.

The service and standalone guest take exclusive locks before booting. The local socket lives in your private `XDG_RUNTIME_DIR` or, if unavailable, `~/.local/state/omarchy-god-tools/run/`. The daemon accepts up to 24 connections with four viewers, 512 bytes per line and 16 outstanding guest jobs. Idle request connections expire after five seconds. An attached viewer can remain idle.

</details>

<details>
<summary><a name="remove"></a><b>Remove</b></summary>

Run `./install.sh uninstall` from the folder where you ran setup. This stops the service and removes the launcher, icon and shortcuts. Your saved TempleOS stays on disk. For a release install, this also removes the widget. For a marketplace or Git install, it disables the widget and leaves the checkout in place. To delete that checkout too, leave the folder first and run

```sh
cd ~
omarchy plugin remove io.github.parkerrdev.godtools
```

</details>

<details>
<summary><a name="build-and-check"></a><b>Build and check</b></summary>

A source checkout can generate the runtime with `./build.sh`. This uses the pinned commits of [HEMU](https://github.com/ParkerrDev/HEMU) and [HolyC-wasm](https://github.com/ParkerrDev/HolyC-wasm) from adjacent checkouts when available, fetching missing commits with Git. No npm packages are required. The installer runs this step if the runtime is absent.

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

[MIT](LICENSE) covers the plugin and its original artwork. Terry A. Davis created TempleOS and HolyC. TempleOS is public domain. The offline runtime uses [HEMU](https://github.com/ParkerrDev/HEMU/tree/470e2f7312d33caafc24a05456a1859234dc74b0) and [HolyC-wasm](https://github.com/ParkerrDev/HolyC-wasm/tree/41b03be27d8e6b493ba905c2322fdea190b607c5). The demo shows the plugin with a custom Omarchy theme. The bar icon and panel follow your theme.

TempleOS composed the music in the demo.

</details>
