 ; OutRun Unlimited - Rev B main CPU. Runs from the second populated pair.
GameState   equ $6080c
Mode        equ $60600       ; word, also identifies the resident records
MenuOpen    equ $60602
Selection   equ $60604
Ordinal     equ $60606       ; zero based, only used in live Unlimited
Inactive    equ $60620       ; 20 x 14 bytes, separate from the working records
Records     equ $6046e
Row         equ $260002
Slot        equ $260038
PathBits    equ $60bea
History     equ $60c00
RatioIndex  equ $260786
ShiftTicks  equ $26078e
CarryTicks  equ $260798

InitializeTables:
    jsr $d17a.l
    lea Records,a0
    lea Inactive,a1
    moveq #69,d0
CopyDefaults:
    move.l (a0)+,(a1)+
    dbra d0,CopyDefaults
    lea $67f00,a7
    jmp $7b80.l

 ; State 6. Use a fresh Start edge, including when Start entered this state.
ModeMenu:
    move.w #-1,$60b5e
    tst.w MenuOpen
    bne.w ReadChoice
    jsr $8494.l
    clr.w Selection
    move.w #1,MenuOpen
    lea MenuHeading(pc),a0
    jsr $c536.l
    lea MenuGuide(pc),a0
    jsr $c536.l
    bsr.w DrawChoice
    rts
ReadChoice:
    move.w Selection,d1
    cmpi.b #$98,$60892
    blo.s CheckLeft
    move.w #1,Selection
    bra.s CheckChanged
CheckLeft:
    cmpi.b #$68,$60892
    bhi.s CheckChanged
    clr.w Selection
CheckChanged:
    cmp.w Selection,d1
    beq.s WaitStart
    bsr.w DrawChoice
WaitStart:
    btst #3,$260077
    bne.s MenuReturn
    btst #3,$260076
    beq.s MenuReturn
    clr.w MenuOpen
    clr.w Ordinal
    move.w Selection,d0
    cmp.w Mode,d0
    beq.s BeginRadio
    move.w d0,Mode
    lea Records,a0
    lea Inactive,a1
    moveq #69,d0
SwapRecord:
    move.l (a0),d1
    move.l (a1),(a0)+
    move.l d1,(a1)+
    dbra d0,SwapRecord
BeginRadio:
    jmp $b34a.l
MenuReturn:
    rts
DrawChoice:
    lea ClassicText(pc),a0
    jsr $c536.l
    lea MarkerClassic(pc),a0
    tst.w Selection
    beq.s DrawMarker
    lea MarkerUnlimited(pc),a0
DrawMarker:
    jmp $c526.l
MarkerClassic:
    dc.l $1105c0
    dc.w 23,$8600
    dc.b '=======                 '
MarkerUnlimited:
    dc.l $1105c0
    dc.w 23,$8600
    dc.b '              ========= '
MenuHeading:
    dc.w $024e
    dc.b 6,10,'SELECT MODE'
    even
ClassicText:
    dc.w $0440
    dc.b 6,22,'CLASSIC       UNLIMITED'
    even
MenuGuide:
    dc.w $0742
    dc.b 6,21,'STEER THEN PRESS START'
    even

 ; During clutch engagement a shift must not freeze a short launch ratio.
 ; Both the grid and crash recovery pass this point. Preserve stationary revs.
LaunchRatio:
    move.w RatioIndex,d1
    cmpi.w #16,d1
    bhs.s RatioReady
    tst.w $260768
    beq.s RatioReady
    tst.w ShiftTicks
    beq.s RatioReady
    addq.w #1,d1
    move.w d1,RatioIndex
RatioReady:
    rts
SelectRatio:
    cmpi.w #62,d1
    bne.s NormalRatio
    tst.w Mode
    beq.s NormalRatio
    cmpi.w #12,GameState
    bne.s NormalRatio
    move.w #$558,d1
    bra.s SaveRatio
NormalRatio:
    move.w (a0,d1.w),d1
SaveRatio:
    move.w d1,$260780
    rts
CapSpeed:
    tst.w Mode
    beq.s NativeLimit
    cmpi.w #12,GameState
    bne.s NativeLimit
    cmpi.l #$014d0000,d2
    ble.s WithinLimit
    move.l #$014d0000,d2
WithinLimit:
    rts
NativeLimit:
    cmp.l $e2e4.l,d2
    ble.s WithinLimit
    move.l $e2e4.l,d2
    rts

 ; Leave normal throttle, brake and wheel penalties alone. Only intercept
 ; the shift path and its extended cached delta. The last tick counts too.
ShiftFrame:
    tst.w ShiftTicks
    bne.s InShift
    tst.w CarryTicks
    beq.s RegularRevs
    tst.w $60b1a
    bne.s DirtCarry
    cmpi.w #16,RatioIndex
    bhs.s RegularRevs
    clr.w CarryTicks
RegularRevs:
    jmp $63b2.l
InShift:
    jsr $6752.l
    tst.w $60b1a
    bne.s DirtCarry
    cmpi.w #16,RatioIndex
    bhs.s NativeCarry
    tst.w $260768
    beq.s NativeCarry
    clr.w CarryTicks
    tst.l d4
    ble.s AfterCarry
    clr.l d4
    bra.s AfterCarry
DirtCarry:
    clr.w CarryTicks
    cmpi.w #160,$260068
    bls.s RegularDirt
    jsr $67e4.l
    bra.s AfterCarry
RegularDirt:
    ; $6752 may have clobbered D0 while testing extension eligibility.
    moveq #0,d0
    move.w $260788,d0
    swap d0
    clr.l d4
    bra.s RegularRevs
NativeCarry:
    jmp $63c8.l
AfterCarry:
    jmp $63d6.l

