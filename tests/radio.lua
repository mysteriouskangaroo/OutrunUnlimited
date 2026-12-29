local top=dofile("../speed.lua")
-- Hold the race countdown. The full run leaves the audio clock untouched.
-- The short regression moves only the saved timestamp near the deadline.
local slot,full=...
slot=slot or 1
local case=full and ("radio_long"..slot) or "radio"
local cue=({[0]=0x85,0x81,0x82})[slot]
local replay=({[0]=0xa8,0xa6,0xa7})[slot]
local period=({[0]=20641,19258,20203})[slot]
local lastJump=({[0]=0x51d5,0x1198,0x32d4})[slot]
local m=manager.machine
local main=m.devices[":maincpu"]
local mem=main.spaces.program
local z=m.devices[":soundcpu"]
local snd=z.spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v) end
local function b(a) return mem:read_u8(a) end
local f,starts,headers=0,{},{}
local taps={}
local terminal
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local pitch,changes=nil,0
local function drive()
 -- Approach the real replay at top speed without a traffic collision.
 w(0x260006,40)
 w(0x260050,-r(0x260314))
 for actor=r(0xf20a),r(0xf20a)+r(0xf20c)-1 do
  local a=0x61800+64*actor
  if mem:read_u32(a+2)==0x4daa and r(a+0x24)>64 then mem:write_u32(a+0x24,0x400000) end
 end
end
local function watch()
 taps[1]=mem:install_write_tap(0xffff06,0xffff07,"radio",function(_,v)
  if (r(0x60908)&7)~=0 then return end
  local c=v&255
  if c~=0x85 and c~=0x81 and c~=0x82 and (c<0xa6 or c>0xa8) then return end
  assert(c==(#starts==0 and cue or replay),"wrong selection or startup command during race")
  if #starts>0 then
   assert(r(0x6080c)==12 and b(0x6090b)==1,"restart outside live solo command")
  end
  -- The latch write is between frame callbacks. Record speed here
  -- since the next frame_done has already advanced the frame counter.
  if full and #starts>0 then
   print("audio",case,"restart speed",r(0x260068))
   assert(r(0x260068)==top,"restart below cap")
  end
  starts[#starts+1]=f
  headers[#starts]={}
  print("audio",case,"start",#starts,f,c)
 end)
 -- The Z80 writes the track ID at +14 after copying each channel's
 -- initial descriptor. Compare all 13 starting cursors on every pass.
 taps[2]=snd:install_write_tap(0xf820,0xf9bf,"headers",function(a,v)
  if z.state.CURPC.value~=0x09ff or #starts==0 then return end
  assert(v==cue-0x81 and (a&31)==14,"unexpected track header")
  local h=headers[#starts]
  assert(a==0xf82e+32*#h,"channel order")
  h[#h+1]=snd:read_u16(a-7)
  if #starts>1 then assert(h[#h]==headers[1][#h],"channel did not rewind") end
 end)
 if full then
  -- $8A jump dispatch. Only count the terminal branch of the last
  -- repeating group, ignoring early accompaniment loops and shared code.
  taps[3]=snd:install_read_tap(0xba7,0xba7,"endloop",function()
   if z.state.DE.value==lastJump and not terminal then
    terminal=f
    print("audio",case,"ending",f)
   end
  end)
 end
end
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(full and 210 or 40) elseif f==310 then wheel:set_value(30+98*slot) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==410 then wheel:set_value(128) end
 if f==355 then
  -- Page F begins at column 24. Compare the actual 8x8 sky pixels
  -- to the next cell and retain the real wheel rim two rows below.
  assert(r(0x6080c)==7 and r(0x10f730)==0xc80 and r(0x10f830)==0xc81)
  local pixels=m.screens[":screen"]:pixels()
  local wheelVisible=false
  for y=112,119 do
   local i=4*320*y+1
   local j=i+4*320*16
   local sky=pixels:sub(i,i+31)
   assert(sky==pixels:sub(i+32,i+63),"wheel fragment in music sky")
   if sky~=pixels:sub(j,j+31) then wheelVisible=true end
  end
  assert(wheelVisible,"missing steering wheel")
  print("audio",case,"sky and wheel checked",slot)
  m.video:snapshot()
  watch()
 end
 if f==520 then assert((snd:read_u8(0xf808)&1)==1,"missing starting engine") end
 if f<750 then return end
 assert((snd:read_u8(0xf808)&1)==0,"starting-line rev mode during race at "..f)
 assert(r(0x6080c)==12 and r(0x60600)==(full and 1 or 0))
 assert(r(0x6073c)==period and b(0x6073e)==replay)
 assert(#headers[1]==13 and #taps>=2,"initialization")
 if full then
  w(0x60860,0x60)
  local age=f-period
  if age>=-900 then
   drive()
   if age==-900 then gas:set_value(255) end
   if age==-550 and r(0x26078c)==0 then gear:set_value(1) end
  end
  if #starts==2 then
   local t=f-starts[2]
   if t==15 then gas:set_value(0) end
   local step=snd:read_u8(0xf007)
   if pitch and pitch~=step then changes=changes+1 end
   pitch=step
  end
  if #starts==2 and f>=starts[2]+105 then
   print("audio",case,"engine pitch changes",changes)
   assert(changes>=3 and r(0x260068)<top,"frozen engine pitch")
   local dt=starts[2]-starts[1]
   assert(dt>=period and dt<=period+6 and #headers[2]==13)
   assert(terminal and math.abs(terminal-starts[2])<=6,"loop boundary")
   print("audio",case,"elapsed",dt,"channels",#headers[2])
   print("PASS "..case) m:exit()
  end
 else
  if f==750 or f==800 then
   w(0x6073a,(r(0x60b1e)+10)&0xffff)
  end
  if f==758 or f==808 then assert(#starts==(f==758 and 1 or 2),"early restart") end
  if f==850 then
   assert(#starts==3 and #headers[2]==13 and #headers[3]==13)
   print("PASS radio") m:exit()
  end
 end
end)
