# c64ctl

Remote control for the **Commodore 64 Ultimate** (and other Ultimate-64 based machines) from your terminal,
over the network, using the Ultimate's REST API.

One Python file, standard library only. See the C64's screen in your terminal, type on it, press RUN/STOP,
run programs, play SIDs, peek and poke memory.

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
3. Tell it where your C64 is, in `~/.config/c64ctl/config`:

   ```
   host = 192.168.1.64
   password = secret              # or: password_file = ~/c64/passwd
   ```

   or with environment variables `C64_HOST` and `C64_PASSWORD`.

## Commands

| Command | What it does |
|---|---|
| `c64 tview` | text-mode remote desktop: the C64 screen in color in your terminal, keys go to the C64. **Esc** = RUN/STOP, **Ctrl-]** quits |
| `c64 view` | full-pixel live screen via the Ultimate video stream (kitty graphics protocol) |
| `c64 shot [file.png]` | screenshot from the video stream |
| `c64 screen` | print the text screen once |
| `c64 type TEXT` | type into the keyboard buffer (`\n` = RETURN) |
| `c64 stop` | press RUN/STOP |
| `c64 run FILE.prg` / `load` / `crt` | upload and start a program or cartridge |
| `c64 sid FILE.sid [SONG]` / `mod FILE.mod` | play music |
| `c64 mount FILE.d64 [a\|b]` / `unmount` | disk images |
| `c64 peek ADDR [LEN]` / `poke ADDR BYTE...` | read / write memory (hex) |
| `c64 config [CAT [ITEM [VALUE]]]` / `save` | read or change settings, save to flash |
| `c64 reset` / `reboot` / `pause` / `resume` / `menu` | machine control |
| `c64 info` / `drives` | status |

## How some of it works

- **`tview`** polls screen RAM (bank and address from `$DD00`/`$D018`), color RAM `$D800` and `$D020`/`$D021`
  over HTTP and draws it with truecolor ANSI. Around 13 fps over Wi-Fi. Text screens only: bitmaps, sprites
  and custom charsets don't show.
- **Typing** writes PETSCII into the KERNAL keyboard buffer (`$0277`, count in `$C6`), 10 keys at a time.
- **RUN/STOP** isn't in the keyboard buffer, and `$91` gets overwritten by the next IRQ. So `c64 stop`
  writes a one-shot routine to `$02A7`, pauses the CPU, points the KERNAL STOP vector (`$0328`) at it and
  resumes. The routine reports STOP once and restores the vector to `$F6ED`. Works for BASIC and anything that
  calls the KERNAL STOP routine; programs that scan the keyboard themselves won't notice.
- **`view` / `shot`** ask the Ultimate to stream VIC frames over UDP (port 11000). On a C64 Ultimate connected
  by Wi-Fi this fails with "No Operational Network Interface"; it probably needs the wired Ethernet port.
  Untested so far.

## Status

Tested on a C64 Ultimate (firmware 1.1.0, Wi-Fi): `info`, `screen`, `tview`, `type`, `stop`, `peek`, `poke`,
`pause`/`resume`, `config`. Written from the API docs but not yet tried: `run`, `load`, `crt`, `sid`, `mod`,
`mount`, `view`, `shot`.

API reference: https://1541u-documentation.readthedocs.io/en/latest/api/api_calls.html

## License

MIT
