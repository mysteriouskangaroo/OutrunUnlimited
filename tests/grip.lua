local top=dofile("../speed.lua")
-- Hold a common road position and supply controlled road profile samples
-- to BF6E. Measure the actual two lateral writes over short and long bends.
local classic=(...)==true
local name=classic and "grip_classic" or "grip"
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v&65535) end
local function pc() return cpu.state.CURPC.value end
local function signed(x) return ((x+32768)&65535)-32768 end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local f,taps,rows,index,tick=0,{},{},1,0
local steerIn,driftIn
local drift,steer,turn,delta=0,0,nil,nil
for _,n in ipairs({12,96}) do
 for _,radius in ipairs({45,61,121,316}) do
  for _,dir in ipairs({-1,1}) do
   -- Road sample is the signed separation of two profile entries.
   local sample=dir*math.floor(34000/radius)
   rows[#rows+1]={n=n,r=radius,dir=dir,sample=sample,v=classic and 293 or top}
  end
 end
end
-- Exercise the threshold, fractional progress and braking back down.
-- Repeat the 12-tick radius 61 pair at each intermediate speed.
if not classic then
 for _,v in ipairs({293,294,293+(top-293)//4,293+(top-293)//2,293+3*(top-293)//4,293}) do
  for _,dir in ipairs({-1,1}) do
   rows[#rows+1]={n=12,r=61,dir=dir,sample=dir*math.floor(34000/61),v=v}
  end
 end
end
local q
local function read(a,fn)
 taps[#taps+1]=mem:install_read_tap(a,a+1,"grip"..#taps,function()
  if q then return fn(pc()) end
 end)
end
local function watch()
 read(0x260954,function(p) if p==0xbf74 then return q.sample&65535 end end)
 read(0x260bfe,function(p) if p==0xbf78 then return 0 end end)
 read(0x260068,function(p)
  if p==0x6af4 or (p>=0x3e810 and p<0x3e85a) or (p>=0x3f11e and p<0x3f208)
      or (p>=0xc1b2 and p<0xc280) then return q.v end
 end)
 read(0x60b10,function(p) if p==0xc228 then return q.r end end)
 read(0x2600ce,function(p) if p==0xc1b2 then return (127*q.dir)&65535 end end)
 taps[#taps+1]=mem:install_read_tap(0x61800,0x637ff,"avoid",function()
  if pc()==0x50de then return 0 end
 end)
 taps[#taps+1]=mem:install_write_tap(0x260050,0x260051,"grip_out",function()
  if not q then return end
  local dx=signed(cpu.state.D0.value)
  if pc()==0xbfac then turn=dx end
  if pc()==0x3e84e then delta=dx end
  if pc()==0xc2a8 then
   assert(turn and delta and r(0x60b1a)==0,"missing steering or bend displacement")
   tick=tick+1
   -- A quick reversal can leave a fraction from the opposite direction.
   -- Observe both sides of the measurement window without clearing either.
   if tick==8 then
    steerIn,driftIn=mem:read_i16(0x6060a),mem:read_i16(0x607c4)
   end
   if tick>8 then
    drift=drift+turn
    steer=steer+delta
   end
   turn,delta=nil,nil
  end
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
 if f==750 then watch() assert(r(0x60600)==(classic and 0 or 1)) end
 if q and tick==q.n+8 then
  print("steering","bend",q.n,q.r,q.dir,q.v,steer,drift,steerIn,driftIn,
        mem:read_i16(0x6060a),mem:read_i16(0x607c4))
  assert(steer*q.dir<0 and drift*q.dir>0,"steering direction")
  index=index+1 tick,drift,steer=0,0,0
 end
 q=rows[index]
 if not q then print("PASS "..name) m:exit() return end
 w(0x260006,150) w(0x260050,-r(0x260314))
 w(0x260068,q.v) w(0x26079c,q.v)
 w(0x60860,0x60)
end)