CheckFinish:
    tst.w Mode
    beq.s NativeFinish
    cmpi.w #12,GameState
    bne.s NativeFinish
    cmpi.w #14,Ordinal
    bhs.s Finish
    jmp $8780.l
NativeFinish:
    cmpi.w #3,Row
    ble.s Split
Finish:
    jmp $8724.l
Split:
    jmp $8780.l

 ; Keep the side flag for the road renderer. Palette and tile preview code
 ; adds eight before indexing the 40-byte course table, even on the last row.
SelectDestination:
    tst.w $260050
    ble.s RightHalf
    not.w $260312
RightHalf:
    tst.w Mode
    beq.s NativeChoice
    cmpi.w #12,GameState
    bne.s NativeChoice
    move.w Ordinal,d0
    addq.w #1,d0
    move.b Slots(pc,d0.w),d0
    subq.w #8,d0
    move.w d0,Slot
    jmp $8874.l
NativeChoice:
    tst.w $260312
    beq.s KeepSlot
    moveq #1,d0
    moveq #3,d1
    sub.w Row,d1
    beq.s AddSide
    asl.w d1,d0
AddSide:
    add.w d0,PathBits
    addq.w #1,Slot
KeepSlot:
    jmp $8874.l
Slots:
    dc.b 0,8,9,16,17,18,24,25,26,27,32,33,34,35,36
    even
RecordFork:
    lea History,a0
    tst.w Mode
    beq.s NativeRecord
    cmpi.w #12,GameState
    beq.s EndRecord
NativeRecord:
    addq.w #1,(a0)
    move.w (a0),d0
    add.w d0,d0
    move.w PathBits,(a0,d0.w)
EndRecord:
    jmp $8898.l

AdvanceStage:
    tst.w Mode
    beq.w NativeAdvance
    cmpi.w #12,GameState
    bne.w NativeAdvance
    addq.w #1,Ordinal
    move.w Ordinal,d0
    move.b Slots(pc,d0.w),d0
    move.w d0,Slot
    move.w d0,d1
    lsr.w #3,d1
    cmp.w Row,d1
    bne.s NewRow
    ; Preserve the previous lap for the checkpoint and start a fresh HUD lap.
    move.w d1,d2
    lsl.w #2,d2
    lea $60b3c,a0
    move.l (a0,d2.w),-4(a0,d2.w)
    clr.l (a0,d2.w)
    ; Sub $11d0 normally skips path selection when the row is unchanged.
    move.w #-1,$260004
NewRow:
    move.w d1,Row
    ; Display a legal route to this node in the original five-row map.
    andi.w #7,d0
    lea History,a0
    move.w d1,(a0)+
    moveq #0,d2
    moveq #8,d3
RouteLoop:
    move.w d2,(a0)
    addi.w #16,d2
    subq.w #1,d0
    bmi.s SkipBit
    add.w d3,d2
SkipBit:
    lsr.w #1,d3
    addq.l #2,a0
    subq.w #1,d1
    bne.s RouteLoop
    move.w d2,PathBits
    rts
NativeAdvance:
    addq.w #1,Row
    addq.w #8,Slot
    addi.w #16,PathBits
    rts
StageNumber:
    tst.w Mode
    beq.s NativeNumber
    move.w Ordinal,d0
    rts
NativeNumber:
    move.w Row,d0
    rts
AddTime:
    abcd -(a1),-(a0)
    bcc.s SetTraffic
    tst.w Mode
    beq.s SetTraffic
    move.b #$99,(a0)
SetTraffic:
    jmp $846e.l
TableHeading:
    lea ClassicHeading(pc),a0
    tst.w Mode
    beq.s HeadingDone
    lea UnlimitedHeading(pc),a0
HeadingDone:
    rts
ClassicHeading:
    dc.w $01ca
    dc.b 5,13,'CLASSIC SCORES'
    even
UnlimitedHeading:
    dc.w $01c8
    dc.b 5,15,'UNLIMITED SCORES'
    even

 ; Native $d58e still sums the five per-row tick totals. The current-lap
 ; display is reset independently. Give long runs a second minutes digit.
ShowRecordTime:
    lea 0(a6),a0
    tst.w Mode
    beq.s ShortTime
    cmpi.w #36000,d1
    blo.s ShortTime
    subi.w #36000,d1
    move.w #$8031,-2(a2)
ShortTime:
    jsr $806c.l
    move.w (a0)+,(a2)
    move.w #$5e,2(a2)
    move.w (a0)+,4(a2)
    move.w (a0)+,6(a2)
    move.w #$5f,8(a2)
    move.w (a0)+,10(a2)
    move.w (a0)+,12(a2)
    rts
RadioReady:
    ; The state-six dispatch falls through to the radio Start test in Rev B.
    ; Consume this edge once. The next tick can sample a new music choice.
    addq.w #1,GameState
    rts

 ; $db40/$db8e select foreground and background pages. $dc3e selects
 ; the opposite set to clear. Toggle even across consecutive same-row roads.
TilePageD1:
    move.w d0,-(sp)
    bsr.s TilePageD0
    move.w d0,d1
    move.w (sp)+,d0
    rts
TilePageD0:
    tst.w Mode
    beq.s OriginalPage
    cmpi.w #9,GameState
    blo.s OriginalPage
    cmpi.w #16,GameState
    bhi.s OriginalPage
    move.w Ordinal,d0
    rts
OriginalPage:
    move.w Row,d0
    rts

 ; Same eleven text cells as $6d58 clears. $c3a0 writes a five-cell
 ; number first. $c526 replaces its leading spaces up to column eight.
Cowredit:
    dc.l $110d34
    dc.w 8,$8600
    dc.b 'COWREDIT '
    even
Cowredits:
    dc.l $110d34
    dc.w 8,$8600
    dc.b 'COWREDITS'
    even
