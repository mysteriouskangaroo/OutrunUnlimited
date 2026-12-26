local reverse = (...) == true
-- Only the fixture seeds position and car state. The two CPUs still handle the split.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local f,old,age,phase=0,-1,0,-1
-- Left forks increment the within-row index. Start at all-left each time.
local slots={}
for row=0,4 do
 for lefts=row,0,-1 do slots[#slots+1]=row*8+lefts end
end
local classic=io.open('classic.flag','r')
if classic then classic:close() slots={0,9,17,26,34} end
local max=0
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 60 or 210) end
 if f==250 then m.video:snapshot() end
 if f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(220) end
 if f==970 and r(0x26078c)==0 then gear:set_value(1) end
 local state=r(0x6080c)
 if f<690 then return end
 local n,p,s=r(0x60606),r(0x260006),r(0x260310)
 local speed=r(0x260068)
 if classic then n=r(0x260002) end
 if state==12 then
  if n~=old then
   print("track",n,r(0x260002),r(0x260038),f,r(0x60860))
   assert(n==old+1 and r(0x260038)==slots[n+1])
   assert(r(0x260002)==math.floor(slots[n+1]/8))
   old=n age=0
  end
  age=age+1
  if phase~=s or f%150==0 then
   print(f,s,p,speed,r(0x260786),r(0x26078c),r(0x60b10),r(0x60b1a),r(0x60b62))
   phase=s
  end
  if age==40 then
   local key=mem:read_u8(0x260010+slots[n+1])
   assert(mem:read_u32(0x60a0c)==mem:read_u32(0xe528+key*4),"main pointer")
   assert(mem:read_u32(0x2604f0)==m.devices[":subcpu"].spaces.program:read_u32(0x1224+key*4),"sub pointer")
  end
  max=math.max(max,speed)
  if f==1650 then print("max",max) m.video:snapshot() end
  if n==0 and f<2070 then
   if p>40 then w(0x260006,40) end
  elseif age>=64 and s==0 then
   w(0x260006,0x79d)
  elseif s==2 and p<0x40 then w(0x260006,0x40)
  elseif s==4 and p<0x90 then w(0x260006,0x90)
  elseif s>=10 and s<=15 and p<0x181 then w(0x260006,0x181) end
  if s==5 and not classic then
   assert(r(0x260038)+8==slots[n+2],"preview slot")
   local left=(n%2==0)~=(reverse==true)
   assert(r(0x260312)==(left and 0xffff or 0),"physical half")
  end
  local width=r(0x260314)
  -- Keep moving traffic out of the acceleration measurement. A collision
  -- at the fixed road position can otherwise cut the run short of top speed.
  if n==0 and f<2070 then
   for actor=r(0xf20a),r(0xf20a)+r(0xf20c)-1 do
    local base=0x61800+64*actor
    if mem:read_u32(base+2)==0x4daa and r(base+0x24)>64 then
     mem:write_u32(base+0x24,0x400000)
    end
   end
  end
  if s==0 then w(0x260050,-width)
  elseif s<8 then w(0x260050,((n%2==0)~=(reverse==true) and width or -width))
  else w(0x260050,width) end
  if s==5 then w(0x260006,180) elseif s==6 then w(0x260006,280) elseif s==7 then w(0x260006,370) end
  if s==10 then w(0x260006,0x300) end
  if n>0 or f>2070 then
   w(0x260068,280) w(0x26079c,280)
   w(0x60b58,0)
  end
 elseif state==13 then
  print("end",n,max,r(0x60be8))
  if classic then
   assert(n==4 and r(0x60be8)==2 and max>=293 and max<=294)
  else
   assert(n==14 and r(0x60be8)==0 and max==333)
  end
  print(reverse and "PASS reverse" or "PASS route") m:exit()
 elseif f>710 then print("unexpected",state) m:exit() end
end)
