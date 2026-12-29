local top=dofile("../speed.lua")
-- Compare the same in-game traffic actor at fixed range and cruise speed.
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local f=0
local base,delta=0,{}
local z=0x400000
local used=nil
local tap
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end
 if f==970 then gear:set_value(1) end
 if f<700 then return end
 if f==700 then
  base=0x61800+64*r(0xf20a)
  tap=mem:install_read_tap(0x260068,0x260069,"approach",function(a,data,mask)
   if cpu.state["A5"].value==base and f>=1000 then
    used=data
   end
  end)
 end
 if used then
  local new=mem:read_u32(base+0x24)
  if not delta[used] and (used==293 or used==top) then
   print("traffic",used,r(base+0x28),new-z,(used-200)*64*32)
   assert(r(base+0x28)==200 and new-z==(used-200)*64*32)
   delta[used]=new-z
  end
  used=nil
 end
 if delta[293] and delta[top] then
  assert(delta[top]>delta[293])
  print("PASS traffic") m:exit()
 end
 if f>=1000 then
  mem:write_u8(base,0x81)
  mem:write_u32(base+2,0x4daa)
  mem:write_u32(base+0x24,z)
  w(base+0x28,200) w(base+0x32,200) w(base+0x36,200)
  w(base+0x2e,0)
  if not delta[293] and f>1270 and r(0x260068)>293 then
   -- The engine can skip 293 on the way up. Approach it from 291.
   w(0x260068,291) w(0x26079c,291)
  end
 end
 w(0x260050,-r(0x260314))
 if r(0x260006)>40 then w(0x260006,40) end
 if f%150==0 then print(f,r(0x260068),r(base+0x24),r(base+0x28)) end
end)
