# c64ctl

Remote control for the **Commodore 64 Ultimate** (and other Ultimate-64 based machines) from your terminal,
over the network, using the Ultimate's REST API.

**Works over Wi-Fi, with no cable and no monitor.** The C64 Ultimate's built-in video stream only works on
wired Ethernet, so `c64 pview` rebuilds the picture itself: a software VIC-II reads screen, color RAM, charset,
bitmap and sprites over Wi-Fi and draws the real C64 screen in your terminal at about 10 fps.

One Python file, standard library only. See the C64's screen in your terminal, type on it, press RUN/STOP,
run programs, play SIDs, peek and poke memory.

![c64 pview: the real C64 screen in kitty over Wi-Fi](docs/pview-basic.png)

*`c64 pview`: the C64 Ultimate's screen in a kitty window over Wi-Fi, about 10 fps. Typing goes to the C64.*

![Esc in pview presses RUN/STOP](docs/pview-run-stop.png)

*Esc in pview is RUN/STOP: `BREAK IN 10`.*

```
$ c64 type '10 print "hello! ";\n20 goto 10\nrun\n'
$ c64 stop
$ c64 screen
+----------------------------------------+
|HELLO! HELLO! HELLO! HELLO! HELLO! HELLO|
|! HELLO! HELLO! HELLO! HELLO! HELLO! HEL|
|...                                     |
|BREAK IN 10                             |
|READY.                                  |
+----------------------------------------+
```

## Setup

1. On the C64, open the Ultimate menu → **Network Services & Timezone** and enable
   **Web Remote Control Service** (optionally set a network password).
   Then **Save to Flash**, otherwise the settings are gone after a power cycle.
2. Put `c64` on your `PATH` (e.g. `ln -s "$PWD/c64" ~/bin/c64`). Needs Python 3.
3. Find your C64: `c64 find` lists every Ultimate on your network, and `c64 find --save` stores it as the
   host (needs **Ultimate Ident Service** enabled). With no host configured, `c64` looks for it on every
   call by itself. Or set it by hand, in `~/.config/c64ctl/config`:

   ```
   host = 192.168.1.64
   password = secret              # or: password_file = ~/c64/passwd
   ```

   or with environment variables `C64_HOST` and `C64_PASSWORD`.

   Optional: enable **Ultimate DMA Service** too. `c64` detects it and uses it for faster writes (typing,
   RUN/STOP) in long sessions. Without it, everything works over HTTP. `c64 info` shows which one is in use.

   `pview`/`pshot` need the C64 character ROM (`chargen`, 4096 bytes). It's found automatically if
   [VICE](https://vice-emu.sourceforge.io/) is installed; otherwise add `chargen = /path/to/chargen`.

## Commands

| Command | What it does |
|---|---|
| `c64 tview` | text-mode remote desktop: the C64 screen in color in your terminal, keys go to the C64. **Esc** = RUN/STOP, **Ctrl-]** quits |
| `c64 pview` | **pixel** remote desktop over Wi-Fi via a software VIC (kitty graphics protocol), keys go to the C64, Esc = RUN/STOP |
| `c64 pshot [file.png]` | screenshot via the software VIC |
| `c64 view` | full-pixel live screen via the Ultimate video stream (kitty graphics protocol) |
| `c64 shot [file.png]` | screenshot from the video stream |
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

## Build loop

Write 6502 code on your computer, see it run on the real C64 a moment after you save:

```
c64 pview                      # in one terminal split: the C64 screen
c64 watch hello.asm            # in another: rebuild + run on every save
```

