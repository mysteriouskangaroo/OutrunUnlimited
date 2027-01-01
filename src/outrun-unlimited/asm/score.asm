 ; Four ABCDs at 7340 still add each award. Only an outgoing carry
 ; needs this fifth byte. Keep the original four bytes in place.
ScoreLow    equ $60884
ScoreHigh   equ $607c8
PeakHigh    equ $607c9
ClearScore:
    clr.l ScoreLow
    clr.w ScoreHigh
    clr.l $60888
    rts

CarryScore:
    cmpi.b #9,ScoreHigh
    bhs.s LimitScore
    addq.b #1,ScoreHigh
    rts
LimitScore:
    move.l #$99999999,ScoreLow
    rts

 ; D0 holds the low eight digits. Keep the session peak coherent
 ; across a carry even though the lower longword has gone down.
CheckPeak:
    lea $60888,a0
    move.w d1,-(sp)
    move.b ScoreHigh,d1
    cmp.b PeakHigh,d1
    blo.s PeakDone
    bhi.s SetPeak
    cmp.l (a0),d0
    blo.s PeakDone
SetPeak:
    move.b d1,PeakHigh
    move.l d0,(a0)
PeakDone:
    move.w (sp)+,d1
    jmp $7382.l

 ; All three displays have an unused cell after the eighth digit.
 ; Keep the Rev B formatter for 0..99,999,999. Once the leading
 ; digit is live, all eight lower digits (including zeros) are visible.
HudScore:
    lea $11014e,a0
    move.l ScoreLow,d0
    moveq #2,d1
    move.l d2,-(sp)
    move.b ScoreHigh,d2
    bra.s FormatScore
PersonalScore:
    move.l ScoreLow,d0
    moveq #3,d1
    move.l d2,-(sp)
    move.b ScoreHigh,d2
    bra.s FormatScore
RecordScore:
    lea (a1),a0
    move.l (a2),d0
    moveq #0,d1
    move.l d2,-(sp)
    move.b 7(a2),d2
    andi.b #15,d2
FormatScore:
    bne.s NineDigits
    move.l (sp)+,d2
    jmp $7146.l
NineDigits:
    movem.l d3-d4,-(sp)
    ror.w #7,d1
    ori.w #$8130,d1
    move.w d1,d3
    add.b d2,d3
    move.w d3,(a0)+
    moveq #7,d4
NextDigit:
    rol.l #4,d0
    move.w d0,d3
    andi.w #15,d3
    add.w d1,d3
    move.w d3,(a0)+
    dbra d4,NextDigit
    movem.l (sp)+,d3-d4
    move.l (sp)+,d2
    rts

 ; Record +7 is the space after three initials. D0B8 reads +4..6
 ; and D3D0 edits those same three bytes. Keep the factory $20 for
 ; eight or fewer digits. Both the insertion shift and the attract
 ; swap already copy the entire 14-byte record.
StartRecord:
    move.l d0,(a4)+
    move.l #$20202020,(a4)+
    move.b ScoreHigh,d0
    or.b d0,-1(a4)
    rts

CompareScores:
    move.l ScoreLow,d0
    move.l d2,-(sp)
    move.b ScoreHigh,d2
    ori.b #$20,d2
NextRank:
    cmp.b 7(a0),d2
    bhi.s RankFound
    blo.s BelowRecord
    cmp.l (a0),d0
    bhs.s RankFound
BelowRecord:
    addq.w #1,d7
    lea 14(a0),a0
    dbra d1,NextRank
RankFound:
    move.l (sp)+,d2
    jmp $d334.l

 ; Operator bookkeeping. The spare bytes after the two extrema
 ; are inside the checksummed 67800 block, mirrored by 7E6E and
 ; zeroed by the service clear at 1937C. The total is binary, 64 bits.
TopHigh     equ $67840
LowHigh     equ $67841
AuditScore:
    move.l ScoreLow,d0
    move.b ScoreHigh,d1
    cmp.b TopHigh,d1
    blo.s CheckLow
    bhi.s NewTop
    cmp.l $67838,d0
    blo.s CheckLow
NewTop:
    move.b d1,TopHigh
    move.l d0,$67838
CheckLow:
    cmpi.w #1,$6780e
    beq.s NewLow
    cmp.b LowHigh,d1
    bhi.s AddTotal
    blo.s NewLow
    cmp.l $6783c,d0
    bhs.s AddTotal
NewLow:
    move.b d1,LowHigh
    move.l d0,$6783c
AddTotal:
    jsr $19686.l
    moveq #0,d1
    move.b ScoreHigh,d1
    bra.s CountHundreds
AddHundred:
    addi.l #100000000,d0
CountHundreds:
    dbra d1,AddHundred
    jmp $7f00.l

 ; 19656 still divides the 64-bit total by the number of games.
 ; Split the quotient before converting its low eight digits to BCD.
AuditAverage:
    move.l d4,-(sp)
    moveq #0,d4
NextHundred:
    cmpi.l #100000000,d0
    blo.s ConvertAverage
    subi.l #100000000,d0
    addq.b #1,d4
    bra.s NextHundred
ConvertAverage:
    jsr $1974a.l
    move.l d0,(a6)
    lea $110464,a0
    lea (a6),a1
    moveq #0,d0
    move.b d4,d1
    movem.l (sp)+,d4
    bra.s ShowAudit
AuditTop:
    move.b TopHigh,d1
    bra.s ShowAudit
AuditLow:
    move.b LowHigh,d1
ShowAudit:
    beq.s ShortAudit
    andi.w #15,d1
    ori.w #$30,d1
    move.w d1,-2(a0)
    jmp $19892.l
ShortAudit:
    jmp $1988c.l
