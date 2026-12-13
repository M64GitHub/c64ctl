# The build loop

Write 6502 code on your computer, see it run on the real C64 a moment after you save.

![Live coding on a real C64 Ultimate over Wi-Fi](studio.png)

```
c64 pview                      # the C64 screen
c64 watch hello.asm            # rebuild + run on every save
c64 asm hello.asm              # build + run once
```

## Assembling

`c64 asm` assembles with [64tass](https://sourceforge.net/projects/tass64/) (`64tass -C -a -B -Wall -q`), writes
the `.prg` next to the source, and sends it to the C64. When the build fails, it prints the assembler's
messages as `file:line:col`, sends nothing, and exits with status 1.

- `--no-run`: only build.
- `--reset`: start the program the slow, clean way (see below).

Another assembler works through the config (`~/.config/c64ctl/config`) or `C64_ASM`, with `{src}` and `{prg}`
as placeholders:

```
asm = acme -f cbm -o {prg} {src}
asm = java -jar ~/KickAss.jar {src} -o {prg}
```

`c64 watch` rebuilds when the source or any `.asm`, `.s`, `.inc`, `.i`, `.a`, `.src`, `.bin`, `.sid` file in
the same folder changes, so includes and binary data count too.

## Fast start

The Ultimate's own run command (`/v1/runners:run_prg`) resets the C64, waits for BASIC to boot and then loads
the program: always about 1.8 s, even with the "Fast Reset" setting on. That's too slow for a build loop, so
`c64` does what you'd do by hand:

1. Check that BASIC sits at the READY prompt: direct mode (`$9D` = `$80`) and the cursor waiting for input
   (`$CC` = 0).
2. If not, press RUN/STOP (see [how-it-works.md](how-it-works.md)) and check again.
3. Write the program straight into RAM at its load address.
4. For a BASIC start at `$0801`, set the end-of-program pointer (`$2D/$2E`) the way LOAD would.
5. Type clear-screen and `RUN` (or `SYS <address>` for machine code elsewhere) into the keyboard buffer.

| Situation | Time |
|---|---|
| C64 at READY | about 0.1 s |
| your previous build still running, stopped with RUN/STOP | about 0.45 s |
| a program that never checks RUN/STOP: falls back to the reset route | about 3 s |
| `--reset` | 1.8 s |

**Make Esc work for your program:** call the KERNAL STOP routine in your main loop. Then Esc in pview (and
`c64 stop`) returns to BASIC, and every rebuild takes the fast route:

```asm
        jsr $ffe1               ; KERNAL STOP: Z=1 when RUN/STOP
        bne mainloop
        rts                     ; back to BASIC
```

Programs loading below `$0801` or reaching into `$D000` and above always take the reset route.

## Neovim

Build with `:make`; errors land in the quickfix list (`:copen`, `]q`):

```lua
vim.api.nvim_create_autocmd("FileType", { pattern = { "asm", "64tass" }, callback = function()
  vim.opt_local.makeprg = "c64 asm %"
  vim.opt_local.errorformat = "%f:%l:%c: %trror: %m,%f:%l:%c: %tarning: %m,%-G%.%#"
end })
```

## The kitty layout

[`extras/c64-studio`](../extras/c64-studio) opens the layout from the screenshot: Neovim top left, `c64 watch`
below it, `c64 pview` on the right.

```
extras/c64-studio examples/m64demo/m64demo.asm
```

It needs kitty's remote control in `kitty.conf`:

```
allow_remote_control yes
listen_on unix:/tmp/mykitty
enabled_layouts splits,stack
```

## Examples

- [examples/hello.asm](../examples/hello.asm): the smallest useful program: text, a border that cycles with
  the raster, and the STOP check.
- [examples/m64demo](../examples/m64demo): the M64 logo in PETSCII quarter blocks with a color glint, a 10 PRINT
  maze with a diagonal color wave, rainbow text, a snake of 8 multicolor sprites on a Lissajous path, and
  music: *Club64* by Mario64 (F4CG, 2018). The knobs at the top of `m64demo.asm` (border, colors, sprite speed,
  color tables, `MUSIC = false`) are made for live editing.

  The tune loads at `$e000`, under the KERNAL ROM. The PRG carries it compactly after the code and copies it
  there at startup (writes always reach the RAM under a ROM), so the PRG ends below `$d000` and `c64 watch`
  keeps the fast start. `play` runs once per frame with the KERNAL switched out (`$01` = `$35`) and interrupts
  off, because an IRQ would otherwise jump through `$fffe` in RAM. Everything per frame (music, sprites, about
  1500 color RAM writes) ends around raster line 196 of 312, so it holds 50 Hz.

  `gen_data.py` turns a pixel-art PNG into the PETSCII data (`data.inc`); it looks up the 16 quarter-block
  characters in the real character ROM instead of hardcoding screen codes:

  ```
  ./gen_data.py logo.png 48 18 > data.inc      # PNG on a 48x18 pixel grid -> 24x9 characters
  ```

![m64demo](m64demo.png)
