-- Three in-service cars on one carriageway. Force only one collision
-- at the normal hit test, then leave all three depths and speeds live.
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v&65535) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local taps,actors={},{}
local f,hit,frames,worst=0,nil,0,999
local function seed()
 for i=r(0xf20a),r(0xf20a)+r(0xf20c)-1 do
  local a=0x61800+i*64
  if mem:read_u8(a)>=128 and mem:read_u32(a+2)==0x4daa then actors[#actors+1]=a end
 end
 assert(#actors>=3,"need three traffic records")
 for i,a in ipairs(actors) do
  if i>3 then mem:write_u8(a,0)
  else
   local z=({476,355,255})[i]
   local v=({228,199,170})[i]
   local x=({112,0,-112})[i]
   mem:write_u8(a,0x89)
   w(a+0x22,x) w(a+0x2c,x)
   mem:write_u32(a+0x24,z*65536)
   w(a+0x28,v) w(a+0x32,v) w(a+0x36,v)
   w(a+0x2e,0) w(a+0x30,0)
   mem:write_u32(0x60940+(3-i)*4,a)
  end
 end
 w(0x60b30,3)
 taps[1]=mem:install_read_tap(0x61800,0x637ff,"first_hit",function()
  if cpu.state.CURPC.value==0x50f8 then return hit and 1000 or 0 end
 end)
 taps[2]=mem:install_write_tap(0x260068,0x260069,"impact",function(a,v)
  if cpu.state.CURPC.value==0x5182 then hit=f print("hit",f,v) end
 end)
end
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end
 if f==710 then gear:set_value(1) end
 if f>=710 then w(0x260050,-r(0x260314)) w(0x260006,300) end
 if f<960 then return end
 if f==960 then seed() return end
 if not hit then assert(f<970,"missed rear impact") return end
 local z,desc={},{}
 for i=1,3 do
  local a=actors[i]
  z[i]=r(a+0x24)
  desc[i]=z[i]..":"..r(a+0x28)..":"..mem:read_i16(a+0x22)
 end
 local lo,hi=math.min(table.unpack(z)),math.max(table.unpack(z))
 if lo>=32 then
  frames=frames+1
  worst=math.min(worst,hi/lo)
  if f%6==0 then print(f,r(0x260068),table.concat(desc," ")) end
 end
 if f==hit+320 then
  print("traffic","traffic_trio","observed",frames,"minimum ratio",worst)
  assert(frames>30 and worst>1.5,"three-car pack after rear impact")
  print("PASS traffic_trio") m:exit()
 end
end)
