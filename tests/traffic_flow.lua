-- Sample actual forks, checkpoint writes and the first part of each
-- road. Hold a line and speed, isolate hits, leave all traffic live.
-- Shorter roads here are test skips, not complete races.
local speed=...
local name="traffic_"..speed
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
local f,old,age,v=0,-1,0,speed
local taps={}
local lastPhase,mergeAt,prior,merges,maxJump=0,0,0,0,0
local lateFrames,latePasses,changes,close=0,0,0,0
local total,samples,peak,inWindow=0,0,0,false
local varying=speed==245
local function observe()
 taps[1]=mem:install_read_tap(0x61800,0x637ff,"nohits",function()
  if cpu.state.CURPC.value==0x50de then return 0 end
 end)
 taps[2]=mem:install_write_tap(0x260068,0x260069,"speed",function()
  if cpu.state.CURPC.value==0x646a then return v end
 end)
 taps[3]=mem:install_read_tap(0x6080c,0x6080d,"pass",function()
  if cpu.state.CURPC.value==0x51d4 and inWindow then latePasses=latePasses+1 end
 end)
 taps[4]=mem:install_write_tap(0x61800,0x637ff,"new_lane",function(a)
  local pc=cpu.state.CURPC.value
  if pc==0x4ea4 or pc==0x4eb6 then
   local z=r(a-8)
   if z>=64 then close=close+1 end
   if z>=16 and z<=19 and mem:read_u8(a+2)&3==0 then changes=changes+1 end
  end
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
 if f==710 then gear:set_value(1) observe() end
 local n,s,width=r(0x60606),r(0x260310),r(0x260314)
 if n~=old then
  assert(n==old+1 and r(0x60600)==1 and r(0x6080c)==12)
  old=n age=0 total=0 samples=0 peak=0
 end
 age=age+1
 if varying then
  if s~=0 then v=333 elseif age<=480 then v=245 else v=math.min(333,245+(age-480)//3) end
 end
 local k=r(0x60b30)
 assert(k<=8)
 if lastPhase==7 and s==8 then mergeAt=f+4 prior=k end
 lastPhase=s
 if f==mergeAt then
  maxJump=math.max(maxJump,k-prior)
  merges=merges+1
 end
 local limit=(n==0 or n==3 or n==6 or n>=10) and (varying and 930 or 1000) or (varying and 170 or 210)
 inWindow=n>=10 and age>=110 and age<limit and s==0
 if inWindow then lateFrames=lateFrames+1 end
 if age>=110 and age<limit and s==0 then
  samples=samples+1 total=total+k peak=math.max(peak,k)
 end
 if age==limit and s==0 then
  assert(mem:read_u8(0x60614)==n and samples==limit-110)
  print("traffic","road",n+1,"mean",string.format("%.2f",total/samples),"peak",peak)
  if n==14 then
   print("traffic","final five",latePasses,lateFrames,"merges",merges,"largest jump",maxJump,"voluntary",changes,"late",close)
   assert(merges==14 and maxJump<=1 and close==0 and changes>0)
   print("PASS "..name) m:exit() return
  end
  w(0x260006,0x79d)
 end
 w(0x260050,s==0 and -width or (s>=8 or n%2==0) and width or -width)
 w(0x260068,v) w(0x26079c,v)
 w(0x260786,31) w(0x260780,0x55c)
 mem:write_u32(0x260782,241*65536)
 w(0x60b58,0) w(0x60860,0x60)
end)
