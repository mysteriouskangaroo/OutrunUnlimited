-- Qualify with a seeded score, then use three real pedal presses. Verify
-- complete rendered frames across the ranking -> attract/menu transition.
local scenario=(...) or "initials"
local classic=scenario=="initials_classic"
local interrupt=scenario=="initials_coin"
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local f,state,age=0,-1,0
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local t,done=0,nil
local blackout,displayed,inserted=0,0,nil
local function pixel(data,x,y)
 return string.unpack("<I4",data,4*(320*y+x)+1)&0xffffff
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
  mem:write_u8(0x607c8,4)
  mem:write_u32(0x60884,0x91234567)
  w(0x60860,0) w(0x60864,1) w(0x260006,1200)
 end
 state=r(0x6080c)
 if state==20 and mem:read_u8(0x60414)==2 then
  t=t+1
  if t==1 then m.video:snapshot() end
  if t%35==10 then gas:set_value(220) elseif t%35==24 then gas:set_value(0) end
 end
 if not done and state==20 and mem:read_u8(0x60417)==3 then done=f end
 if not done then return end
 local age=f-done
 assert(mem:read_u32(0x60472)==0x41414124)
 if age==30 then m.video:snapshot() end
 if age<170 then return end
 local data=m.screens[":screen"]:pixels()
 if interrupt and not inserted and state==1 and r(0x60608)>0 then
  inserted=f
  coin:set_value(1)
 elseif inserted and f==inserted+6 then coin:set_value(0) end
 if pixel(data,0,0)==0 then
  assert(displayed==0)
  for y=0,223 do
   for x=0,319,17 do assert(pixel(data,x,y)==0,"partial blank") end
  end
  blackout=blackout+1
 elseif blackout==0 then
  assert(state==20 and pixel(data,120,85)==0x840000,"partial ranking")
 else
  displayed=displayed+1
  assert(r(0x60608)==0)
  if interrupt then
   assert(inserted and state==6 and r(0x60602)==1,"missing coin")
   assert(pixel(data,0,0)==pixel(data,3,210))
  else
   assert(state==1 and pixel(data,0,0)==0x0094ff,"early grid")
   assert(pixel(data,120,85)~=0 and pixel(data,0,126)~=0)
  end
  if displayed==1 then m.video:snapshot() end
  if displayed==10 then
   assert(blackout>=8 and blackout<=30)
   print("PASS "..scenario,blackout,"blank frames")
   m:exit()
  end
 end
end)
