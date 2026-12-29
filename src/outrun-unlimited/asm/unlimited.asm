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
    clr.w Selection
    move.w #1,MenuOpen
    ; The road generator trails the page change by several frames.
    ; Keep the display off until both halves have left the screen.
    move.w #5,DemoDelay
    bsr.w HideVideo
    bsr.w MenuSound
    bsr.w DrawModeScreen
    rts
ReadChoice:
    ; A new credit can skip the remaining demo ticks. Reveal only
    ; after the menu has replaced the old road and sprite list.
    tst.w DemoDelay
    beq.s MenuVisible
    subq.w #1,DemoDelay
    beq.s MenuReady
    rts
MenuReady:
    ; Five existing blank ticks give the Z80 time to initialize. Resume
    ; the IRQ2 command stream at the first packet and play the surf once.
    st $6090a
    move.w #$a4,d0
    jsr $56d4.l
    bsr.w RevealVideo
MenuVisible:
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
    clr.w SteerFraction
    jsr ResetTraffic.l
    clr.l RaceTicks
    clr.w SplitTicks
    clr.b Completed
    bsr.w RestoreMenuColors
    move.w Selection,d0
    bsr.w UseRecords
    jmp $b34a.l
MenuReturn:
    rts

 ; D0 = desired resident table. Both attract and player selection use the
 ; same exchange, so a credit interrupting either page is safe.
UseRecords:
    cmp.w Mode,d0
    beq.s RecordsReady
    move.w d0,Mode
    lea Records,a0
    lea Inactive,a1
    moveq #69,d0
SwapRecord:
    move.l (a0),d1
    move.l (a1),(a0)+
    move.l d1,(a1)+
    dbra d0,SwapRecord
RecordsReady:
    rts

 ; State 2 runs once per attract cycle. Replay the displaced freeze.
StartAttractScores:
    move.w #-1,$60b5e
    moveq #0,d0
    bra.w UseRecords
 ; $b2ca is reached only after the state 3 credit check and timer expiry.
 ; Reinitialize the display workspace (not the scores) for the second page.
AdvanceAttractScores:
    tst.w Mode
    bne.s EndAttractScores
    moveq #1,d0
    bsr.w UseRecords
    move.w #5,$60860
    move.w $60862,$60864
    jmp $ce74.l
EndAttractScores:
    bsr.w RestoreBadgeColors
    addq.w #1,GameState
    rts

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
    move.w #UnlimitedDrive,d1  ; reach the selected cap at 239 whole revs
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
    cmpi.l #UnlimitedMax*65536,d2
    ble.s WithinLimit
    move.l #UnlimitedMax*65536,d2
WithinLimit:
    rts
NativeLimit:
    cmp.l $e2e4.l,d2
    ble.s WithinLimit
    move.l $e2e4.l,d2
    rts

 ; $67ee quadruples rev loss on dirt. $6448 limits unbraked speed
 ; loss to two units per tick, so the motor can fall behind the wheels.
 ; Track contact at the powertrain tick, including one wheel on dirt.
 ; The first paved tick has the new ratio in D1, revs in D2, pedal in D0.
WasOffRoad equ $60738         ; high byte of the contact word after the score table
GrassFraction equ $60739         ; low byte, signed hundredths of unbraked grass loss
ShiftFrame:
    tst.w $60b1a
    beq.s OnPavement
    st WasOffRoad
    bra.s CheckShift
OnPavement:
    tst.b WasOffRoad
    beq.s CheckShift
    clr.w WasOffRoad          ; clear GrassFraction too
    cmpi.w #12,GameState
    bne.s CheckShift
    tst.w $260768             ; clutch engaged
    beq.s CheckShift
    tst.w $60b18              ; exclude skid and crash control
    bne.s CheckShift
    tst.w $60bde
    bne.s CheckShift
    bsr.w ReturnToPavement
    ; Take a fresh pedal sample through $63b2, even in a shift. Keep
    ; its countdown but never coast on the cached off-road rev delta.
    clr.w CarryTicks
    tst.w ShiftTicks
    beq.s RegularRevs
    subq.w #1,ShiftTicks
    bra.s RegularRevs
CheckShift:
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

 ; Raise only a rev deficit. Do not write speed or refund the time on
 ; dirt. $67fc applies normal braking and $6838 commits the new revs.
ReturnToPavement:
    move.l d0,-(sp)
    ; Invert $6904..$692a. Whole revs R yield a displayed speed of
    ; floor(floor(R * 108800 / ratio) * 9 / 512). Round both inverse
    ; steps up to find the lowest whole revs that sustain this speed.
    move.w $260068,d0
    mulu.w #512,d0
    addq.l #8,d0
    divu.w #9,d0
    mulu.w d1,d0
    addi.l #108799,d0
    lsr.l #2,d0
    divu.w #27200,d0
    cmpi.w #316,d0            ; native $681a ceiling
    bls.s CheckRoadRevs
    move.w #316,d0
CheckRoadRevs:
    swap d0
    clr.w d0
    cmp.l d2,d0
    bls.s RoadRevsDone
    move.l d0,d2
RoadRevsDone:
    move.l (sp)+,d0
    rts

CheckFinish:
    tst.w Mode
    beq.s NativeFinish
    cmpi.w #12,GameState
    bne.s NativeFinish
    cmpi.w #14,Ordinal
    bhs.s Finish
    jmp LevelSplit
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
    ; The left half adds one at $886e. Walk each row from most lefts
    ; to fewest, both for the fork preview and for the committed stage.
    dc.b 0
    dc.b 9,8
    dc.b 18,17,16
    dc.b 27,26,25,24
    dc.b 36,35,34,33,32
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
    ; Retain Rev B's scratch layout for the five bounded rows.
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

 ; $6ABA scales road travel by the signed lateral position. The shared
 ; split table at $1DFB0 describes the left arm, including its return
 ; bend. Mirror X for the right arm just as $BF7C does for lateral force.
 ; Read the physical half, never the upcoming asset slot. At phase 8 the
 ; merge shifts X across the origin and normal coordinates resume.
CurvePosition:
    move.w $260050,d1
    tst.w $260310
    bne.w SplitPosition
TurnSign:
    cmpi.w #3,$60b12
    beq.s SignedLine
    neg.w d1
SignedLine:
    ext.l d1
    bgt.w PavementLimit
    jmp $6ae2.l               ; center and outside use the native calculation

 ; The row changes before the checkpoint object is passed. Count only the
 ; live-play IRQ4 ticks that Rev B also adds to the five totals at $7f38.
 ; Neither the clocks nor the bonus use the legacy 64-frame fractions.
RaceTicks   equ $6060c       ; cleared together with GateStamp at mode confirm
GateStamp   equ $6060e
SplitTicks  equ $60610
BonusDigit  equ $60612       ; captured before state 13 reloads the counter
LapCell     equ $1100ee
RaceCell    equ $11016e
FinalCell   equ $1103da

 ; $4812. Sample in a single instruction so an IRQ4 cannot lose a tick
 ; between ending one stage and starting the next. Difference modulo 65536.
CaptureSplit:
    ; A road swap alone does not complete the leg. Only the gate counts.
    move.b Ordinal+1,Completed
    move.w d0,-(sp)
    move.w GateStamp,d0
    move.w RaceTicks,GateStamp
    neg.w d0
    add.w GateStamp,d0
    move.w d0,SplitTicks
    move.w (sp)+,d0
    move.w #-1,$60b62
    rts

 ; $8174. The banner runs later, after the HUD has already restarted.
ShowSplit:
    lea $110554,a0
    move.w SplitTicks,d0
    bra.s StageClock
 ; $817e. IRQ4 saves the registers. The row argument is irrelevant here.
LiveClock:
    addq.w #1,RaceTicks
RenderClocks:
    move.w RaceTicks,d0
    lea RaceCell,a0
    bsr.s StageClock
    move.w RaceTicks,d0
    sub.w GateStamp,d0
    lea LapCell,a0