`c64 asm` assembles with [64tass](https://sourceforge.net/projects/tass64/) (`64tass -C -a -B -Wall`),
prints errors as `file:line:col`, and sends nothing when the build fails. Another assembler works through
the config, with `{src}` and `{prg}` as placeholders:

```
asm = acme -f cbm -o {prg} {src}
```

**Fast start:** the Ultimate's own run command resets the C64 and takes about 1.8 s. When the C64 is at the
READY prompt (`$9D`=`$80`, `$CC`=0), `c64` writes the program straight into RAM, sets the BASIC end pointer
and types `RUN` (or `SYS` for machine code at another address): about 0.1 s. A running program is stopped
with RUN/STOP first (about 0.4 s total). Programs that never check RUN/STOP fall back to the reset route;
`--reset` forces it. Call the KERNAL STOP routine (`jsr $ffe1`) in your main loop and Esc stops your program
too. See [examples/hello.asm](examples/hello.asm).

**Neovim:** build with `:make`, errors land in the quickfix list:

```lua
vim.api.nvim_create_autocmd("FileType", { pattern = { "asm", "64tass" }, callback = function()
  vim.opt_local.makeprg = "c64 asm %"
  vim.opt_local.errorformat = "%f:%l:%c: %trror: %m,%f:%l:%c: %tarning: %m,%-G%.%#"
end })
```

### Example: m64demo

[examples/m64demo](examples/m64demo): the M64 logo in PETSCII quarter blocks with a color glint, a 10 PRINT
maze with a color wave, rainbow text and a snake of 8 multicolor sprites on a Lissajous path. The knobs at the
top of `m64demo.asm` (border, colors, sprite speed) are made for live editing with `c64 watch`.
`gen_data.py` turns a pixel-art PNG into the PETSCII data, looking up the quarter-block characters in the real
character ROM.

![m64demo running on a C64 Ultimate, captured with c64 pshot](docs/m64demo.png)

## How some of it works

- **`tview`** polls screen RAM (bank and address from `$DD00`/`$D018`), color RAM `$D800` and `$D020`/`$D021`
  over HTTP and draws it with truecolor ANSI. Around 13 fps over Wi-Fi. Text screens only: bitmaps, sprites
  and custom charsets don't show.
- **`pview`** is a software VIC-II. The video stream doesn't work over Wi-Fi, but the REST API can read
  memory, so it reads what the VIC reads and renders it on your machine: `$D000-$D01D` and `$D020-$D02E`
  (skipping the collision registers `$D01E/$D01F`, which clear on read), color RAM, and only the parts of the
  16K VIC bank in use (screen, charset or bitmap, sprite data) in one request. The Ultimate serves one HTTP
  request at a time and closes each connection, so fewer requests = more fps: about 11 fps over Wi-Fi.
  Renders text, multicolor text, ECM, hires and multicolor bitmap, all 8 sprites (expansion, multicolor,
  priority), smooth scroll and 38/24 borders. It takes one snapshot of the registers per frame, so raster
  splits, FLI, open borders and other mid-frame tricks don't show.
- **Typing** writes PETSCII into the KERNAL keyboard buffer (`$0277`, count in `$C6`), 10 keys at a time.
- **RUN/STOP** isn't in the keyboard buffer, and `$91` gets overwritten by the next IRQ. So `c64 stop`
  writes a one-shot routine to `$02A7`, pauses the CPU, points the KERNAL STOP vector (`$0328`) at it and
  resumes. The routine reports STOP once and restores the original vector (so a program that disabled
  RUN/STOP stays that way). If nothing calls STOP within 150 ms (e.g. at the READY prompt), the hook is
  removed again, like a real key press that nobody read. Works for BASIC and anything that calls the KERNAL
  STOP routine; programs that scan the keyboard themselves won't notice.
- **DMA service** (TCP port 64, optional): one persistent, password-authenticated connection; a write takes
  about 8 ms instead of about 30 ms per HTTP request. The Ultimate serves one DMA client at a time and pauses
  2 s after each disconnect, so only long-running commands (`pview`, `tview`, long `type` texts) open it, and
  a second `c64` falls back to HTTP while one holds it. It has no memory-read command, so `pview` reads over
  HTTP either way. Turn it off with `dma = off` in the config or `C64_DMA=off`.
- **Discovery** uses the ident service (UDP port 64). Broadcasts don't reach a C64 Ultimate on Wi-Fi, so
  `c64 find` asks every address in the local /24 directly; it takes about 1.5 s.
- **`view` / `shot`** ask the Ultimate to stream VIC frames over UDP (port 11000). On a C64 Ultimate connected
  by Wi-Fi this fails with "No Operational Network Interface"; it probably needs the wired Ethernet port.
  Untested so far.

## Status

Tested on a C64 Ultimate (firmware 1.1.0, Wi-Fi): `info`, `screen`, `tview`, `type`, `stop`, `peek`, `poke`,
`pause`/`resume`, `config`, `pview`/`pshot` (text, sprites, bitmap), `find`, DMA writes and fallback, `asm`/`watch`/`run` (fast and reset route). Written from the API docs but not yet tried: `load`, `crt`, `sid`, `mod`,
`mount`, `view`, `shot`.

API reference: https://1541u-documentation.readthedocs.io/en/latest/api/api_calls.html

## License

MIT
