local top,driveRatio=dofile("../speed.lua")
-- Full first fork, then an ordinary acceleration through traffic with
-- selected contacts. Change the hit test's lateral separation only.
local count=...
local name="traffic_hit"..count
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v&65535) end
local function pc() return cpu.state.CURPC.value end
local service=m.ioport.ports[":SERVICE"]
local coin,start=service.fields["Coin 1"],service.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=service.fields["Gear Shift"]
local f,age,hits,last=0,0,0,-1000
local taps={}
local violation
local returned,refill,resumed,peak,slowest=0,0,0,0,top
local function recovery() return mem:read_u8(0x6073f) end
local function watch()
 taps[1]=mem:install_read_tap(0x61800,0x637ff,"align",function(a,d)
  if pc()==0x50f8 then
   if age>=140 and hits<count and f-last>40 then return 0 end
   return 1000
  end
 end)
 taps[2]=mem:install_write_tap(0x260068,0x260069,"hit",function(a,d)
  if pc()==0x5182 then
   last=f hits=hits+1
   slowest=math.min(slowest,d)
   returned,refill,resumed=0,0,0
  end
 end)
 taps[3]=mem:install_write_tap(0x61800,0x637ff,"spawn",function(a)
  if pc()~=0x4ca0 or (a&63)~=2 or hits==0 then return end
  local left,n=recovery(),r(0x60b30)
  if left>0 then
   if left>=135 or r(0x260068)<230 then violation="refill before acceleration" end
   if n>=(left>=60 and 2 or 3) then violation="refill into pack" end
   for i=1,n do
    local other=mem:read_u32(0x60940+4*(i-1))
    if r(other+0x24)<=8 then violation="duplicate at horizon" end
   end
  else
   resumed=resumed+1
  end
  if refill==0 then refill=age end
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
 if f<710 then return end
 if f==710 then gear:set_value(1) watch() end
 local n,s,width=r(0x60606),r(0x260310),r(0x260314)
 w(0x60860,0x60)
 -- Seed the first split. From stage 2 on, leave speed, transmission,
 -- traffic positions and the recovery counter entirely to the game.
 if n==0 then
  if f==920 then w(0x260006,0x79d) end
  w(0x260050,s==0 and -width or width)
  w(0x260068,top) w(0x26079c,top)
  w(0x260786,31) w(0x260780,driveRatio)
  mem:write_u32(0x260782,241*65536)
  w(0x60b58,0)
  return
 end
 age=age+1
 w(0x260050,-width)
 assert(n==1,"left stage 2")
 if hits==0 then assert(age<600,"missed traffic impact") return end
 local left=recovery()
 assert(not violation,violation)
 if f==last+1 then assert(left==180,"hit did not restart recovery") end
 if left==0 and returned==0 then returned=age end
 -- Count close cars through two seconds beyond the return to full density.
 if returned==0 or age-returned<=120 then
  local near=0
  for i=r(0xf20a),r(0xf20a)+r(0xf20c)-1 do
   local a=0x61800+i*64
   if mem:read_u8(a)>=128 and r(a+0x24)>=64 then near=near+1 end
  end
  peak=math.max(peak,near)
 end
 if age==1380 then
  print("traffic",name,"hits",hits,"lowest hit speed",slowest,"peak close",peak,
        "first refill",refill,"recovery ended",returned,"normal spawns",resumed)
  assert(hits==count and slowest<180 and peak<=2,"collision pack")
  assert(refill>0 and refill<returned and resumed>0 and r(0x260068)>300,"traffic did not resume")
  print("PASS "..name) m:exit()
 end
end)