StageClock:
    move.w #$835e,2(a0)
    move.w #$835f,8(a0)
    move.w #$8230,d1
    bra.s DrawClock

 ; Native $d58e still sums raw row ticks. Preserve the ranking loop's
 ; registers and use the same conversion as both clocks on the road.
ShowRecordTime:
    movem.l d0-d2/a0,-(sp)
    move.w d1,d0
    movea.l a2,a0
    move.w #$5e,2(a0)
    move.w #$5f,8(a0)
    move.w #$8030,d1
    bsr.s DrawClock
    movem.l (sp)+,d0-d2/a0
    rts

 ; D0.W unsigned frames, D1.W zero tile, A0 minutes cell. The video
 ; divider is 25,174,800 / 4 / 400 / 262 Hz. A frame lasts 104800/62937
 ; hundredths. Split off the integer part so MULU and the DIVU quotient
 ; fit even at 65535 frames. Truncate once, after measuring the full leg.
DrawClock:
    moveq #0,d2
    move.w d0,d2
    mulu.w #41863,d0
    divu.w #62937,d0
    andi.l #$ffff,d0
    add.l d0,d2
    divu.w #6000,d2
    cmpi.w #10,d2
    blo.s MinuteDigit
    ; Use the same palette as the low digit on both HUD and ranking.
    move.w d1,-2(a0)
    addq.w #1,-2(a0)
    subi.w #10,d2
MinuteDigit:
    or.w d1,d2
    move.w d2,(a0)
    addq.l #4,a0
    clr.w d2
    swap d2
    divu.w #100,d2
    moveq #0,d0
    move.w d2,d0
    bsr.s ClockPair
    addq.l #2,a0
    clr.w d2
    swap d2
    move.l d2,d0
ClockPair:
    divu.w #10,d0
    or.w d1,d0
    move.w d0,(a0)+
    swap d0
    or.w d1,d0
    move.w d0,(a0)+
    rts


 ; $b4a8 replaces the two rows of the stock LAP logo. Keep the right
 ; edge aligned and leave a spare digit for races beyond ten minutes.
InitClocks:
    move.l #$844c8441,$1100e4    ; LA
    move.w #$8450,$1100e8        ; P
    move.l #$84528441,$110162    ; RA
    move.l #$84438445,$110166    ; CE
    move.w #$20,LapCell-2
    move.w #$20,RaceCell-2
    bra.w RenderClocks

 ; The road routine already stopped both clocks at $8a4e. State 13 at
 ; $b586 is the last chance to sample the countdown before its reload.
 ; $b736 counts down through zero. Convert the remaining phase within
 ; that displayed second to tenths, capping the reload boundary at 9.
FinishClocks:
    tst.w Mode
    beq.s FinishTime
    move.b #15,Completed       ; the finish has no checkpoint object
FinishTime:
    movem.l d0-d2/a0,-(sp)
    moveq #0,d0
    move.w $60864,d0
    move.w $60862,d1
    beq.s NoFraction
    mulu.w #10,d0
    divu.w d1,d0
    cmpi.w #9,d0
    bls.s SaveFraction
    moveq #9,d0
    bra.s SaveFraction
NoFraction:
    moveq #0,d0
SaveFraction:
    move.w d0,BonusDigit
    move.w d1,$60864
    ; Do not post a checkpoint, award extra time or advance GateStamp.
    move.w RaceTicks,d0
    sub.w GateStamp,d0
    move.w d0,SplitTicks
    lea FinalCell-20,a0
    move.l #$84468449,(a0)+       ; FI
    move.l #$844e8441,(a0)+       ; NA
    move.l #$844c8020,(a0)+       ; L
    move.l #$844c8441,(a0)+       ; LA
    move.w #$8450,(a0)+           ; P
    move.w #$8020,(a0)+
    bsr.w StageClock
    movem.l (sp)+,d0-d2/a0
    rts

 ; $9ab8. D0 holds the remaining BCD seconds read at $9aaa. Bypass the
 ; sum of five unrelated lap phases. Rejoin the original conversion and
 ; display with exactly one decimal digit in the low byte.
BonusFraction:
    lsl.w #8,d0
    or.w BonusDigit,d0
    jmp $9af6.l

 ; $9a2c. The loop draws zero before subtracting to its -1 sentinel.
 ; Keep the zero frame and pay only positive tenths, 100,000 each.
AwardTenth:
    tst.w $60bda
    beq.s DrawRemaining
    jsr $9a8a.l
DrawRemaining:
    jmp $9b7c.l

 ; $9a64 also runs on subsequent ticks. Clear the caption once with
 ; the bonus text. Both upper-right clocks remain frozen until the map.
ClearFinalLap:
    cmpi.w #60,$60bd8
    bne.s ClearBonus
    lea FinalCell-20,a0
    moveq #16,d0
ClearFinalCell:
    move.w #$20,(a0)+
    dbra d0,ClearFinalCell
ClearBonus:
    lea $9c52.l,a0
    rts


 ; Unlike the immediate radio setup in Rev B, the menu can hold the
 ; car frozen indefinitely. At $6288 the freeze jumps past the normal
 ; brake clear at $62ec into $6478. Cancel that latch before stopping.
MenuSound:
    clr.w $260774
    move.w #$8b,$26077c
    clr.l $60900              ; pitch and volume, restored by $843c
    clr.l $60904              ; four traffic voices
    ; Stop IRQ2 packet delivery across the normal $8360 sound restart.
    ; An effects stop alone leaves the passing-traffic channels audible.
    clr.b $6090a
    jmp $5748.l               ; pulse only sound reset and clear the FIFO

RadioReady:
    ; The surf is already playing. Skip $b3a6..$b3b5 to avoid a restart.
    ; The state-six dispatch falls through to the radio Start test in Rev B.
    ; Consume this edge once. The next tick can sample a new music choice.
    addq.w #1,GameState
    rts

 ; Three more callers use BTST on the low byte of Row. $d9c6 chooses
 ; where to unpack the next landscape. $da5e and $da8e select the page
 ; pairs that span both landscapes during a fork. Preserve D0 (the table
 ; offset) and return Z directly to the original conditional branches.
TileParity:
    tst.w Mode
    beq.s RowParity
    cmpi.w #9,GameState
    blo.s RowParity
    cmpi.w #16,GameState
    bhi.s RowParity
    btst #0,Ordinal+1
    rts
RowParity:
    btst #0,Row+1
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

 ; Static mode screen. Use the map backdrop routine, which selects page F
 ; and fills it with $1310. The radio rebuilds that page on confirmation.
MenuColors  equ $60740
MenuBlue    equ $0b41
MapLight    equ $02ff
MapDim      equ $0b95
 ; After $78b0 consumes the sorting buckets, publish an empty list only
 ; while selecting a mode. $794e still adds the second count and writes
 ; the terminator, then the standard copy and buffer exchange run as usual.
SpriteCount:
    tst.w MenuOpen
    beq.s NativeCount
    clr.w $260062
    moveq #0,d0
    rts
NativeCount:
    move.w $61000,d0
    rts
DrawModeScreen:
    jsr $8494.l
    jsr $4a50.l
    jsr $4a78.l
    jsr $9806.l
    clr.l $260068
    clr.w $26079c
    clr.w $61000
    clr.w $260062
    move.w #3,$260306
    move.l #$fffffc01,$260732
    lea $120160,a0
    lea MenuColors,a1
    moveq #31,d0
SaveModePal:
    move.l (a0)+,(a1)+
    dbra d0,SaveModePal
    move.w $1204c2,(a1)
    move.w #MenuBlue,d0
    jsr $e188.l

 ; Existing opaque tiles contain diagonal edges. Recolor only their palette
 ; groups on this screen, then restore them before the radio loads.
    lea $120160,a0
    moveq #7,d0
PaintLinks:
    move.w #MenuBlue,(a0)+
    move.w #MenuBlue,$1e(a0)
    move.w #MenuBlue,$2e(a0)
    move.w #MenuBlue,$6e(a0)
    dbra d0,PaintLinks
    move.w #MapDim,$12016a
    move.w #MapDim,$120198
    move.w #MapLight,$12018a
    move.w #MapLight,$1201d2
    move.w #MapLight,$1201d4

 ; Each parent has two diagonal links. Classic highlights one five-stop
 ; run, Unlimited lights every link. Centers at columns 9 and 29.
    lea $10f440,a0
    lea Branches(pc),a1
    moveq #3,d3
