-- Drive through the first two splits with the physical half held by the
-- test. Alternate offset around that half's center for matched samples.
local case=(...) or "fork_speed"
local classic=case=="fork_speed_classic"
local cpu=manager.machine.devices[":maincpu"]
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local tap,peaks,stage=nil,{},0
local f,state,age=0,-1,0
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) end
 if f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(220) end
 if f==720 then
  tap=mem:install_write_tap(0x26006c,0x26006d,"road_increment",function()
   if cpu.state.CURPC.value~=0x6afa then return end
   local s=r(0x260310)
   local turn=r(0x60b12)
   if turn<2 then return end
   local x=mem:read_i16(0x260050)
   local width=r(0x260314)
   local speed=r(0x260068)
   local step=cpu.state.D0.value&0xffffffff
   if speed==0 then return end
   local side=x<0 and "R" or "L"
   if s==0 and x<0 and f<810 then
    local expected=303*(61-math.abs(x)//40)//61
    assert(turn==3 and step==speed*expected,"ordinary bend changed")
    peaks.normal=true
    return
   end
   if s<4 or s>7 or speed~=278 or r(0x60b10)~=61 then return end
   local sign=turn==3 and 1 or -1
   local line=(math.abs(x)-width)*sign
   if math.abs(line)<60 then return end
   local pos=math.abs(x)-width
   local native=speed*(303*(61+sign*math.modf(pos/40))//61)
   local expected=native+math.max(0,native-speed*303)//4
   assert(step==expected,string.format("side %s phase %d x %d step %d",side,s,x,step))
   if s~=5 and s~=7 then return end
   local id=side..turn..(line>0 and "i" or "o")
   if not peaks[id] then peaks[id]=step end
  end)
 end
 if f>=790 and f<810 then
  w(0x60b10,61) w(0x60b12,3) w(0x260050,-240)
 elseif f==810 then w(0x60b10,0) w(0x60b12,1) end
 if f==850 or f==1790 then w(0x260006,0x79d) end
 if f>=850 then
  local s=r(0x260310)
  local width=r(0x260314)
  local off=f%8<4 and -120 or 120
  local left=f>=1790 or s>=8
  w(0x260050,(left and 1 or -1)*(width+off))
  w(0x260068,280) w(0x26079c,280) w(0x60b58,0)
  stage=r(classic and 0x260002 or 0x60606)
  if stage==2 then
   assert(tap and peaks.normal and r(0x60600)==(classic and 0 or 1))
   for _,side in ipairs({"R","L"}) do
    for _,turn in ipairs({3,2}) do
     local i,o=peaks[side..turn.."i"],peaks[side..turn.."o"]
     print("bend",side,turn,278,i,o)
     assert(i and o and i>o,"inside must be faster")
    end
   end
   print("PASS "..case) m:exit()
  end
 end
end)
