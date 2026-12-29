local top=dofile("../speed.lua")
-- Drive at fixed road distance and change lateral position. The actual
-- wheel classifier, gearbox, road speed and pedal filters keep running.
local classic=(...)==true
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
local brake=m.ioport.ports[":ADC.2"].fields["P1 Pedal 2"]
local f,entry,exitSpeed,last=0,0,0,0
local ticks,loss,carry=0,0,0
local case=classic and "grass_classic" or "grass"
-- Start frame, duration, lateral offset, expected wheel contact, pedal.
local runs={{940,12,-270,3,"low"},{1650,40,-270,3,"high"},
            {1760,12,230,1,"shoulder"},{1830,16,-270,3,"coast"},
            {1890,16,-270,3,"brake"}}
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) end
 if f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end
 if f==970 and r(0x26078c)==0 then gear:set_value(1) end
 if f<700 then return end
 w(0x260006,40)
 for actor=r(0xf20a),r(0xf20a)+r(0xf20c)-1 do
  local base=0x61800+64*actor
  if mem:read_u32(base+2)==0x4daa and r(base+0x24)>64 then
   mem:write_u32(base+0x24,0x400000)
  end
 end
 local width=r(0x260314)
 local speed,contact=r(0x260068),r(0x60b1a)
 local x=-width
 for _,run in ipairs(runs) do
  local t,distance,offset,kind,pedal=f-run[1],run[2],run[3],run[4],run[5]
  if t>=0 and t<=distance+32 then
   assert(r(0x6080c)==12 and r(0x60600)==(classic and 0 or 1))
   assert(r(0x60b18)==0 and r(0x60bde)==0 and r(0x60b58)==0,"collision "..f)
   if t<distance then x=(offset>0 and width or -width)+offset end
   if t==0 then
    assert(contact==0)
    entry=speed
    assert(r(0x26078c)==(pedal=="low" and 0 or 1))
   end
   -- Seed a shift with one tick remaining at the shoulder exit.
   if t==distance-4 and pedal=="shoulder" then w(0x26078e,4) end
   if t==distance-10 then
    if pedal=="coast" then gas:set_value(0) end
    if pedal=="brake" then brake:set_value(255) end
   end
   if t>=2 and t<=distance+1 then assert(contact==kind,"contact "..f.." "..contact) end
   local age=t-distance-2
   if age>=0 then
    assert(contact==0 and r(0x260768)~=0)
    if age==0 then
     exitSpeed=speed
     if pedal=="shoulder" then assert(r(0x26078e)==1) end
     print("grass",pedal,"entry",entry,"exit",exitSpeed,"revs",r(0x260782))
     assert(exitSpeed<entry and speed<=last,"no speed refund")
     if pedal=="high" then
      assert(exitSpeed==entry-(classic and 40 or 61),"sustained drag")
      if not classic then assert(entry==top) end
     end
    elseif pedal=="coast" or pedal=="brake" then
     assert(speed<=last,"unexpected acceleration "..f)
    else
     if age==2 and pedal=="shoulder" then assert(r(0x26078e)==0 and r(0x260798)==0) end
     assert(speed>=last and speed<=last+2,"pavement speed "..f.." "..last.." "..speed)
    end
    if age>=2 then assert(r(0x60738)==0,"grass carry after exit") end
    if age==30 then
     print("grass",pedal,"after 30 frames",speed)
     if pedal=="coast" or pedal=="brake" then
      assert(speed<exitSpeed)
      if pedal=="brake" then assert(exitSpeed-speed>30) end
      gas:set_value(255)
     else assert(speed>exitSpeed) end
    end
   end
  end
 end
 w(0x260050,x)
 last=speed
 if f==1940 then
  if classic then print("PASS "..case) m:exit() return end
  brake:set_value(0)
 end
 -- Keep the engine deficit large for 56 more updates. Exercise both
 -- the ordinary fourth unit (tick 14) and signed byte wrap (tick 28).
 -- The preceding runs drive and recover without this speed fixture.
 if f>=1980 then
  local frac=mem:read_i8(0x60739)
  if frac~=carry then
   assert(contact==3 and (speed==top-3 or speed==top-4),"grass step")
   ticks=ticks+1
   loss=loss+top-speed
   assert(loss==math.floor((759*ticks+125)/250),"grass loss "..ticks)
   assert(frac==759*ticks-250*loss,"grass fraction "..ticks)
   carry=frac
   if ticks==56 then
    print("grass","sustained ticks",ticks,"loss",loss,"carry",carry)
    print("PASS "..case) m:exit() return
   end
  end
  w(0x260050,-width-270)
  w(0x260068,top) w(0x26079c,top)
 end
end)