MapRow:
    moveq #3,d2
    sub.w d3,d2
    movea.l a0,a2
MapFork:
    move.w (a1)+,(a2)
    move.w (a1)+,4(a2)
    move.w #LitLeft,40(a2)
    move.w #LitRight,44(a2)
    addq.l #8,a2
    dbra d2,MapFork
    lea $fc(a0),a0
    dbra d3,MapRow
    lea $1103c2,a0
    lea Stops(pc),a1
    moveq #4,d3
StopRow:
    moveq #4,d2
    sub.w d3,d2
    movea.l a0,a2
StopNode:
    move.w (a1)+,(a2)
    move.w #$8c4f,40(a2)
    addq.l #8,a2
    dbra d2,StopNode
    lea $fc(a0),a0
    dbra d3,StopRow

    lea MenuTitles(pc),a3
    moveq #2,d3
ModeLarge:
    movea.l a3,a0
    jsr $c536.l
    movea.l a0,a3
    addq.l #1,a3
    dbra d3,ModeLarge
    lea ModeInfo(pc),a3
    moveq #9,d3
ModeSmall:
    movea.l a3,a0
    jsr $c526.l
    movea.l a0,a3
    dbra d3,ModeSmall
DrawChoice:
    move.l #$863b863c,d0
    move.l #$80208020,d1
    tst.w Selection
    beq.s MarkChoice
    exg d0,d1
MarkChoice:
    move.w d0,$11024c
    swap d0
    move.w d0,$110238
    move.w d1,$110276
    swap d1
    move.w d1,$11025e
    rts
RestoreMenuColors:
    lea MenuColors,a0
    lea $120160,a1
    moveq #31,d0
RestoreModePal:
    move.l (a0)+,(a1)+
    dbra d0,RestoreModePal
    move.w (a0),$1204c2
    rts

DimLeft     equ $065a
DimRight    equ $058d
LitLeft     equ $0616
LitRight    equ $0757
Branches:
    dc.w LitLeft,DimRight
    dc.w DimLeft,LitRight,DimLeft,DimRight
    dc.w DimLeft,DimRight,DimLeft,LitRight,DimLeft,DimRight
    dc.w DimLeft,DimRight,DimLeft,DimRight,LitLeft,DimRight,DimLeft,DimRight
Stops:
    dc.w $8c4f
    dc.w $8c4f,$824f
    dc.w $824f,$8c4f,$824f
    dc.w $824f,$824f,$8c4f,$824f
    dc.w $824f,$824f,$8c4f,$824f,$824f
MenuTitles:
    dc.w $00ce
    dc.b 6,10,'SELECT MODE',0
    dc.w $023c
    dc.b 6,6,'CLASSIC',0
    dc.w $0262
    dc.b 6,8,'UNLIMITED',0
ModeInfo:
    dc.l $1108bc
    dc.w 7,$8600
    dc.b '5 STAGES'
    dc.l $1108de
    dc.w 13,$8600
    dc.b 'ALL 15 STAGES '
    dc.l $1109b6
    dc.w 13,$8400
    dc.b 'PICK EACH FORK'
    dc.l $1109e0
    dc.w 11,$8400
    dc.b 'FIXED ROUTE '
    dc.l $110abc
    dc.w 7,$8200
    dc.b '293 KMH '
    dc.l $110ae4
    dc.w 7,$8200
    dc.b '0'+UnlimitedMax/100,'0'+(UnlimitedMax/10)%10,'0'+(UnlimitedMax)%10,' KMH '
    dc.l $110bb8
    dc.w 11,$8400
    dc.b 'NORMAL GRIP '
    dc.l $110be0
    dc.w 11,$8400
    dc.b 'BETTER GRIP '
    dc.l $110c5c
    dc.w 15,$8400
    dc.b 'FOR HIGHER SPEED'
    dc.l $110d42
    dc.w 21,$8c00
    dc.b 'STEER THEN PRESS START'

 ; Title state 5. Use the compact shaded font to keep both ends of the
 ; subtitle inside the ellipse. No other screen owns this palette save
 ; area until after the exit at $b31e.
TitleTag:
    bsr.w RestoreBadgeColors
    addq.w #1,GameState
    lea $120072,a0
    lea MenuColors,a1
    lea TagColors(pc),a2
    moveq #6,d0
TagShade:
    move.w (a0),(a1)+
    move.w (a2)+,(a0)+
    dbra d0,TagShade
    lea TagText(pc),a0
    jmp $c526.l
RemoveTag:
    lea MenuColors,a0
    lea $120072,a1
    moveq #6,d0
UntagShade:
    move.w (a0)+,(a1)+
    dbra d0,UntagShade
    lea $1107da,a0
    moveq #8,d0
UntagLetter:
    move.w #$20,(a0)+
    dbra d0,UntagLetter
    tst.b $60052
    rts
TagText:
    dc.l $1107da
    dc.w 8,$8e00
    dc.b 'UNLIMITED',0
TagColors:
    dc.w $0aff,$04ff,$009f,$006f,$0c2f,$0f1e,$0302

 ; The native map loader has populated 60 consecutive objects. Leave
 ; Classic's $345e dispatcher and its entire display list intact.
 ; Unlimited can reuse the map's own work words while in state 18.
TourTarget  equ $60c10       ; hundredths of a stage, 0..1500
TourNow     equ $60c12
TourFrame   equ $60c14
TourHold    equ $60c2e
TourCar     equ 26*64        ; offset from controller A5
TourOrigin  equ $10f634      ; tile page F at column 2, row 12
PrepareMap:
    tst.w Mode
    bne.s TourMap
    move.l #$345e,2(a5)
    jmp $3456.l

TourMap:
    move.l #StartTour,2(a5)
    lea 64(a5),a1
    moveq #24,d0
HideBranches:
    clr.b (a1)
    lea 64(a1),a1
    dbra d0,HideBranches
    ; Car 26 retains its palette and zoom. Use the native static sprite
    ; callback because the controller supplies its pose and coordinates.
    move.l #$377e,2(a1)
    move.w #$1fe,$14(a1)
    move.w #$1fe,$1c(a1)
    ; Keep ocean objects 27..34. Suppress unused scenery and A-E badges.
    lea 35*64(a5),a1
    moveq #25,d0
HideLegends:
    clr.b (a1)
    lea 64(a1),a1
    dbra d0,HideLegends
    lea Landmarks(pc),a0
    moveq #14,d0
Miniature:
    move.w (a0)+,d1
    lea (a5,d1.w),a1
    move.b #$80,(a1)
    move.w (a0)+,$c(a1)
    move.w (a0)+,$e(a1)
    move.w (a0)+,d1
    move.b d1,8(a1)
    dbra d0,Miniature

    ; Match $355a. The fork has its own road counter starting at zero.
    ; Only a real finish may light the final endpoint. Leave $60bdd
    ; untouched for the original record-time calculation at $d584.
    moveq #100,d1
    btst #0,$60bdd
    bne.s TourGoal
    move.w $260006,d1
    tst.w $260310
    beq.s TourDistance
    addi.w #$79c,d1
TourDistance:
    mulu.w #100,d1
    divu.w #$94d,d1
    cmpi.w #99,d1
    bls.s TourGoal
    moveq #99,d1
TourGoal:
    move.w Ordinal,d0
    mulu.w #100,d0
    add.w d1,d0
    move.w d0,TourTarget
    clr.w TourNow
    clr.w TourFrame
    move.w #128,TourHold

    ; Five tile palettes provide dashed roads and checkpoint squares.
    ; MenuColors is idle during the replay. Restore before the ranking.
    lea MenuColors,a1
    lea RoadColors(pc),a2
    moveq #4,d3
SaveRoadGroup:
    movea.l (a2)+,a0
    move.w (a2)+,d1
    move.w (a2)+,d2
    moveq #7,d0
