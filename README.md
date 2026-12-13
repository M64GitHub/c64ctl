# c64ctl

Remote control for the **Commodore 64 Ultimate** (and other Ultimate-64 based machines) from your terminal,
over the network, using the Ultimate's REST API.

**Works over Wi-Fi, with no cable and no monitor.** The C64 Ultimate's built-in video stream only works on
wired Ethernet, so `c64 pview` rebuilds the picture itself: a software VIC-II reads screen, color RAM, charset,
bitmap and sprites over Wi-Fi and draws the real C64 screen in your terminal at about 10 fps.

![Live coding on a real C64 Ultimate over Wi-Fi](docs/studio.png)

*Live coding on a real C64 Ultimate over Wi-Fi: Neovim and `c64 watch` on the left, the C64 in `c64 pview`
on the right. Save, and the new build runs on the C64 half a second later.*

One Python file, standard library only:

- **See the C64's screen** in your terminal, in pixels (`pview`) or text (`tview`), and type on it.
  **Esc** is RUN/STOP.
- **Build loop:** `c64 watch hello.asm` assembles on every save and runs it on the C64, without a reset.
- **Control everything else:** run PRGs and cartridges, play SIDs, mount disks, peek and poke memory,
  change settings, reset.

## Setup

1. On the C64, open the Ultimate menu → **Network Services & Timezone** and enable
   **Web Remote Control Service** and **Ultimate Ident Service** (optionally set a network password).
   Then **Save to Flash**, otherwise the settings are gone after a power cycle.
2. Put `c64` on your `PATH` (e.g. `ln -s "$PWD/c64" ~/bin/c64`). Needs Python 3.
3. `c64 find --save` finds your C64 and remembers it. Without a saved host, `c64` searches on every call.
   If you set a network password, add it to `~/.config/c64ctl/config`:

   ```
   host = 192.168.1.64            # what c64 find --save writes
   password = secret              # or: password_file = ~/c64/passwd
   ```

   Environment variables `C64_HOST` and `C64_PASSWORD` work too. With both a cable and Wi-Fi, list both
   addresses, wired first: `host = 192.168.1.64, 192.168.178.68`. `c64` uses the first one that answers, and
   `c64 view` falls back to `pview` when there is no video stream.

Optional:

- `pview`/`pshot` need the C64 character ROM (`chargen`, 4096 bytes). It's found automatically if
  [VICE](https://vice-emu.sourceforge.io/) is installed; otherwise add `chargen = /path/to/chargen`.
- `asm`/`watch` use [64tass](https://sourceforge.net/projects/tass64/) unless you configure another assembler.
- Enable **Ultimate DMA Service** too, and `c64` uses it for faster typing in long sessions.
  Everything works without it.

## Commands

| Command | What it does |
|---|---|
| `c64 pview` | **pixel** remote desktop over Wi-Fi via a software VIC (kitty graphics protocol), keys go to the C64. **Esc** = RUN/STOP, **Ctrl-]** quits |
| `c64 tview` | text-mode remote desktop in color, works in any truecolor terminal, same keys |
| `c64 pshot [file.png]` | screenshot via the software VIC |
| `c64 screen` | print the text screen once |
| `c64 type TEXT` | type into the keyboard buffer (`\n` = RETURN) |
| `c64 stop` | press RUN/STOP |
| `c64 asm FILE.asm` | assemble (64tass by default) and run; `--no-run`, `--reset` |
| `c64 watch FILE.asm` | rebuild and run on every save |
| `c64 run FILE.prg` / `load` / `crt` | upload and start a program or cartridge |
| `c64 sid FILE.sid [SONG]` / `mod FILE.mod` | play music |
| `c64 mount FILE.d64 [a\|b]` / `unmount` | disk images |
| `c64 peek ADDR [LEN]` / `poke ADDR BYTE...` | read / write memory (hex) |
| `c64 config [CAT [ITEM [VALUE]]]` / `save` | read or change settings, save to flash |
| `c64 reset` / `reboot` / `pause` / `resume` / `menu` | machine control |
| `c64 find [--save]` | find Ultimates on the local network |
| `c64 info` / `drives` | status (including whether the DMA service is used) |
| `c64 view` / `shot` | the Ultimate's own video stream: the real VIC picture at 50 fps (needs wired Ethernet), keys go to the C64, **Ctrl-]** quits |

```
$ c64 type '10 print "hello! ";\n20 goto 10\nrun\n'
$ c64 stop
$ c64 screen
+----------------------------------------+
|HELLO! HELLO! HELLO! HELLO! HELLO! HELLO|
|...                                     |
|BREAK IN 10                             |
|READY.                                  |
+----------------------------------------+
```

## Build loop

Write 6502 code on your computer, see it run on the real C64 a moment after you save:

```
c64 pview                      # in one terminal split: the C64 screen
c64 watch hello.asm            # in another: rebuild + run on every save
```

Errors come as `file:line:col` and nothing is sent. The program starts in about 0.1 s from the READY prompt,
because `c64` writes it into RAM and types `RUN` instead of resetting the C64 (the Ultimate's own run command
takes 1.8 s). With kitty, `extras/c64-studio hello.asm` opens the whole layout from the screenshot above.

More, including Neovim `:make` and other assemblers: **[docs/build-loop.md](docs/build-loop.md)**.

## Screenshots

![m64demo running on a C64 Ultimate](docs/m64demo.png)

*[examples/m64demo](examples/m64demo): PETSCII logo, 10 PRINT maze, sine-wave sprites and SID music, captured with `c64 pshot`.*

![Astra by mrdoob, started with c64 crt, shown in c64 pview](docs/astra-crt.png)

![Astra by mrdoob in c64 pview](docs/astra-gallery.png)

*[Astra](https://x.com/mrdoob/status/2131945561448452247) by mrdoob: started with `c64 crt astra.crt`, its
multicolor bitmaps shown by the software VIC over Wi-Fi.*

![c64 pview: the real C64 screen in kitty over Wi-Fi](docs/pview-basic.png)

*`c64 pview` in kitty: typing goes to the C64.*

![Esc in pview presses RUN/STOP](docs/pview-run-stop.png)

*Esc in pview is RUN/STOP: `BREAK IN 10`.*

## Docs

- [docs/build-loop.md](docs/build-loop.md): assembling, fast start, Neovim, the kitty layout, the examples
- [docs/how-it-works.md](docs/how-it-works.md): the software VIC, typing and RUN/STOP, the DMA service,
  discovery, and what the Ultimate's API can and can't do

## Status

Tested on a C64 Ultimate (firmware 1.1.0, Wi-Fi): `pview`/`pshot` (text, sprites, bitmap), `tview`, `screen`,
`type`, `stop`, `asm`/`watch`/`run` (fast and reset route), `peek`, `poke`, `pause`/`resume`, `config`, `find`,
`info`, `sid`, `crt`, DMA writes and fallback. Written from the API docs but not yet tried: `load`, `mod`,
`mount`, `view`, `shot`.

API reference: https://1541u-documentation.readthedocs.io/en/latest/api/api_calls.html

## License

MIT
