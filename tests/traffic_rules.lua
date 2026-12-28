-- Exercise the live traffic controller and a real actor, one seeded
-- 30 Hz update per row. Never change game state, code, or handler flow.
local classic=(...)==true
local name=classic and "traffic_rules_classic" or "traffic_rules"
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v&65535) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local rows={}
local function add(q) rows[#rows+1]=q end
-- Match eligibility across every stage and every possible low five
-- bits of the cruise speed. 192..223 have bit 5 clear.
for gates=0,14 do
 for roll=0,31 do
  add{g=gates,cruise=192+roll,target=(not classic and roll<gates) and -112 or 0}
 end
end
local turns=#rows
for _,x in ipairs({-112,0,112}) do
 add{x=x,cruise=224,target=classic and x or (x==0 and 112 or 0)}
end
for _,z in ipairs({15,16,19,20,63,64,128,255}) do
 add{z=z,target=(not classic and z>=16 and z<=19) and -112 or 0}
 for _,bits in ipairs({1,2}) do
  add{z=z,bits=bits,target=(classic or z<64) and (bits==1 and -112 or 112) or 0}
 end
end
add{busy=true,target=0}
add{spent=true,target=0}
add{v=229,target=0}
add{v=230,target=classic and 0 or -112}
add{bits=3,z=110,target=0,blocked=true}
add{x=12,to=112,bits=1,target=classic and 0 or 112}
for _,dv in ipairs({-7,-2,-1,0,1,2,7}) do
 add{cruise=200+dv,z=90,target=0,dv=dv}
end
local lanes=#rows
local function pace(g,v,t,count,limit,expected)
 if classic then expected=t%32==0 and count<limit end
 add{g=g,v=v,t=t,count=count,limit=limit,spawn=expected,z=90,target=0}
end
for g=0,14 do
 for _,v in ipairs({180,245,260,293,333}) do
  local interval=36-g+(333-v)//4
  pace(g,v,interval-1,1,7,false)
  pace(g,v,interval,1,7,true)
 end
end
pace(14,179,90,1,7,false)
pace(14,333,32,3,3,false)
pace(14,333,32,2,3,true)
pace(14,245,60,5,7,false)
pace(14,333,60,5,7,true)
local f,index,taps=0,1,{}
local q,actor,ctrl,advanced,attempt
local function hook(addr,key,callback)
 taps[#taps+1]=mem:install_read_tap(addr,addr+1,key,function(a,d)
  if q then return callback(cpu.state.CURPC.value,d) end
 end)
end
local function setup()
 actor=0x61800+64*r(0xf20a)
 for a=0x61800,0x637c0,64 do
  if mem:read_u32(a+2)==0x4adc then ctrl=a end
 end
 assert(ctrl and r(0x60600)==(classic and 0 or 1))
 hook(0x260068,"traffic_speed",function(pc)
  if pc>=0x3edea and pc<0x3f200 then return q.v or 333 end
 end)
 hook(0x60614,"test_gates",function(pc)
  if pc>=0x3edea and pc<0x3f200 then return (q.g or 14)<<8 end
 end)
 hook(0x60b30,"test_count",function(pc)
  if pc==0x3edea then return q.count or 8 end
 end)
 hook(0x60bd2,"test_limit",function(pc)
  if pc>=0x3edea and pc<0x3f200 then return q.limit or 7 end
 end)
 hook(0xf20a,"spawn_attempt",function(pc)
  if pc==0x4b86 then attempt=true end
 end)
 taps[#taps+1]=mem:install_write_tap(actor+0x24,actor+0x25,"updated",function()
  if q and cpu.state.CURPC.value==0x4f1c then advanced=true end
 end)
end
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f<750 then return end
 if f==750 then setup() end
 if advanced then
  local x,to=mem:read_i16(actor+0x22),mem:read_i16(actor+0x2c)
  assert(to==q.target,string.format("row %d lane %d expected %d",index,to,q.target))
  assert(math.abs(x-(q.x or 0))<=4,"abrupt lateral step")
  if index<=turns then assert(r(actor+0x34)==(to~=0 and 1 or 0),"decision marker") end
  if q.dv then assert(r(actor+0x28)==200+math.min(2,math.max(-2,q.dv))) end
  if q.blocked then assert(r(actor+0x28)==175) end
  if q.spawn~=nil then assert(attempt==q.spawn,"spawn row "..index) end
  index=index+1
 end
 q=rows[index]
 if not q then
  print("traffic",name,"lane cases",lanes,"including cruise samples",turns,"spawn cases",#rows-lanes)
  print("PASS "..name) m:exit() return
 end
 advanced,attempt=false,false
 assert(r(0x6080c)==12 and f<2300,"actor stalled at "..index)
 w(0x260006,40)
 w(ctrl+0x1e,(q.t or 1)-1)
 mem:write_u8(actor,0x89)
 mem:write_u32(actor+2,0x4daa)
 mem:write_u32(actor+0x24,(q.z or 16)*65536)
 w(actor+0x22,q.x or 0) w(actor+0x2c,q.to or q.x or 0)
 w(actor+0x28,200) w(actor+0x32,q.cruise or 192) w(actor+0x36,175)
 w(actor+0x34,q.spent and 1 or 0)
 mem:write_u8(actor+0x2e,q.bits or 0)
 mem:write_u32(0x60940,actor)
 w(0x60b30,q.busy and 2 or 1)
 if q.busy then
  mem:write_u32(0x60944,actor+64)
  w(actor+64+0x24,28)
 end
end)