SaveRoadColor:
    move.w (a0),(a1)+
    move.w d1,(a0)+
    dbra d0,SaveRoadColor
    move.w #$0fff,(a0,d2.w)
    dbra d3,SaveRoadGroup
    move.w #$02ff,$1202c8

    lea TourOrigin,a0
    lea TourLegs(pc),a1
    moveq #14,d3
DrawTourLeg:
    move.w #$0b10,(a0)
    move.w (a1)+,d1
    move.w #$0857,d2
    moveq #8,d0
    cmpi.w #2,d1
    bne.s DrawRoad
    move.w #$1bc2,d2
    moveq #3,d0
DrawRoad:
    adda.w d1,a0
    move.w d2,(a0)
    dbra d0,DrawRoad
    adda.w d1,a0
    dbra d3,DrawTourLeg
    move.w #$0b10,(a0)
    lea StartLabel(pc),a0
    jsr $c526.l
    lea GoalLabel(pc),a0
    jsr $c526.l
    bra.w ShowTour

 ; Object 56 formerly displayed the first ending letter. All five share
 ; the same sprite palette, now unused. Wait for $858e to load the palettes
 ; before selecting the cup colors from the ending and masking its holder.
StartTour:
    tst.w $61600
    bne.w StillLoading
    lea 56*64(a5),a1
    moveq #0,d0
    move.b $b(a1),d0
    lsl.w #5,d0
    lea $121002,a0
    adda.w d0,a0
    moveq #13,d0
MaskHolder:
    move.w #$0abd,(a0)+
    dbra d0,MaskHolder
    move.w $14ffa.l,-28(a0)
    move.w $15004.l,-18(a0)
    move.w $1500e.l,-8(a0)
    move.w $15014.l,-2(a0)
    ; A 16-pixel source window clips the left handle. Mask the extra
    ; column in the wider slice with three solid sand text tiles.
    move.w $120072,MenuColors+80
    move.w #$0abd,$120072
    move.w #$8ef6,$1104f8
    move.w #$8ef6,$110578
    move.w #$8ef6,$1105f8
    move.l #CupSlice,$18(a1)
    move.w #138,$c(a1)
    move.w #91,$e(a1)
    move.b #$7f,8(a1)
    move.b #$80,(a1)
    move.l #ReplayTour,2(a5)
StillLoading:
    rts
ReplayTour:
    move.w TourNow,d0
    cmp.w TourTarget,d0
    beq.w Parked
    addq.w #1,TourFrame
    move.w TourFrame,d0
    mulu.w #100,d0
    divu.w #14,d0
    cmp.w TourTarget,d0
    bls.s SaveStep
    move.w TourTarget,d0
SaveStep:
    move.w d0,TourNow

 ; A complete leg takes 14 ticks (Classic uses 28 at $34d0). Stop at the
 ; fraction. Every second leg is horizontal and half as long.
ShowTour:
    moveq #0,d0
    move.w TourNow,d0
    divu.w #100,d0
    move.w d0,d3
    swap d0
    cmpi.w #15,d3
    bne.s CurrentLeg
    moveq #14,d3
    moveq #100,d0
CurrentLeg:
    ; D3 = completed legs, D0 = percent on the current leg.
    ; Column changes only AFTER a horizontal leg. The vertical
    ; position changes after each down or up leg.
    move.w d3,d4
    addq.w #1,d4
    move.w d3,d1
    lsr.w #1,d1
    mulu.w #5,d1
    moveq #0,d2
    btst #1,d4
    beq.s TopBend
    moveq #10,d2
TopBend:
    lea TourOrigin,a0
    move.w d2,d4
    lsl.w #7,d4
    adda.w d4,a0
    adda.w d1,a0
    adda.w d1,a0
    move.w #$0b08,(a0)
    lsl.w #3,d1
    lsl.w #3,d2
    subi.w #143,d1
    addi.w #104,d2
    move.w d3,d4
    add.w d4,d4
    lea TourLegs(pc),a1
    move.w (a1,d4.w),d4
    move.w d0,d5
    move.w #$0ea1,d6
    cmpi.w #2,d4
    beq.s DriveRight
    mulu.w #4,d5
    divu.w #5,d5
    tst.w d4
    bmi.s DriveUp
    move.l #$10c6c,TourCar+$18(a5)
    add.w d5,d2
    bra.s LeaveTrail
DriveUp:
    move.l #$10c62,TourCar+$18(a5)
    sub.w d5,d2
    bra.s LeaveTrail
DriveRight:
    move.w #$1c11,d6
    move.l #$10c58,TourCar+$18(a5)
    mulu.w #2,d5
    divu.w #5,d5
    add.w d5,d1
LeaveTrail:
    move.w d1,TourCar+$c(a5)
    move.w d2,TourCar+$e(a5)
    cmpi.w #100,d0
    beq.s LightGoal
    lsr.w #3,d5
    beq.s TourCaption
    muls.w d4,d5
    move.w d6,(a0,d5.w)
    bra.s TourCaption
LightGoal:
    move.w #$0b08,-1280(a0)
TourCaption:
    ; Print the current stage and percentage. Keep the text visible
    ; through the same 128-tick pause as the original course map.
    ; TourNow already includes all previous legs. Each leg has
    ; equal weight, independent of how long its line is on screen.
    moveq #0,d4
    move.w TourNow,d4
    divu.w #15,d4
    addq.w #1,d3
    lea StageLabel(pc),a0
    jsr $c526.l
    move.w d3,d0
    bsr.s TourDigits
    lea CourseLabel(pc),a0
    jsr $c526.l
    move.w #$8420,(a1)
    cmpi.w #100,d4
    bne.s TourPercent
    move.w #$8431,(a1)
    moveq #0,d4
TourPercent:
    addq.l #2,a1
    move.w d4,d0
    bsr.s TourDigits
    move.w #$8425,(a1)
    rts
TourDigits:
    andi.l #$ffff,d0
    divu.w #10,d0
    addi.l #$84308430,d0
    move.w d0,(a1)+
    swap d0
    move.w d0,(a1)+
    rts

Parked:
    subq.w #1,TourHold
    beq.s CloseTour
    rts
CloseTour:
    move.w MenuColors+80,$120072
    move.w #$20,$1104f8
    move.w #$20,$110578
    move.w #$20,$1105f8
    lea MenuColors,a1
    lea RoadColors(pc),a2
    moveq #4,d3
RestoreRoadGroup:
    movea.l (a2)+,a0
    addq.l #4,a2
    moveq #3,d0
RestoreRoadColor:
    move.l (a1)+,(a0)+
    dbra d0,RestoreRoadColor
    dbra d3,RestoreRoadGroup
    jmp $35d8.l

 ; $116da describes the presentation sprite in ending zero. Start
 ; seven scanlines down and one eight-pixel word in. Preserve the
 ; original pitch and bank, and stop just below the trophy's base.
CupSlice:
    dc.w 24,15,4,3,$1b87+7*4+1
RoadColors:
    ; Palette, base color, displacement of dash pen from group end.
    dc.l $120210
    dc.w $0555,-6
    dc.l $1206f0
    dc.w $0555,-4
    dc.l $1203a0
    dc.w $046e,-2
    dc.l $120700
    dc.w $046e,-4
    dc.l $1202c0
    dc.w $0708,-2
TourLegs:
    dc.w 128,2,-128,2,128,2,-128,2,128,2,-128,2,128,2,-128
StartLabel:
    dc.l $110530
    dc.w 4,$8400
    dc.b 'START',0
GoalLabel:
    dc.l $110478
    dc.w 3,$8400
    dc.b 'GOAL'
StageLabel:
    dc.l $110cc2
    dc.w 5,$8400
    dc.b 'STAGE '
CourseLabel:
    dc.l $110cd2
    dc.w 10,$8400
    dc.b '    COURSE ',0
