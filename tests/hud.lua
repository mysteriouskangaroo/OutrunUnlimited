-- Carry into nine digits, then saturate. In Unlimited seed all 16 counts,
-- sampling the rendered pixels while traffic and shadows move past.
local case=(...) or "hud"
local classic=case=="hud_classic"
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local f=0
local function checkMarks(count)
 local data=m.screens[":screen"]:pixels()
 local index,errors=0,0
 for col=0,4 do
  for j=0,col do
   index=index+1
   local y=210-col+2*j
   for x=296+3*col,298+3*col do
    local v=string.unpack("<I4",data,4*(y*320+x)+1)&0xffffff
    -- A palm shadow can darken a red mark without changing its meaning.
    if index<=count and v~=0xf70000 and v~=0xc10000 or index>count and v~=0 then
     if errors==0 then print("wrong",f,count,x,y,index,string.format("%06x",v),r(0x260058)) end
     errors=errors+1
    end
   end
  end
 end
 return errors
end
local errors,checked=0,0
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) end
 if f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end

 -- The grid has three matched pairs in the fixed scenery. Both faces
 -- use the same unmirrored art. Confirm the actual game allocated them.
 if f==700 then
  for i,depth in ipairs({12,36,89}) do
   for side=0,1 do
    local a=0x61800+64*(3+4*i+side)
    assert(mem:read_u8(a)&0x81==0x80 and mem:read_u8(a+10)==0x6c)
    assert(r(a+42)==0x18 and mem:read_u32(a+24)==0x3f840)
    assert(mem:read_i16(a+34)==(side==0 and -336 or 336) and r(a+36)==depth)
   end
  end
  print("board",case,"three Free Play pairs on the starting straight")
  m.video:snapshot()
 end
 if f==810 or f==868 then m.video:snapshot() end
 if f==750 then
  assert(mem:read_u8(0x607c8)==0)
  mem:write_u32(0x60884,0x99999999)
 end
 if f==782 then
  mem:write_u8(0x607c8,9)
  mem:write_u32(0x60884,0x99999999)
 end
 if f>=750 and f<1262 then
  local n=(f-750)//32
  if (f-750)%32==0 and not classic then mem:write_u8(0x60614,n) end
  if (f-750)%32>=6 then
   assert(r(0x60600)==(classic and 0 or 1))
   if classic then
    assert(mem:read_u32(0x110cfa)==0x8be58bc8 and mem:read_u32(0x110d7a)==0x8bc18bd1)
   else
    errors=errors+checkMarks(n)
   end
   for i=0,4 do
    assert(r(0x1100c4+2*i)==0x8909+i and r(0x110144+2*i)==0x890e+i,"SCORE")
   end
   local high,low=mem:read_u8(0x607c8),mem:read_u32(0x60884)
   if n==0 then
    assert(high==1 and low<0x1000000,"carry")
   else
    assert(high==9 and low==0x99999999,"saturation")
   end
   assert(mem:read_u8(0x607c9)==high and mem:read_u32(0x60888)==low,"peak")
   local digits=string.format("%d%08x",high,low)
   for i=1,9 do assert(r(0x11014c+2*i)==0x8500+digits:byte(i),"nine digits "..digits) end
   assert(r(0x110160)==0x0020 and mem:read_u32(0x110162)==0x84528441,"RACE gap")
   checked=checked+1
  end
  if (f-750)%32==18 and (n==0 or n==5 or n==15) then m.video:snapshot() end
 end
 if f==1262 then
  assert(errors==0 and checked==416,"marks "..errors)
  print("hud",case,"frames",checked,"pixel errors",errors)
  print("PASS "..case)
  m:exit()
 end
end)
