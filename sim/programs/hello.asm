; hello.asm: shows "HELLO" with the monitor procedure PRINT, then counts key presses with CI and LBYTE.
; Our own test program for the simulator (assembled by hand into hello.hex).
        org  0C000h
        ld   sp,0FF66h      ; C000  31 66 FF
        ld   hl,text        ; C003  21 15 C0
        call 01D4h          ; C006  CD D4 01   PRINT
        db   53h            ; C009  5 characters, the last one at position 3
        ld   b,0            ; C00A  06 00
loop:   call 0FFC6h         ; C00C  CD C6 FF   CI: wait for a key
        inc  b              ; C00F  04
        ld   a,b            ; C010  78
        rst  18h            ; C011  DF         LBYTE
        db   20h            ; C012  2 digits from position 0
        jr   loop           ; C013  18 F7
text:   db   76h,79h,38h,38h,3Fh,0FFh   ; C015  H E L L O, end
