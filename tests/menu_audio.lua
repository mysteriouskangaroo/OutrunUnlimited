-- One natural attract transition and one with looping effects in the real FIFO.
local case=(...) or "menu_audio"
local classic=case=="menu_audio_classic"
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local snd=m.devices[":soundcpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local function r(a) return mem:read_u16(a) end
local function b(a) return mem:read_u8(a) end
local function sb(a) return snd:read_u8(a) end
local function queue(v)
 local i=r(0x6090c)
 mem:write_u8(0x60920+i,v)
 mem:write_u16(0x6090c,(i+1)%32)
 mem:write_u8(0x6090b,b(0x6090b)+1)
end
-- Count active Sega PCM voices with nonzero volume. Identify both stereo
-- halves of the ocean by loop start, end page, sample step and bank.
local function voices()
 local surf,other=0,0
 for i=0,15 do
  local a=0xf000+8*i
  if (sb(a+0x86)&1)==0 and sb(a+2)+sb(a+3)>0 then
   if (i==1 or i==3) and sb(a+5)==0x26 and sb(a+4)==0 and
      sb(a+6)==0x7f and sb(a+7)==0x50 and sb(a+0x86)==0x36 then
    surf=surf+1
   else
    other=other+1
   end
  end
 end
 return surf,other
end
local f,cues,visible=0,0,0
-- The coin effect uses FM channel 7. A FIFO command alone can pass
-- even if the reset silences the channel immediately after key-on.
local tap,fm,reg
local bells={}
local function checkBell(i)
 local bell=bells[i]
 assert(bell and bell.keys==14,"truncated coin chime "..i)
 assert(bell.last-bell.first>=24 and bell.last-bell.first<=27,"coin duration")
 print("audio",case,"coin",i,bell.keys,"key-ons",bell.last-bell.first,"frames")
end
emu.register_frame_done(function()
 f=f+1
 if f==80 then
  tap=mem:install_read_tap(0x60920,0x6093f,"sound",function(a,v,mask)
   if cpu.state.CURPC.value~=0x567c then return end
   local cmd=mask==255 and (v&255) or v>>8
   if cmd==0xa4 then cues=cues+1 end
   if cmd==0x84 then
    assert(r(0x60602)==1 and r(0x60608)==0,"coin sent before menu sound reset")
    bells[#bells+1]={keys=0}
   end
  end)
  fm=m.devices[":soundcpu"].spaces.io:install_write_tap(0,0x3f,"coin_fm",function(a,v)
   if a%2==0 then reg=v
   elseif reg==8 and v==0x7f and #bells>0 then
    local bell=bells[#bells]
    bell.keys=bell.keys+1
    bell.first=bell.first or f
    bell.last=f
   end
  end)
 end
 local t=f-(classic and 180 or 125)
 if not classic and t==-18 then queue(0x8a) queue(0x96) end
 if t==0 then
  local surf,other=voices()
  print("audio",case,"before coin",other,r(0x260774),b(0x60903))
  assert(other>0 and r(0x260774)~=0 and b(0x60903)>0)
  coin:set_value(1)
 elseif t==6 then coin:set_value(0) end
 -- Compare the opening chime with an ordinary second coin during surf.
 if t==100 then
  assert(fm and #bells==1 and b(0x60052)==1)
  checkBell(1)
  coin:set_value(1)
 elseif t==106 then coin:set_value(0)
 elseif t==210 then
  assert(#bells==2 and b(0x60052)==2 and b(0x607c2)==0)
  checkBell(2)
 end
 if t==100 and not classic then wheel:set_value(210) end
 if t==300 or t==420 then start:set_value(1) end
 if t==306 or t==426 then start:set_value(0) end
 if t==320 then wheel:set_value(128) end
 if t==525 then gas:set_value(255) end
 if t>=0 and t<420 then
  local menu=r(0x60602)~=0 and r(0x60608)==0
  if menu or r(0x6080c)==7 then
   local surf,other=voices()
   assert(other==0,"stray voice at "..t)
   if t>=55 then assert(surf==2 and cues==1,"missing or restarted surf at "..t) end
   if menu then
    visible=visible+1
    assert(r(0x260774)==0 and mem:read_u32(0x60900)==0 and mem:read_u32(0x60904)==0)
    if t>=55 and b(0x6090b)~=0 then
     -- The second switch can close between sound packet slots. Permit
     -- only its one queued chime until IRQ2 consumes it.
     assert(t>=106 and t<=110 and #bells==1 and b(0x6090b)==1
            and b(0x60920+r(0x6090e))==0x84,"stale command at "..t)
    end
   end
  end
 end
 if t==410 then
  assert(tap and visible>250 and r(0x6080c)==7 and r(0x60600)==(classic and 0 or 1))
  print("audio",case,"menu frames",visible,"ocean starts",cues)
 end
 if t==850 then
  local surf,other=voices()
  print("audio",case,"driving",r(0x6080c),b(0x60903),surf,other)
  assert(r(0x6080c)==12 and b(0x60903)==0x3f and surf==0 and other>0)
  print("PASS "..case)
  m:exit()
 end
end)
