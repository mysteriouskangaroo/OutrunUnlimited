-- Replay the first complete split at a fixed 278 km/h, with the road
-- dispatcher, steering forces, gate and timers running normally.
local case=(...) or "fork_time"
local classic=case=="fork_time_classic"
local left=case:find("left")~=nil
local inside=case:find("outside")==nil
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v) end
local f,count,samples=0,{[2]=0,[3]=0},{[2]=0,[3]=0}
local speedTap,stepTap
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(220) end
 if f<850 then return end
 if f==850 then
  assert(r(0x60600)==(classic and 0 or 1))
  w(0x260006,0x79d)
  speedTap=mem:install_write_tap(0x260068,0x260069,"hold_speed",function()
   if cpu.state.CURPC.value==0x646a then return 278 end
  end)
  stepTap=mem:install_write_tap(0x26006c,0x26006d,"bend_time",function()
   if cpu.state.CURPC.value~=0x6afa then return end
   local s,turn=r(0x260310),r(0x60b12)
   if s==0 or s>=8 or turn<2 then return end
   local x=mem:read_i16(0x260050)
   assert(r(0x260068)==278 and (x>0)==left and r(0x60b10)==61,"arm or speed")
   count[turn]=count[turn]+1
   local line=(math.abs(x)-r(0x260314))*(turn==3 and 1 or -1)
   if math.abs(line)>70 then
    assert((line>0)==inside,"car on wrong line")
    samples[turn]=samples[turn]+1
   end
  end)
 end
 local s,width,turn=r(0x260310),r(0x260314),r(0x60b12)
 if s>=8 then
  print("bend",case,"ticks",count[3],count[2],"on line",samples[3],samples[2])
  assert(speedTap and stepTap and r(0x6080c)==12)
  for t=2,3 do assert(samples[t]>=count[t]-3 and count[t]>40) end
  print("PASS "..case) m:exit() return
 end
 local offset=turn<2 and 0 or ((turn==3)==inside and 120 or -120)
 w(0x260050,(left and 1 or -1)*(width+offset))
 w(0x260068,278) w(0x26079c,278) w(0x60b58,0)
end)
