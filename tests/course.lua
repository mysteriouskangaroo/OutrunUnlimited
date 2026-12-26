-- Enter through the real menu. Seed only the driving fixture, then follow
-- the game-over/ending path into the map and through to the ranking screen.
local scenario=(...) or "course"
local classic=scenario=="course_classic"
local finish=scenario=="course_finish"
local fork=scenario=="course_fork"
local target=finish and 1500 or fork and 500+math.floor((0x79c+100)*100/0x94d) or 850
local seen,last,arrived=false,-1,false
local controller=0x61880
local car=controller+26*64
local cup=controller+56*64
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local f,state,age=0,-1,0
-- Walk the road from the start in display order, independently of the
-- ROM's position formulas. Every non-road cell must stay sand.
local road={}
local function verifyTrail(progress)
 local x,y=2,12
 local directions={{0,1},{1,0},{0,-1},{1,0}}
 for leg=0,14 do
  local d=directions[leg%4+1]
  local vertical=d[1]==0
  local count=vertical and 10 or 5
  for n=0,count-1 do
   local address=0x10f030+x*2+y*128
   local lit=progress>=leg*100+n*(100//count)
   local tile=n==0 and (lit and 0xb08 or 0xb10) or
    vertical and (lit and 0xea1 or 0x857) or (lit and 0x1c11 or 0x1bc2)
   assert(r(address)==tile,string.format("trail %d %d %04x",leg,n,r(address)))
   road[address]=true
   x=x+d[1] y=y+d[2]
  end
 end
 assert(r(0x10f634+70)==(progress==1500 and 0xb08 or 0xb10))
 road[0x10f634+70]=true
 for row=12,22 do
  for col=2,37 do
   local a=0x10f030+row*128+col*2
   assert(road[a] or r(a)==0x1310,"unintended connection")
  end
 end
end
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) end
 if f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==750 then
  assert(r(0x6080c)==12 and r(0x60600)==(classic and 0 or 1))
  if finish then
   w(0x60606,14) w(0x260002,4) w(0x260038,32)
   w(0x260006,0x79d) w(0x60860,4)
  else
   if not classic then w(0x60606,fork and 5 or 8) end
   if fork then w(0x260310,2) end
   w(0x260006,fork and 100 or 1200) w(0x60860,0) w(0x60864,1)
  end
 end
 if finish and f>=750 and f<880 then w(0x260068,280) w(0x26079c,280) end
 if state~=r(0x6080c) then state=r(0x6080c) age=0 end
 age=age+1
 if state==18 and age>=12 then
  if classic then
   if age==90 then
    assert(mem:read_u32(controller+2)==0x345e and mem:read_u32(car+2)==0x36b2)
    assert(r(0x60c1a)==math.floor(1200*27/0x94d))
    m.video:snapshot() arrived=true
   end
  else
   local step,now=r(0x60c14),r(0x60c12)
   assert(r(0x60c10)==target,"distance "..r(0x60c10))
   assert(now==math.min(step*100//14,target))
   if now~=last then
    assert(last<0 or now>last)
    verifyTrail(now)
    local leg=math.min(now//100,14)
    local fraction=now-leg*100
    local x,y=17,104
    for i=0,leg do
     local p=i==leg and fraction or 100
     if i%2==1 then x=x+(p*40)//100
     elseif i%4==0 then y=y+(p*80)//100
     else y=y-(p*80)//100 end
    end
    assert(mem:read_i16(car+12)+160==x and r(car+14)==y,"marker")
    assert(mem:read_u32(car+24)==({0x10c6c,0x10c58,0x10c62,0x10c58})[leg%4+1])
    assert(mem:read_u8(cup)>=128 and mem:read_u16(mem:read_u32(cup+24)+8)==0x1ba4)
    assert(r(cup+12)==138 and r(cup+14)==91 and r(0x110578)==0x8ef6)
    local caption=""
    for j=0,22 do caption=caption..string.char(mem:read_u8(0x110cc3+j*2)) end
    local pct=now*100//1500
    assert(caption==string.format("STAGE %02d    COURSE %3s%%",leg+1,string.format("%02d",pct)),caption)
    last=now
   end
   if age==80 then m.video:snapshot() end
   if now==target and r(0x60c2e)<110 and not arrived then
    assert(step==(target*14+99)//100)
    local caption=""
    for j=0,22 do caption=caption..string.char(mem:read_u8(0x110cc3+j*2)) end
    print("course",scenario,caption,step)
    assert(caption:sub(-4)==(finish and "100%" or fork and " 39%" or " 56%"))
    arrived=true
    m.video:snapshot()
   end
  end
  seen=true
 end
 if state==20 and age==70 then
  assert(seen and arrived)
  if not classic then assert(r(0x110578)~=0x8ef6) end
  m.video:snapshot()
  print("PASS "..scenario)
  m:exit()
 end
end)