Landmarks:
    dc.w 36*64,-121,146,68
    dc.w 35*64,-122,176,69
    dc.w 37*64,-82,148,69
    dc.w 38*64,-80,88,80
    dc.w 39*64,-40,133,88
    dc.w 40*64,-40,168,94
    dc.w 41*64,-1,151,64
    dc.w 42*64,0,88,88
    dc.w 43*64,37,137,86
    dc.w 44*64,40,171,88
    dc.w 46*64,80,150,65
    dc.w 48*64,80,90,74
    dc.w 50*64,117,136,72
    dc.w 52*64,120,173,76
    dc.w 54*64,108,56,86

 ; On return from the ranking screen keep video blank while the restored
 ; road and traffic settle. $7dda waits for the normal game tick after
 ; vertical blank. Mirror the same output shadow as $7ca0 so bit 5 does
 ; not change a quarter of the way through the next visible scan.
DemoDelay   equ $60608
HideRanking:
    jsr $7dda.l
    bsr.w RestoreBadgeColors
    move.w #8,DemoDelay
HideVideo:
    bclr #5,$60b6f
    move.b $60b6f,$140005
    rts
EnterDemo:
    tst.w DemoDelay
    bne.s DelayReturn
    bset #5,$60b6f
DelayReturn:
    rts
DemoTick:
    tst.w DemoDelay
    beq.s DemoInputs
    tst.b $60052
    bne.s DemoInputs
    subq.w #1,DemoDelay
    bne.s DemoInputs
    bsr.s RevealVideo
DemoInputs:
    tst.b $60c50
    rts
RevealVideo:
    clr.w DemoDelay
    bset #5,$60b6f
    move.b $60b6f,$140005
    rts

 ; $C280 receives Classic's signed steering step, including the
 ; low-speed filter and the tight-corner reduction. Above 293 km/h
 ; advance this step in proportion to road travel, not time.
SteerFraction equ $6060a
BendFraction  equ $607c4      ; after the coin counter and alignment byte
ApplySteering:
    tst.w Mode
    beq.s StockSteer
    cmpi.w #12,GameState
    bne.s StockSteer
    tst.w $60b1a
    bne.s StockSteer
    tst.w d0
    beq.s StockSteer
    cmpi.w #ClassicMax,$260068
    bls.s StockSteer
    move.l a0,-(sp)
    lea SteerFraction,a0
    bsr.w PerDistance
    movea.l (sp)+,a0
    bra.s CommitSteer
StockSteer:
    clr.w SteerFraction
CommitSteer:
    add.w d0,$260050
    rts
    dcb.b $3e85a-*,$ff       ; retain the existing badge entry point

 ; Keep the fourteen-byte score format. The last longword in Unlimited
 ; holds a count instead of four Classic route characters. Factory records
 ; still contain four spaces and never imply that someone cleared a stage.
Completed      equ $60614
BadgeActive    equ $60615
BadgeColors    equ $60616
SaveBadge:
    tst.w Mode
    bne.s SaveClears
    jsr $8b68.l
    move.l (a1),(a4)
    rts
SaveClears:
    moveq #15,d0
    tst.w -2(a4)              ; D57E just stored nonzero ticks for a finish
    bne.s StoreClears
    move.b Completed,d0
StoreClears:
    move.l d0,(a4)
    rts

 ; The rank animation normally copies these four characters from scratch
 ; page E into text RAM. Leave those cells blank until each car passes.
RankColumn:
    tst.w Mode
    bne.s StagesHeader
    lea $10e45e,a0
    jmp $d0de.l
StagesHeader:
    move.l #$82538254,$11035c
    move.l #$82418247,$110360
    move.l #$82458253,$110364
    rts

 ; $97E4 runs after sorting. Append only to the physical display list,
 ; keeping all extra descriptors out of the collision and traffic lists.
PublishBadges:
    move.w $260058,d0
    tst.w Mode
    beq.s NoBadges
    cmpi.w #3,GameState
    beq.s TestRanking
    cmpi.w #20,GameState
    beq.s TestRanking
    ; From the starting grid to GAME OVER the route cells belong to
    ; the HUD. Leave the driving sprite list and all priorities intact.
    cmpi.w #9,GameState
    blo.s NoBadges
    cmpi.w #16,GameState
    bhi.s NoBadges
    bra.s CopyForBadges
TestRanking:
    tst.b $6040c
    beq.s NoBadges
    ; The palms normally use priority 3. Put scenery below low-priority
    ; text on this screen, leaving priority 3 for the badge strokes.
    move.w d0,-(sp)
    lea $63806,a0
    bra.s TestPalm
LowerPalm:
    btst #5,(a0)
    beq.s NextPalm
    bclr #4,(a0)
NextPalm:
    lea 16(a0),a0
TestPalm:
    dbra d0,LowerPalm
    move.w (sp)+,d0
CopyForBadges:
    jsr $97ea.l
    movem.l d0-d7/a0-a5,-(sp)
    lea -16(a1),a1            ; replace the terminator, never slot 127
    bsr.w DrawBadges
    move.l #-1,(a1)
    movem.l (sp)+,d0-d7/a0-a5
    rts
NoBadges:
    bsr.w RestoreBadgeColors
    jmp $97ea.l

 ; Borrow the compact title font's three pens and two sprite pens.
 ; Restore on entry to the map, menu, title, demo or another score mode.
RestoreBadgeColors:
    tst.b BadgeActive
    beq.s ColorsDone
    clr.b BadgeActive
    move.l BadgeColors,$120072
    move.w BadgeColors+4,$120076
    move.w BadgeColors+6,$121fe6
    move.w BadgeColors+8,$121fec
ColorsDone:
    rts
DrawBadges:
    tst.b BadgeActive
    bne.s BadgePens
    move.l $120072,BadgeColors
    move.w $120076,BadgeColors+4
    move.w $121fe6,BadgeColors+6
    move.w $121fec,BadgeColors+8
    st BadgeActive
BadgePens:
    move.w #$0fff,$120072
    move.l #$000f000f,$120074
    move.w #$000f,$121fe6
    clr.w $121fec
    cmpi.w #9,GameState
    blo.s RankBadges
    cmpi.w #16,GameState
    bls.w DrivingBadge
RankBadges:
    move.w #373,d4
    move.w $60426,d0
    mulu.w #14,d0
    lea Records+10,a2
    adda.w d0,a2
    lea $60428,a3
    lea $1103de,a4
    move.w #$142,d6           ; center of first badge at (184,66)
    moveq #6,d7
NextBadge:
    tst.b 6(a3)               ; score car has revealed this row
    beq.w SkipBadge
    move.l (a2),d0
    bsr.w DrawBadge
SkipBadge:
    adda.w #14,a2
    adda.w #10,a3
    adda.w #256,a4
    addi.w #16,d6
    dbra d7,NextBadge
    rts

 ; Same five columns as the score page, now beside STAGE at (296,210).
 ; Completed is posted at the gate, later than Ordinal at the fork.
DrivingBadge:
    lea $110cfa,a4
    move.w #485,d4
    move.w #$1d2,d6
    moveq #0,d0
    move.b Completed,d0
    bne.s HudMarks
    ; Before the first gate give the lower-left quadrant two black
    ; pens. No sprite is needed to erase the original red starting mark.
    clr.l $120074
    move.l #$8be58bc8,(a4)
    move.l #$8fc18bd1,128(a4)
    rts
HudMarks:
    bsr.w DrawBadge
    ; Keep native HUD priority wherever a partial column needs no
    ; overlay. Traffic and start-line sprites pass behind these tiles.
    ori.l #$80008000,(a4)
    cmpi.b #3,Completed
    blo.s HighLeft
    cmpi.b #12,Completed
    blo.s CheckRight
HighLeft:
    ori.w #$8000,128(a4)
CheckRight:
    cmpi.b #5,Completed
    blo.s HighRight
    cmpi.b #15,Completed
    blo.s HudReady
HighRight:
    ori.w #$8000,130(a4)
HudReady:
    rts
DrawBadge:
    cmpi.l #15,d0
    bhi.w BadgeDone
    lsl.w #3,d0
    lea BadgeData(pc),a0
    adda.w d0,a0
    move.l (a0)+,(a4)
    move.l (a0)+,128(a4)
    lsr.w #1,d0
    lea BadgeExtras(pc),a0
    adda.w d0,a0
    moveq #3,d5
