-- Keep the starting straight clear. Let the game accelerate and score
-- normally, checking the last speed band at the configured maximum.
local top,ratio=dofile("../speed.lua")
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
local f,awards,taps=0,0,{}
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end
 if f==970 then gear:set_value(1) end
 if f<710 then return end
 if f==710 then
  assert(r(0x60600)==1)
  taps[1]=mem:install_read_tap(0x61800,0x637ff,"nohits",function()
   if cpu.state.CURPC.value==0x50de then return 0 end
  end)
  taps[2]=mem:install_write_tap(0x60880,0x60883,"award",function(a,v)
   if cpu.state.CURPC.value==0xbe64 and a==0x60882 and r(0x260068)==top then
    assert(v==r(0xbf3e+2*math.min(20,top//16)), "incorrect score at cap")
    assert(r(0x260780)==ratio,"incorrect final drive")
    awards=awards+1
   end
  end)
 end
 assert(r(0x260068)<=top,"exceeded speed limit")
 w(0x260006,40) w(0x260050,-r(0x260314))
 if awards>=16 then
  print("steering","maximum",top,"ratio",ratio,"awards",awards)
  print("PASS top_speed") m:exit()
 end
end)
