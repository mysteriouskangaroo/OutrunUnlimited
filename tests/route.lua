local top=dofile("../speed.lua")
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
-- Reconstruct each run of 64 tile IDs independently from the selected
-- course record, then check every loaded row on every physical page.
local function scenery(n,slot)
 local record=0x17eac+12*mem:read_u8(0x17e84+slot)
 local function layer(which,base,pages)
  local rows=mem:read_u8(record+which)
  local src=mem:read_u32(record+2+which*4)
  local mismatch=0
  for page=0,pages-1 do
   for row=0,rows-1 do
    local dst=0x100f80+0x1000*(base+page)-128*row
    local x=0
    while x<64 do
     local tile,len=r(src),1
     src=src+2
     if tile==0 then tile,len=r(src),r(src+2)+1 src=src+4 end
     for _=1,math.min(len,64-x) do
      if r(dst+2*x)~=tile then mismatch=mismatch+1 end
      x=x+1
     end
    end
   end
  end
  return mismatch
 end
 local set=n%2
 local fg,bg=layer(0,4*set,4),layer(1,8+3*set,3)
 -- A vertical scroll can swap the bytes. Each active pair must select
 -- two pages of the set we just compared, never the cleared set.
 local function visible(addr,first,size)
  local pair=r(addr)
  if pair&255==255 then pair=pair>>8 end
  local a,b=pair&15,(pair>>4)&15
  assert(a>=first and a<first+size and b==first+(a-first+1)%size,"visible pages")
 end
 visible(0x110e80,4*set,4)
 visible(0x110e82,8+3*set,3)
 print("scenery",n+1,slot,fg,bg,string.format("%04x %04x",r(0x110e80),r(0x110e82)))
 assert(fg==0 and bg==0,"tile mismatch in stage "..(n+1))
 if not classic and n==4 then m.video:snapshot() end
end

local max=0
local bridge,tap={},nil
local function observeForkPages(addr,value)
 local pc=m.devices[":maincpu"].state.CURPC.value
 if pc~=0xda70 and pc~=0xdaa0 then return end
 local stage=old+1
 local foreground=pc==0xda70
 local expected=old%2==0 and (foreground and 0xff07 or 0xff8d) or (foreground and 0xff43 or 0xffba)
 assert(value==expected,string.format("stage %d bridge %04x expected %04x",stage,value,expected))
 bridge[stage]=(bridge[stage] or 0)|(foreground and 1 or 2)
end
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
 if f==690 then tap=mem:install_write_tap(0x60f08,0x60f0b,"fork_pages",observeForkPages) end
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
   scenery(n,slots[n+1])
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
  assert(tap)
  for stage=1,n do assert(bridge[stage]==3,"missing bridge "..stage) end
  print("scenery","verified fork pairs",n)
  if classic then
   assert(n==4 and r(0x60be8)==2 and max>=293 and max<=294)
  else
   assert(n==14 and r(0x60be8)==0 and max==top)
  end
  print(reverse and "PASS reverse" or "PASS route") m:exit()
 elseif f>710 then print("unexpected",state) m:exit() end
end)
