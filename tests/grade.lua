local top,driveRatio=dofile("../speed.lua")
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local f,old,age=0,-1,0
local raised,settled,seenBusy,forced=0,0,false,false
local long,up,down=false,false,false
local lastProfile=-1
-- Follow all real forks. Keep the full road length wherever a stage
-- script can raise the horizon. On the fourth road request the same
-- profile early and enter the fork while high to exercise recovery.
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end
 if f<710 then return end
 if f==710 then gear:set_value(1) end
 local n,p,s=r(0x60606),r(0x260006),r(0x260310)
 local width=r(0x260314)
 local ptr=0x261800+r(0x26003a)
 local grade=mem:read_i16(ptr+0x3d0)-mem:read_i16(ptr+0x3e0)
 local id=mem:read_u8(0x260010+r(0x260038))
 local horizon=mem:read_u32(0x260732)
 local profile=r(0x260066)
 if n~=old then
  if old>=0 then
   assert(n==old+1 and horizon==576 and grade==18,"tilted stage "..(n+1))
   if long then assert(up and down,"missing natural transition on "..(old+1)) end
  end
  age=0 old=n
  long=id==0x3b or id==0x20 or id==0x25
  up,down=false,false
  print("grade",n+1,id,f,horizon,grade)
 end
 age=age+1
 if n==1 and p>=1200 and p<=1230 and profile==187 then seenBusy=true end
 if profile~=lastProfile then
  print("profile",n+1,p,s,profile,horizon,grade)
  lastProfile=profile
 end
 if horizon==864 and not up then
  up=true raised=raised+1
  print("raised",n+1,p)
 end
 if up and not down and horizon==576 then
  down=true settled=settled+1
  print("level",n+1,p,s)
  if long then assert(s==0,"missed scripted return to level") end
 end
 if n==2 and (age==18 or age==120 or age==310) then m.video:snapshot() end
 if n==3 and age==10 then w(0x260066,131) w(0x260536,1) end
 if n==3 and s==0 and age>=100 and not forced then
  assert(horizon==864)
  forced=true
 end
 if n==14 and age==50 then
  print("grade totals",raised,settled,seenBusy,forced)
  assert(seenBusy and forced and raised==settled and raised>=3)
  print("PASS grade") m:exit() return
 end
 if not long and age>=(n==2 and 320 or 100) and s==0 then w(0x260006,0x79d) end
 w(0x260050,s==0 and -width or (s>=8 or n%2==0) and width or -width)
 w(0x260068,top) w(0x26079c,top)
 w(0x260786,31) w(0x260780,driveRatio)
 mem:write_u32(0x260782,241*65536)
 w(0x60b58,0) w(0x60860,0x60)
 for i=r(0xf20a),r(0xf20a)+r(0xf20c)-1 do
  local base=0x61800+i*64
  if mem:read_u32(base+2)==0x4daa and r(base+0x24)>64 then mem:write_u32(base+0x24,0x400000) end
 end
end)
