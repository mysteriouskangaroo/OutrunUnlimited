local unlimited = (...) == true
-- Scenarios use real gear and pedal switches with fixed road position.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local f=0
local mod=mem:read_u16(0x7b76)==0x4ef9
local function tap(field,frame,time)
 if frame==time then field:set_value(1) elseif frame==time+2 then field:set_value(0) end
end
emu.register_frame_done(function()
 f=f+1
 tap(coin,f,180)
 if unlimited then
  if f==210 then m.ioport.ports[":ADC.0"].fields["Paddle"]:set_value(210) end
  if f==310 then m.ioport.ports[":ADC.0"].fields["Paddle"]:set_value(128) end
 end
 tap(start,f,290)
 if mod then tap(start,f,390) end
 local t=f-(mod and 696 or 596)
 if t==-204 then gas:set_value(255) end
 tap(gear,t,-100)
 tap(gear,t,2)
 tap(gear,t,12)
 if t<0 then return end
 if t%10==0 then
  print(t,r(0x6080c),r(0x260068),r(0x260786),r(0x26078c),r(0x26078e),r(0x260798),r(0x260782),r(0x60b1a))
 end
 w(0x260006,10)
 w(0x260050,-r(0x260314))
 if t==140 then
  if unlimited then assert(r(0x60600)==1 and r(0x260068)<70) else assert(r(0x260068)==(mod and 52 or 70)) end
  -- Full-throttle common re-engagement path with a pending shift.
  w(0x260768,0) w(0x60b54,0) w(0x26077e,1)
  w(0x260068,0) w(0x26079c,0) w(0x260782,245)
  w(0x26078e,4) w(0x260798,0)
  mem:write_u32(0x260790,0x070000)
 end
 if t==142 then w(0x60b54,0) w(0x60b58,0) end
 if t==240 then
  w(0x60b54,0) w(0x60b58,0) w(0x260768,1)
  w(0x260786,31) w(0x260780,0x66c) w(0x260782,251)
  w(0x260068,291) w(0x26079c,291)
  w(0x26078e,4) w(0x260798,15)
  mem:write_u32(0x260790,0x08000)
 end
 if t>=240 then
  w(0x260050,0) w(0x60b1a,3)
  if (t-240)%10==0 then gear:set_value(1) elseif (t-240)%10==2 then gear:set_value(0) end
 end
 if t==0 then assert(r(0x6080c)==12 and r(0x26078c)==1) end
 if t==10 then assert(r(0x260786)==(mod and 16 or 12)) end
 if t==150 then assert(r(0x260786)==(mod and 16 or 12)) end
 -- Every other frame consumes a drag update despite repeated shifts.
 -- Round the cumulative 20% increase over 2.53 just once.
 local expected=291-math.floor((t-240)/2*2.53*1.20+0.5)
 if t==270 then assert(r(0x260068)==(unlimited and expected or mod and 261 or 294)) end
 if t==340 then
  assert(r(0x60b1a)==3 and r(0x260068)==(unlimited and expected or mod and 191 or 232))
  print(unlimited and "PASS unlimited" or "PASS handling") m:exit()
 end
end)
