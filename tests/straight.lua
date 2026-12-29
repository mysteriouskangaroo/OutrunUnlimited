-- The road generator and wheel input run normally. Isolate uncommanded
-- lateral movement before the width adjustment, resetting the driver's
-- line each video frame to avoid collisions and grass.
local classic=(...)==true
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local function i(a) return mem:read_i16(a) end
local function w(a,v) mem:write_u16(a,v&65535) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local f,taps=0,{}
local drift,steer,skid=0,0,0
local samples,bias,checks=0,0,{0,0,0}
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end
 if f==710 then
  assert(r(0x60600)==(classic and 0 or 1))
  gear:set_value(1)
  taps[1]=mem:install_read_tap(0x61800,0x637ff,"nohits",function()
   if cpu.state.CURPC.value==0x50de then return 0 end
  end)
  taps[2]=mem:install_write_tap(0x260050,0x260051,"dx",function(_,v)
   local pc=cpu.state.CURPC.value
   local diff=((v-r(0x260050)+32768)&65535)-32768
   if pc==0xbfac then drift=i(0x60c26)
   elseif pc==0xbfd4 then skid=diff
   elseif pc==0xc2a8 then
    local raw=i(0x260954)-i(0x260bfe)
    local pos=r(0x260006)
    if r(0x60b12)==1 and math.abs(raw)<64 then
     assert(i(0x2600ce)==0 and drift==0 and steer==0 and skid==0,"uncommanded pull at "..pos)
     samples=samples+1
     if raw<0 then
      bias=bias+1
      if pos>=279 and pos<350 then checks[1]=checks[1]+1 end
      if pos>=683 and pos<790 then checks[2]=checks[2]+1 end
      if pos>=1064 and pos<1120 then checks[3]=checks[3]+1 end
     end
    end
    drift,steer,skid=0,0,0
   elseif pc>0x3d800 then steer=((cpu.state.D0.value+32768)&65535)-32768 end
  end)
 end
 if f<710 then return end
 w(0x260050,-r(0x260314))
 if r(0x260006)>1750 then
  print("steering","neutral",samples,"negative samples",bias,table.unpack(checks))
  assert(samples>500 and bias>120 and math.min(table.unpack(checks))>25)
  print(classic and "PASS straight_classic" or "PASS straight") m:exit()
 end
end)
