# How it works

c64ctl talks to the Ultimate firmware over the network: mostly its REST API (HTTP, port 80), optionally its
DMA service (TCP port 64) and its ident service (UDP port 64). Everything here was measured on a C64 Ultimate
(firmware 1.1.0) on Wi-Fi.

## What the network gives you

- **The REST API** can read and write any memory, pause and resume the CPU, reset, run programs and change
  settings. The server answers **one request at a time and closes every connection**: about 30 ms per request
  on Wi-Fi, whatever the size up to a few KB (16 KB take about 80 ms). Parallel requests break it (truncated
  responses), so c64ctl never sends them. Fewer requests mean more speed, everywhere.
- **The video stream** (`/v1/streams/video:start`, UDP port 11000) fails on Wi-Fi with "No Operational Network
  Interface"; starting it over the DMA service sends nothing either. It needs the wired Ethernet port, and
  there it works: `c64 view` shows the real VIC picture at the full 50 fps (PAL), border included.
  Each 780-byte UDP packet has a 12-byte header (sequence, frame, line with bit 15 set on the last packet of a
  frame, 384 pixels per line, 4 lines per packet, 4 bits per pixel, encoding 0) and then 4 lines of 4-bit color
  indexes, low nibble = left pixel. 68 packets make a 384×272 frame, about 2.5 MB/s.
- **The audio stream** (`/v1/streams/audio:start`, UDP port 11001) works the same way: 770-byte packets, a 2-byte
  sequence number, then 192 stereo frames of signed 16-bit little-endian PCM at the C64's rate (PAL 47,983 Hz),
  about 250 packets and 185 KB per second, uncompressed. `c64 view` pipes the PCM into `ffplay -nodisp` with
  non-blocking writes, so a stalled player drops sound but never freezes the picture.
  On macOS, the firewall must let the streams in: turn off "Block all incoming connections" and allow incoming
  connections for Homebrew's `Python.app` (allowing `python3` alone is not enough).

## pview: a software VIC-II

Since the video stream doesn't work over Wi-Fi, `pview` reads what the VIC-II reads and renders the picture on
your computer. Per frame, three requests:

1. `$D000-$D01D`: sprite positions, modes, scroll. It skips `$D01E/$D01F`, the sprite collision registers,
   because reading them clears them and would break collision detection in games.
2. `$D020-$DBE7`: border and background colors and the rest of the VIC registers, through to color RAM.
3. One span of the current 16K VIC bank covering only what's in use: screen RAM, charset or bitmap, and the
   sprite data (sprite pointers from the previous frame). `$DD00`, which selects the bank, is read once a
   second.

In banks 0 and 2 the VIC sees the character ROM at `$1000-$1FFF`, which the API can't read; it comes from a
local copy (found automatically in a VICE install). The frame is 384x272 palette indices, sent to kitty as an
indexed PNG.

It renders text, multicolor text, extended color text, hires and multicolor bitmap, all 8 sprites (expansion,
multicolor, priority behind the foreground), smooth scroll and the 38-column/24-row borders. About 11 fps on
Wi-Fi.

What it can't show: it takes **one snapshot of the registers per frame**, so anything that changes them while
the frame is drawn is lost: raster splits, raster bars, FLI, open borders, sprite multiplexers. Custom ROMs or
cartridges that change the character set ROM won't match either.

`tview` is the simple version: screen RAM and color RAM as truecolor text, about 13 fps, text screens only.

## Typing

Keys go into the KERNAL keyboard buffer (`$0277`, count in `$C6`), 10 at a time, only when the buffer is
empty. ASCII becomes PETSCII; RETURN, DEL, the cursor keys, HOME and F1/F3/F5/F7 are mapped.

## RUN/STOP

RUN/STOP isn't in the keyboard buffer: the KERNAL reads it straight from the keyboard matrix into `$91`, and
the next interrupt overwrites anything written there. But every STOP check goes through the KERNAL STOP vector
at `$0328` (normally `$F6ED`). So `c64 stop`:

1. writes a one-shot routine to free RAM at `$02A7`:
   ```asm
   lda #$7f                ; "RUN/STOP is pressed"
   sta $91
   lda #<orig              ; put the vector back
   sta $0328
   lda #>orig
   sta $0329
   jmp orig                ; the normal STOP check, which now sees it
   ```
2. pauses the CPU, points `$0328` at it and resumes (so the CPU never sees half a vector),
3. waits 150 ms. Nothing calls STOP at the READY prompt, so if the hook hasn't fired by then, it's removed
   again, like a key press nobody read. (Without this, the next `RUN` would break at once, and the STOP routine
   would eat typed keys.)

`orig` is whatever the vector pointed to, so a program that disabled RUN/STOP keeps it disabled. It works for
BASIC and for any program that calls the KERNAL STOP routine; programs that scan the keyboard themselves won't
notice.

## The DMA service (optional)

A persistent TCP connection to port 64 with a small binary protocol (from the firmware's `socket_dma.cc`): a
16-bit command, a 16-bit length, the payload. It authenticates with the network password (`0xFF1F`) and can
write memory (`0xFF06`), fill the keyboard buffer (`0xFF03`), load and run programs, reset, and more.

- A write takes about 8 ms instead of about 30 ms over HTTP. Each write is followed by an IDENTIFY in the same
  packet, and c64ctl waits for its answer, so the write is done before the next HTTP request goes out.
  `TCP_NODELAY` matters: without it, Nagle's algorithm and delayed ACKs made each write take about 250 ms.
- It has **no memory-read command**, so `pview` reads over HTTP either way.
- The firmware serves **one DMA client at a time and pauses 2 s after each disconnect**. So only long sessions
  (`pview`, `tview`, `watch`, long `type` texts) open it; one-off commands stay on HTTP. A second `c64` falls
  back to HTTP within about a second while another holds the connection.
- In numbers: about 8.4 instead of 6.6 fps in `pview` while typing. Nice, not essential.

Turn it off with `dma = off` in the config or `C64_DMA=off`.

## Discovery

The ident service answers a UDP packet `json` on port 64 with product, firmware, hostname and whether a
password is set. Broadcasts don't reach a C64 Ultimate on Wi-Fi, so `c64 find` asks every address of the local
/24 directly and collects the answers for 1.5 s.