ExtraDash:
    moveq #0,d0
    move.b (a0)+,d0
    beq.w BadgeDone
    cmpa.l #$1307f0,a1        ; always leave slot 127 for the terminator
    bhs.w BadgeDone
    move.w #$2a,d1            ; three pixels of pen 3, followed by EOL
    cmpi.b #16,d0
    blo.s RedDash
    subi.b #16,d0
    moveq #9,d1               ; three pixels of pen 6
RedDash:
    add.w d0,d0
    lea DashOffsets-2(pc),a5
    move.b (a5,d0.w),d2
    ext.w d2
    add.w d6,d2
    move.w d2,(a1)+
    move.w d1,(a1)+
    moveq #0,d2
    move.b 1(a5,d0.w),d2
    add.w d4,d2
    move.w d2,(a1)+
    move.l #$3200e200,(a1)+   ; priority 3, normal scale, left to right
    move.w #$007f,(a1)+       ; one scanline in palette 127
    addq.l #4,a1
    dbra d5,ExtraDash
BadgeDone:
    rts

 ; Existing route quadrants. Low-priority text permits red or black
 ; dashes over a partial column. Palette 7 makes a quadrant fully red.
BadgeData:
    dc.w $0be5,$0bc8,$0bc1,$0bd1   ; 0
    dc.w $0be5,$0bc8,$0bc1,$0bd1   ; 1
    dc.w $0be5,$0bc8,$0bc2,$0bd1   ; 2
    dc.w $0be5,$0bc8,$0bc2,$0bd1   ; 3
    dc.w $0be5,$0bc8,$0bc4,$0bd2   ; 4
    dc.w $0be5,$0bc8,$0bc4,$0bd2   ; 5
    dc.w $0be5,$0bc8,$0fc1,$0bd2   ; 6
    dc.w $0be5,$0bc9,$0fc1,$0bd2   ; 7
    dc.w $0be5,$0bc9,$0fc1,$0bd5   ; 8
    dc.w $0be5,$0bc9,$0fc1,$0bd5   ; 9
    dc.w $0be5,$0bc9,$0fc1,$0bd5   ; 10
    dc.w $0be5,$0bd0,$0fc1,$0bd5   ; 11
    dc.w $0be5,$0bd0,$0fc1,$0fd1   ; 12
    dc.w $0be5,$0bd0,$0fc1,$0fd1   ; 13
    dc.w $0be5,$0bd0,$0fc1,$0fd1   ; 14
    dc.w $0be5,$0bd0,$0fc1,$0fd1   ; 15
BadgeExtras:
    ; 1..15 red, 16+stage black. Zero ends the list.
    dc.b 17,0,0,0, 0,0,0,0, 0,0,0,0, 3,0,0,0
    dc.b 3,0,0,0, 3,5,0,0, 5,6,0,0, 5,6,0,0
    dc.b 5,6,0,0, 5,6,9,0, 5,6,9,10, 5,6,9,10
    dc.b 29,30,31,0, 30,31,0,0, 31,0,0,0, 0,0,0,0
DashOffsets:
    dc.b 0,0, -1,3,1,3, -2,6,0,6,2,6
    dc.b -3,9,-1,9,1,9,3,9, -4,12,-2,12,0,12,2,12,4,12

 ; $6448..$6458 limits deceleration toward the engine speed in D2.
 ; Unlimited loses 2.53 per full unbraked tick (2.2 x 1.15). Carry signed
 ; hundredths in [-50,49] to round the accumulated loss to the nearest unit.
 ; Only count ticks where the motor calls for at least the normal loss.
 ; Never force a larger loss than the deficit D4. Leave braking at 8.
GrassDrag:
    move.w #2,d5
    tst.l $260778
    beq.s CheckGrass
    asl.w #2,d5
    jmp $6458.l
CheckGrass:
    tst.w Mode
    beq.s DragDone
    tst.w $60b1a
    beq.s DragDone
    cmpi.w #12,GameState
    bne.s DragDone
    cmp.w d5,d4
    blt.s DragDone
    addi.b #53,GrassFraction
    cmpi.b #50,GrassFraction
    blt.s DragDone
    subi.b #100,GrassFraction
    addq.w #1,d5
DragDone:
    jmp $6458.l


 ; The Z80 has no end signal. Time the selected track using IRQ4's
 ; free-running frame stamp, including the intro before GO. The last
 ; group of channels enters its repeating tail at the measured period.
RadioDue    equ $6073a
RadioPeriod equ $6073c
RadioCue    equ $6073e
Recovery    equ $6073f         ; traffic updates at 230 km/h or faster
ArmRadio:
    move.w $60bd4,d0
    lea SongFrames(pc),a0
    add.w d0,d0
    move.w (a0,d0.w),RadioPeriod
    lsr.w #1,d0
    lea $b732.l,a0             ; original table and displaced LEA
    move.b ReplayCommands(pc,d0.w),RadioCue
    move.w RadioPeriod,d0
    add.w $60b1e,d0
    addq.w #8,d0       ; two queued startup cues before the song
    move.w d0,RadioDue
    rts
SongFrames:
    dc.w 20641,19258,20203     ; left, center, right at native video rate

 ; $7964 waits for the second half of the update. Check once here
 ; after game state, effects and sprites. Keep IRQ2 and the countdown
 ; untouched. The main loop reloads A0 and D0/D1 are scratch.
 ; Signed relative deadlines are always less than half a wrap ahead.
RaceRadio:
    clr.w $260062              ; displaced $7980
    cmpi.w #12,GameState
    bne.s RadioDone
    move.w $60b1e,d0
    sub.w RadioDue,d0
    bmi.s RadioDone
    tst.b $6090b
    bne.s RadioDone
    tst.b RadioCue
    beq.s RadioDone
    move.w $60b1e,d0
    add.w RadioPeriod,d0
    move.w d0,RadioDue
    move.b RadioCue,d0
    jmp $56d4.l
RadioDone:
    rts

 ; The split data describes the left arm. Mirror right-arm X, then
 ; remove the distance from the split origin to the chosen road.
 ; On both bends a centered car now has zero offset. Leave scaling,
 ; signed division and turn direction to the normal code at $6ad2.
ForkLine:
    tst.w d1
    bpl.s FoldedLine
    neg.w d1
FoldedLine:
    sub.w $260314,d1
    rts

 ; These replay commands retain the running engine. The original
 ; selection at $b732 still controls the first play before GO.
ReplayCommands:
    dc.b $a8,$a6,$a7
    even

 ; Sub $1b12 consumes height commands at $260066. On Devil's Canyon
 ; the hill at position 1000 can still be active when record 125 at
 ; 1200 calls for the normal horizon. Rev B advances past busy records.
 ; Hold only the level command in live Unlimited. Still tick the width
 ; transition at $b8bc, then deliver through the original $b8b0 write.
HeightRequest:
    tst.w $260066
    beq.s SendHeight
    cmpi.w #125,(a0)
    bne.s SkipHeight
    tst.w Mode
    beq.s SkipHeight
    cmpi.w #12,GameState
    bne.s SkipHeight
    jmp $b8bc.l
SkipHeight:
    jmp $b8b6.l
SendHeight:
    jmp $b8b0.l

 ; On entry to the split, settle an unfinished raised horizon over
 ; the fork using the sub CPU's native type-4 interpolation. No direct
 ; buffer or sprite writes. The fork's only height event requests zero.
LevelSplit:
    cmpi.l #$240,$260732
    bne.s SettleHorizon
    cmpi.w #131,$260066
    bne.s BeginSplit
SettleHorizon:
    move.w #125,$260066
    move.w #1,$260536          ; sub $1bce starts the new profile
BeginSplit:
    jmp $8780.l

 ; $6aba loads the straight scale from $e2ec (low word 303). Keep
 ; the signed, whole-step curve adjustment at $6ae2. Only amplify the
 ; positive difference in 16.16 travel, after multiplying by speed so
 ; even a one-unit gain on a shallow bend gets its extra quarter.
