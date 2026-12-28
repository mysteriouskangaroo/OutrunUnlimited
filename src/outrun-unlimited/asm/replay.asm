 ; Z80 overlay for epr-10187.88. Use the existing assembler for raw
 ; opcode bytes. Z80 operands and dispatch pointers are little-endian.
 ; $074f dispatches $a6..$a8 through $0c11..$0c16, formerly three
 ; pointers to RET. $0048 jumps back to $0039, leaving $004b..$0065
 ; free before NMI. Each entry resets the music channels via $0561,
 ; then rejoins its track initializer AFTER the write to $f808 bit 0.
 ; The first play keeps the normal countdown and GO sounds.
Base equ $004b
Center:
    dc.b $cd,$61,$05,$c3,$8c,$07   ; CALL $0561 / JP $078c
Right:
    dc.b $cd,$61,$05,$c3,$a1,$07   ; CALL $0561 / JP $07a1
Left:
    dc.b $cd,$61,$05,$c3,$c3,$07   ; CALL $0561 / JP $07c3
    dc.b Base,0,Base+Right-Center,0,Base+Left-Center,0
