local top=dofile("../speed.lua")
-- Capture the actual input/output of the steering hook without modifying
-- any registers. Hold road position while varying car speed and contact.
local classic=(...)==true
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local f=0
local cpu=m.devices[":maincpu"]
local reads,writes,entry,before
local errorSeen=false
local expected=0
local trials={{70,210,0},{170,50,0},{293,210,0},{classic and 290 or top,50,0},{240,200,3},{200,128,0},
 -- Tight bends in both directions at the mode's maximum, without braking.
 {classic and 293 or top,210,0,45,2},{classic and 293 or top,50,0,45,3}}
local trial,steps,total,output,carry,age=0,0,0,0,0,0
local function signed(n) return ((n+32768)&0xffff)-32768 end
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) end
 if f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==750 then
  entry=mem:read_u32(0xc282)
  reads=mem:install_read_tap(0x60600,0x60601,"steering_in",function()
   if cpu.state.CURPC.value==entry then
    before=signed(cpu.state.D0.value)
    if age==0 then carry=mem:read_i16(0x6060a) end
   end
  end)
  writes=mem:install_write_tap(0x260050,0x260051,"steering_out",function(_,data)
   local pc=cpu.state.CURPC.value
   if before and pc>=entry and pc<entry+128 then
    local result=signed(cpu.state.D0.value)
    local enabled=not classic and r(0x60b1a)==0 and before~=0
    local extra=enabled and math.max(0,r(0x260068)-293) or 0
    carry=extra>0 and carry+before*extra or 0
    local gain=math.modf(carry/293)
    carry=carry-293*gain
    if age>=8 then expected=expected+before*(1+extra/293) end
    if result~=before+gain then errorSeen=true end
    if age>=8 then
     local radius=trials[trial][4]
     if radius and (r(0x60b10)~=radius or r(0x60b12)~=trials[trial][5]) then errorSeen=true end
     steps=steps+1 total=total+before output=output+result
    end
    age=age+1
    before=nil
   end
  end)
 end
 if f<750 then return end
 assert(not errorSeen,"steering gain")
 if (f-750)%48==0 then
  if trial>0 then
   print("steering",trials[trial][1],steps,total,output)
   assert(steps==16)
   if trial<=4 or trial>=7 then
    assert(math.abs(total)>0)
    assert(math.abs(output-expected)<1.001)
   else
    assert(total==output)
    if trial==6 then assert(output==0) end
   end
  end
  trial=trial+1
  if trial>#trials then
   assert(reads and writes)
   print(classic and "PASS steering_classic" or "PASS steering")
   m:exit() return
  end
  wheel:set_value(trials[trial][2])
  steps,total,output,age,expected=0,0,0,0,0
 end
 local speed,_,dirt,radius,turn=table.unpack(trials[trial])
 if radius then
  assert(r(0x2600d2)==0,"brake")
  w(0x60b10,radius) w(0x60b12,turn)
 end
 -- Prevent passing traffic from centering the wheel during a collision.
 for i=r(0xf20a),r(0xf20a)+r(0xf20c)-1 do
  local base=0x61800+i*64
  if mem:read_u32(base+2)==0x4daa and r(base+0x24)>64 then
   mem:write_u32(base+0x24,0x400000)
  end
 end
 w(0x260050,-r(0x260314)) w(0x260006,150)
 w(0x260068,speed) w(0x26079c,speed) w(0x60b1a,dirt)
end)