InsideProgress:
    divs.w #40,d1              ; same quantization as $6ae2..$6af3
    add.w $60b10,d1
    muls.w d1,d0
    divs.w $60b10,d0
    cmp.w $e2ee.l,d0
    ble.s NormalProgress
    cmpi.w #12,GameState       ; live play in either mode
    bne.s NormalProgress
    move.l d1,-(sp)
    move.w $260068,d1          ; same speed sample for both products
    mulu.w d1,d0               ; original curve step
    mulu.w $e2ee.l,d1          ; center step
    sub.l d0,d1                ; center minus original step
    neg.l d1                   ; positive inside advantage
    lsr.l #2,d1
    add.l d1,d0                ; original step plus 1/4 of the advantage
    move.l (sp)+,d1
    jmp $6afa.l                ; store the step and advance as usual
NormalProgress:
    jmp $6af4.l                ; native multiply for center and outside

SplitPosition:
    cmpi.w #8,$260310
    bhs.w TurnSign
    cmpi.w #12,GameState
    bne.w TurnSign
    bsr.w ForkLine
    bra.w TurnSign

 ; Only the positive, signed distance used for progress is limited.
 ; The wheel test at $c0d4 allows width + $104 - $30 on joined roads.
 ; On separated roads $c122 allows $d4 beyond the inside road center.
 ; ForkLine already subtracted the arm center for phases 1 through 7.
 ; Clamp BEFORE the divide by 40 so the first tire over the edge never
 ; earns another step. Keep real X for grass, steering and collisions.
PavementLimit:
    cmpi.w #212,d1
    bls.w InsideProgress
    cmpi.w #12,GameState
    bne.w InsideProgress
    tst.w $260310
    beq.s RoadEdge
    cmpi.w #8,$260310
    bhs.s RoadEdge
    move.w #212,d1
    bra.w InsideProgress
RoadEdge:
    subi.w #212,d1
    cmp.w $260314,d1
    bls.s AddShoulder
    move.w $260314,d1
AddShoulder:
    addi.w #212,d1
    bra.w InsideProgress

 ; Rev B's traffic controller increments its own word at +1E at $4B0A.
 ; Classic and demos keep the 32-update cycle. Live Unlimited measures
 ; updates between opportunities, never saving up missed spawns. The
 ; original DIP/route limit and eight-record allocator are upper bounds.
TrafficPace:
    move.w $60b30,d0
    tst.w Mode
    beq.s NativePace
    cmpi.w #12,GameState
    bne.s NativePace
    jsr RecoverTraffic.l
    cmpi.w #180,d1
    blo.s NoTraffic
    ; Keep traffic pacing independent of the drivetrain setting.
    ; At 333 km/h allow one chance every 36..22 ticks. Every four
    ; km/h below that adds one update. Use the completed checkpoint
    ; count, so previewing a slot cannot raise difficulty early.
    move.w #333,d2
    sub.w d1,d2
    bcc.s PaceSpeed
    moveq #0,d2
PaceSpeed:
    lsr.w #2,d2
    addi.w #36,d2
    sub.b Completed,d2
    btst #0,$26030a
    beq.s PaceCompare
    addq.w #8,d2              ; one arm carries all remaining traffic
PaceCompare:
    cmp.w $1e(a5),d2
    bhi.s PaceDone
    clr.w $1e(a5)
    cmp.w $60bd2,d0
    bge.s PaceDone
    ; Permit fewer cars while slowing. Existing traffic stays on the
    ; road. Leave an opening after each group before refilling it.
    subi.w #160,d1
    lsr.w #5,d1
    addq.w #3,d1
    cmp.w d1,d0
    bge.s PaceDone
    ; During a divided fork spawn only on the visible side. $4BF2
    ; increments the lane selector before testing its parity.
    btst #0,$26030a
    beq.s SpawnTraffic
    tst.w $260312
    bmi.s PositiveArm
    bset #0,$21(a5)
    bra.s SpawnTraffic
PositiveArm:
    bclr #0,$21(a5)
SpawnTraffic:
    jmp $4b80.l
NativePace:
    ; Testing for a change of bit 5 on increment is equivalent to
    ; testing for zero in the low five bits of the new counter.
    cmp.w $60bd2,d0
    bge.s PaceDone
    move.w $1e(a5),d0
    andi.w #31,d0
    beq.s SpawnTraffic
    rts
NoTraffic:
    clr.w $1e(a5)
PaceDone:
    rts

 ; $4E4A compares bit 6 of the selected arm and the object. Rev B
 ; returns early for the hidden half, freezing those cars until the
 ; merge. Retire them instead with the native no-points exit.
TrafficArm:
    btst #6,d0
    bne.s VisibleTraffic
    tst.w Mode
    beq.s HiddenTraffic
    cmpi.w #12,GameState
    bne.s HiddenTraffic
    jmp $5202.l
HiddenTraffic:
    rts
VisibleTraffic:
    jmp $4e5c.l

 ; Native bits 0/1 request evasive steering. Keep two-sided blocking
 ; and speed matching. Never issue a new target near the player, or
 ; change a car's mind halfway across a lane. Retain the four-unit
 ; lateral step and the final directional checks at $4EDC.
TrafficLane:
    tst.w Mode
    beq.s StockLane
    cmpi.w #12,GameState
    bne.s StockLane
    move.b $2e(a5),d1
    andi.b #3,d1
    cmpi.b #3,d1
    beq.s NativeLane
    move.w $24(a5),d0
    cmpi.w #64,d0
    bhs.s HoldLane
    move.w $22(a5),d2
    cmp.w $2c(a5),d2
    bne.s HoldLane
    tst.b d1
    bne.s NativeLane
    ; A car gets one short window far ahead for a voluntary move.
    ; Use the low five bits of its existing random cruise speed.
    ; Eligibility rises from 0/32 on road 1 to 14/32 on road 15.
    subi.w #16,d0
    cmpi.w #3,d0
    bhi.s HoldLane
    tst.w $260310
    bne.s HoldLane
    cmpi.w #230,$260068
    blo.s HoldLane
    move.w $32(a5),d0
    andi.w #31,d0
    cmp.b Completed,d0
    blo.s CheckLaneGap
HoldLane:
    jmp $4ed8.l
StockLane:
    move.b $2e(a5),d1
    andi.b #3,d1
    bne.s NativeLane
    ; Inline the native speed adjustment, avoiding a call for each
    ; active car. A zero delta leaves the cruise speed unchanged.
    move.w $32(a5),d0
    sub.w $28(a5),d0
    beq.s StockLine
    cmpi.w #2,d0
    ble.s StockDecel
    moveq #2,d0
    bra.s StockAdjust
StockDecel:
    cmpi.w #-2,d0
    bge.s StockAdjust
    moveq #-2,d0
StockAdjust:
    add.w d0,$28(a5)
StockLine:
    jmp $4edc.l
NativeLane:
    jmp $4e8c.l
CheckLaneGap:
    ; At nearly matched speeds the car can linger in this depth
    ; window longer than one complete lane change. Spend one decision
    ; per car, even if traffic blocks it. $4BCC resets +34 on spawn.
    bset #0,$35(a5)
    bne.w HoldLane
    ; The current display list at $60940 is bounded by $F20C. Skip
    ; voluntary moves if another car occupies the same stretch of
    ; road, regardless of which lane it may be moving toward.
    move.w $60b30,d0
    subq.w #1,d0
    cmpi.w #7,d0
    bhi.w HoldLane
    lea $60940,a0
LaneNeighbor:
    movea.l (a0)+,a1
    cmpa.l a5,a1
    beq.s NextNeighbor
    move.w $24(a1),d1
    subi.w #8,d1
    cmpi.w #40,d1
    bls.w HoldLane
NextNeighbor:
    dbra d0,LaneNeighbor
    ; Choose only the next lane. Outer lanes move inward. For a
    ; central car, use the other half of the cruise speed sample.
    tst.w d2
    bmi.s LaneRight
    bgt.s LaneLeft
    btst #5,$33(a5)
    bne.s LaneRight
