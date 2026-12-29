 ; D2 is the magnitude of the scaled wheel input. Only the demo gets
 ; hysteresis. The previous Ferrari pose in $3a groups three grades
 ; per angle. Keep the current angle near either switch point, while
 ; still sampling slope and steering direction every draw.
FerrariAngle:
    cmpi.w #1,GameState
    bne.s PlayerAngle
    cmpi.w #16,d2
    blt.s ShallowAngle
    cmpi.w #20,d2
    bge.s DemoSharp
    cmpi.w #3,$3a(a5)
    blt.s ShallowAngle
    bra.s MiddleAngle
DemoSharp:
    cmpi.w #28,d2
    blt.s MiddleAngle
    cmpi.w #32,d2
    bge.s SharpAngle
    cmpi.w #6,$3a(a5)
    blt.s MiddleAngle
SharpAngle:
    adda.w #24,a0
MiddleAngle:
    adda.w #24,a0
ShallowAngle:
    jmp $9e98.l
PlayerAngle:
    cmpi.w #18,d2
    blt.s ShallowAngle
    jmp $9e88.l

 ; 60860 was already a word for menus and the finish routine. Use
 ; its high byte for the hundreds digit. No change to the tick phase.
SecondsLeft equ $60860
ShownSeconds equ $607c6       ; free word after BendFraction, IRQ4 display cache
StartSeconds:
    move.w #-1,ShownSeconds
    moveq #0,d1
    move.b (a1,d0.w),d1
    move.w d1,SecondsLeft
    rts

 ; At $8ff6 A1 points one past the BCD award. A0 points one past
 ; the seconds. Carry into the high byte, saturating only above 999.
CheckpointSeconds:
    move.w -2(a0),d0
    move.b -(a1),d1
    andi.b #$ef,ccr
    abcd d1,d0
    bcc.s CheckpointReady
    addi.w #$100,d0
    cmpi.w #$999,d0
    bls.s CheckpointReady
    move.w #$999,d0
CheckpointReady:
    move.w d0,-2(a0)          ; IRQ4 must see one complete BCD value
    jmp $846e.l

 ; $b74c supplied D1=1 and cleared X. Preserve the stock zero-second
 ; interval and the return flags tested by the state machine at $b578.
TickSeconds:
    move.w SecondsLeft,d0
    beq.s OutOfTime
    sbcd d1,d0
    bcc.s StoreSeconds
    subi.w #$100,d0
StoreSeconds:
    move.w d0,SecondsLeft
    moveq #-1,d0
    rts
OutOfTime:
    moveq #0,d0
    rts

 ; A0 points at the tens, D2 at the first double-height zero tile.
 ; Suppress only leading zeroes. In particular 100 needs both zeros.
ShowSeconds:
    move.w SecondsLeft,d0
    cmp.w ShownSeconds,d0
    bne.s RedrawSeconds
    rts
RedrawSeconds:
    move.w d0,ShownSeconds
    move.w d0,d1
    lsr.w #8,d0
    beq.s BlankHundreds
    add.w d0,d0
    add.w d2,d0
    move.w d0,-2(a0)
    addq.w #1,d0
    move.w d0,$7e(a0)
    bra.s ShowTens
BlankHundreds:
    clr.w -2(a0)
    clr.w $7e(a0)
ShowTens:
    move.w d1,d0
    andi.w #15,d0
    add.w d0,d0
    add.w d2,d0
    move.w d0,2(a0)
    addq.w #1,d0
    move.w d0,$82(a0)
    cmpi.w #$10,d1
    blo.s BlankTens
    andi.w #$f0,d1
    lsr.w #3,d1
    jmp $8264.l
BlankTens:
    jmp $8258.l

 ; Convert all three packed seconds digits to binary tenths in A4.
 ; Bypass the original two-digit converter, retaining the panel setup.
FinishSeconds:
    move.w d0,d2
    lsr.w #8,d2
    mulu.w #1000,d2
    move.w d0,d1
    andi.w #$f0,d1
    lsr.w #4,d1
    mulu.w #100,d1
    add.w d1,d2
    andi.w #15,d0
    mulu.w #10,d0
    add.w d0,d2
    add.w BonusDigit,d2
    move.w d2,(a4)
    jmp $9b1e.l

 ; The final animation can leave state 14 after about 1052 awards.
 ; From 60 s up pay 100 tenths per update. Even 999.9 needs only
 ; 94 batches plus 599 single tenths. $9a34 takes the final tenth
 ; of each batch. $7340 saturates the eight-digit score.
PaySeconds:
    cmpi.w #600,$60bda
    bhs.s AwardBatch
    tst.w $60bda
    beq.s DrawBonusSeconds
    jsr $9a8a.l
    bra.s DrawBonusSeconds
AwardBatch:
    move.l #$10000000,d0
    jsr $9a90.l
    bsr.s DrawBonusSeconds
    subi.w #99,$60bda
    rts

 ; Draw hundreds at x72 and let the original draw the decimal point
 ; and tenths. DIVU packs remainder:quotient. Keep leading zeroes
 ; blank, including both tile rows when the counter crosses 100.
DrawBonusSeconds:
    lea $110642,a0
    lea $80(a0),a3
    moveq #0,d1
    move.w $60bda,d1
    divu.w #1000,d1
    move.w d1,d0
    beq.s NoBonusHundreds
    add.w d0,d0
    jsr $9bf2.l
    bra.s BonusTens
NoBonusHundreds:
    move.w #$8420,(a0)+
    move.w #$8420,(a3)+
BonusTens:
    clr.w d1
    swap d1
    divu.w #100,d1
    move.l d1,d2
    clr.w d2
    swap d2
    divu.w #10,d2
    move.l d2,d3
    swap d3
    add.w d3,d3
    add.w d2,d2
    add.w d1,d1
    bne.s ShowBonusTens
    cmpi.w #1000,$60bda
    bhs.s ShowBonusTens
    jmp $9bcc.l
ShowBonusTens:
    jmp $9bd8.l
