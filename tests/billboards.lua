-- Put real scenery streams $17 and $33 on the same stretch of road.
-- Preserve their side, palette and object handler. Sweep depth for the
-- five zoom levels and bring the boards closer for a side-by-side view.
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local f=0
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local seen,placed={},{}
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end
 if f==710 then gear:set_value(1) end
 if f<900 then return end
 if f==900 then gas:set_value(0) end
 if f==910 then mem:write_u32(0x60a00,0x1ba3c) w(0x260006,0x482) end
 if f==916 then mem:write_u32(0x60a00,0x1d390) w(0x260006,0x36c) end
 if f>=920 then w(0x260006,0x300) end
 for a=0x61800,0x637c0,64 do
  if mem:read_u8(a)>=128 and mem:read_u8(a+10)==0x50 then
   local left=r(a+34)>32767
   local index=left and 0x8c or 0xa8
   if not placed[index] then
    assert(r(a+34)==(left and 0xfe90 or 0x170),"stock lateral offset")
    assert(r(a+42)==index and mem:read_u32(a+24)==(left and 0x1046a or 0x3f800))
    assert(mem:read_u32(a+2)==0x4048 and mem:read_u32(0x1212a+index)==0xff800070)
    placed[index]=true
   end
   if f>=964 then w(a+34,left and -175 or 175) end
   w(a+36,math.min(330,math.max(10,(f-920)*3)))
  end
 end
 if f>=924 and f%4==0 then
  local pal=mem:read_u8(0x61450)
  assert(pal>0)
  for i=1,14 do assert(r(0x121000+32*pal+i*2)==r(0x158d8+i*2),"palette slot") end
  for j=0x63800,0x63ff0,16 do
   if r(j)>=0x8000 then break end
   if r(j+10)%256==pal and r(j)<0x4000 then
    local bank=(r(j)>>9)&7
    local addr=r(j+2)
    for level,off in ipairs({0,0x447,0x567,0x5af,0x5ca}) do
     local pitch=({15,8,4,3,2})[level]
     local start=(bank==1 and 0x8000 or 0xf400)+off
     if (bank==0 or bank==1) and addr>=start and addr<start+pitch then
      seen[bank*5+level]=true
     end
    end
   end
  end
  if f==960 or f==1000 or f==1020 or f==1040 then m.video:snapshot() end
 end
 if f==1044 then
  assert(placed[0x8c] and placed[0xa8])
  for i=1,10 do assert(seen[i],"missing sprite "..i) end
  print("PASS billboards - both shoulders, five zoom levels each, palette and collision extents")
  m:exit()
 end
end)