LaneLeft:
    jmp $4e9c.l
LaneRight:
    jmp $4eae.l

 ; Only a traffic impact during a live Unlimited race arms recovery.
 ; Keep the second speed store displaced from $5188 in both modes.
TrafficHit:
    move.w d0,$26079c
    tst.w Mode
    beq.s HitDone
    cmpi.w #12,GameState
    bne.s HitDone
    move.b #180,Recovery
HitDone:
    rts

ResetTraffic:
    clr.w WasOffRoad          ; clear GrassFraction too
    clr.b Recovery
    rts

 ; D0 is the active count. A zero D1 takes the usual NoTraffic exit
 ; and clears the interval, so no missed spawns accrue while blocked.
RecoverTraffic:
    move.w $260068,d1
    tst.b Recovery
    beq.s PaceReturn
    bsr.w SpaceTraffic        ; returns flags for the 230 km/h test
    blo.s SlowRecovery
    subq.b #1,Recovery
    cmpi.b #135,Recovery
    bhs.s BlockRefill
    cmpi.w #3,d0
    bhs.s BlockRefill
    cmpi.w #2,d0
    blo.s CheckHorizon
    cmpi.b #60,Recovery
    bhs.s BlockRefill
CheckHorizon:
    tst.w d0
    beq.s PaceReturn
    movea.l $60940,a0         ; farthest active traffic first
    cmpi.w #8,$24(a0)
    bls.s BlockRefill
PaceReturn:
    rts

SlowRecovery:
    ; Let visible cars drive on. Retire only surplus traffic receding
    ; at the horizon, below the depth at which $4F88 draws a new car.
    cmpi.w #3,d0
    blo.s BlockRefill
    movea.l $60940,a0
    cmpi.l #$4daa,2(a0)
    bne.s BlockRefill
    cmpi.w #2,$24(a0)
    bhi.s BlockRefill
    cmp.w $28(a0),d1
    bhs.s BlockRefill
    clr.l $24(a0)
    clr.b 8(a0)
    bclr #7,(a0)
BlockRefill:
    moveq #0,d1
    rts

 ; IRQ4, between the native switch scan and $BD3E. Each physical coin
 ; increments PendingCoins at $6E78. Service credits and free play do not.
 ; Check the resulting credit balance, so a partial-price coin still sounds
 ; immediately. The menu resets the Z80 and empties the FIFO at $5748.
 ; Wait through that reset and its five blank ticks, then use the original
 ; $56C6 enqueue routine on the same interrupt as normal coin sounds.
PollCoinSound:
    jsr $6de0.l
    tst.b PendingCoins
    beq.s CoinPollDone
    tst.b $60052
    beq.s SendCoinSound
    move.w GameState,d0
    cmpi.w #3,d0              ; demo and rankings leave on a credit
    bls.s CoinPollDone
    cmpi.w #6,d0
    beq.s CheckMenuSound
    ; The title runs its timer out even with credits. Only defer a
    ; last-moment coin if the reset would interrupt the FM chime.
    cmpi.w #5,d0
    bne.s SendCoinSound
    tst.w $60860
    bne.s SendCoinSound
    cmpi.w #15,$60864
    bls.s CoinPollDone
    bra.s SendCoinSound
CheckMenuSound:
    tst.w MenuOpen
    beq.s CoinPollDone
    tst.w DemoDelay
    bne.s CoinPollDone
    tst.b $6090a
    beq.s CoinPollDone
SendCoinSound:
    move.b #$84,d0
    jsr $56c6.l
    subq.b #1,PendingCoins
    bne.s SendCoinSound
CoinPollDone:
    jmp $bd3e.l

 ; The spawn timer cannot separate three cars that are already on the
 ; road when a rear hit drops player speed. $7990..$7A6A publishes
 ; traffic from far to near. Check each group of three once, starting
 ; with the nearest, so a correction can propagate forward in the pack.
 ; At $4F0C relative speed is scaled by depth. If the first and third
 ; depths are within a factor of two, the leader should pull away from
 ; the car two places behind it. Keep cruise targets and lane logic intact.
SpaceTraffic:
    cmpi.w #3,d0
    blo.s SpacingDone
    cmpi.w #8,d0
    bhi.s SpacingDone
    lea $60940,a0
    move.w d0,d2
    lsl.w #2,d2
    adda.w d2,a0
    move.w d0,d2
    subq.w #3,d2
NextTrio:
    movea.l -(a0),a1           ; closest to player
    movea.l -8(a0),a2          ; farthest of these three
    move.w $24(a2),d3
    add.w d3,d3
    cmp.w $24(a1),d3
    blo.s TrioDone
    move.w $28(a1),d3
    addq.w #8,d3
    cmpi.w #231,d3             ; fastest normal cruise from $4C74
    ble.s CompareLeader
    move.w #231,d3
CompareLeader:
    cmp.w $28(a2),d3
    ble.s TrioDone
    move.w d3,$28(a2)          ; $50BC eases back to cruise at two per tick
TrioDone:
    dbra d2,NextTrio
SpacingDone:
    cmpi.w #230,d1            ; preserve D0 count and D1 player speed
    rts

 ; At $C244 D2 holds half the stock speed limit. Use the same radius
 ; penalty as Classic at full speed instead of penalizing the extra speed
 ; a second time. The branch at $C24A consumes the subtraction flags.
CornerSpeed:
    cmpi.w #ClassicMax,$260068
    bls.s StockPenalty
    tst.w Mode
    beq.s StockPenalty
    cmpi.w #12,GameState
    bne.s StockPenalty
    tst.w $60b1a
    bne.s StockPenalty
    subi.w #ClassicMax,d2
    rts
StockPenalty:
    sub.w $260068,d2
    rts

 ; $BF6E samples the sub CPU road profile. The ASR at $BF92 rounded
 ; a residual -1..-63 to -1 even on straight pavement (e.g. -7 on
 ; the beach), while +1..+63 went to zero. Ignore only that sub-unit
 ; signal on live straights. Preserve real bend and fork lead-in.
BendForce:
    tst.w d0
    beq.s NoBend
    bpl.s BendSample
    cmpi.w #-64,d0
    ble.s BendSample
    cmpi.w #1,$60b12
    bne.s BendSample
    cmpi.w #12,GameState
    beq.s NoBend
BendSample:
    asr.w #6,d0
    beq.s NoBend
    cmpi.w #ClassicMax,$260068
    bls.s NativeBend
    tst.w Mode
    beq.s NativeBend
    cmpi.w #12,GameState
    bne.s NativeBend
    tst.w $60b1a
    bne.s NativeBend
    ; Reproduce both Classic integer truncations before scaling.
    muls.w #ClassicMax,d0
    divs.w $2a(a5),d0
    add.w d0,d0
    move.l a0,-(sp)
    lea BendFraction,a0
    bsr.s PerDistance
    movea.l (sp)+,a0
    jmp $bfa6.l
NativeBend:
    clr.w BendFraction
    muls.w $260068,d0
    divs.w $2a(a5),d0
    add.w d0,d0
    jmp $bfa6.l
NoBend:
    moveq #0,d0
    clr.w BendFraction
    rts

 ; D0 = signed Classic step. A0 selects one of two independent signed
 ; remainders. Divide only the extra travel, preserving the full 32-bit
 ; product so even steep transitions cannot overflow a word. With an
 ; unchanged direction, accumulated error stays under one lateral unit.
PerDistance:
    move.l d1,-(sp)
    ; The build supplies the full-speed gain as 1 + GripExtra/ClassicMax.
    ; Ease down to stock with actual speed when braking or accelerating.
    moveq #GripExtra,d1
    cmpi.w #UnlimitedMax,$260068
    bhs.s GripReady
    move.w $260068,d1
    subi.w #ClassicMax,d1
GripReady:
    muls.w d0,d1
    move.l d2,-(sp)
    move.w (a0),d2
    ext.l d2
    add.l d2,d1
    move.l (sp)+,d2
    divs.w #ClassicMax,d1
    add.w d1,d0
    swap d1
    move.w d1,(a0)
    move.l (sp)+,d1
    rts
