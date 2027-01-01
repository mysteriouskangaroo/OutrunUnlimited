-- Two real checkpoint awards, large HUD digits, borrowing and expiry.
local case=(...) or "countdown"
local classic=case=="countdown_classic"
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v&65535) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local f=0

local function checkTime(v)
 local digits=string.format("%3d",v)
 for i=1,3 do
  local cell=0x1100ba+2*i
  local digit=tonumber(digits:sub(i,i))
  for row=0,1 do
   local want=digit and 0x8c80+2*digit+row or 0
   assert(r(cell+128*row)==want,string.format("TIME %d cell %x saw %x",v,cell+128*row,r(cell+128*row)))
  end
 end
 assert(r(0x60860)==tonumber(tostring(v),16),"seconds in RAM")
 for row=0,1 do
  local base=0x1100b2+128*row
  for i=0,3 do assert(r(base+2*i)==({0x896f,0x898b,0x898c,0x898d,0x898e,0x898f,0x899a,0x899b})[4*row+i+1]) end
  assert(r(base+8)==0x20 and r(base+16)==0x20,"TIME spacing")
  for i=0,4 do assert(r(base+18+i*2)==0x8909+i+5*row) end
 end
 for i=0,8 do assert(r(0x11014e+2*i)==0x8539,"nine digits") end
 print("hud",case,f,v)
end
local award
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end

 if f==750 then
  assert(r(0x6080c)==12 and r(0x60600)==(classic and 0 or 1))
  mem:write_u8(0x607c8,9)
  mem:write_u32(0x60884,0x99999999)
  local index=((mem:read_u8(0x60070)&0x30)>>1)*5+8
  award=tonumber(string.format("%x",mem:read_u8(0xe31a+index)))
  assert(award>0)
  w(0x260038,8) w(0x60860,0x99) w(0x60864,28) w(0x60b62,0xffff)
 elseif f==760 then
  checkTime(99+award)
  -- Release the normal banner interlock for a second simulated gate.
  w(0x60bce,0) w(0x60860,0x998) w(0x60b62,0xffff)
 elseif f==770 then
  checkTime(999) m.video:snapshot()
  w(0x60860,0x100) w(0x60864,10)
 elseif f==782 then
  checkTime(100) assert(r(0x2600d0)>0,"throttle lost at 100") m.video:snapshot()
 elseif f==800 then
  checkTime(99) m.video:snapshot()
  w(0x60860,0x10) w(0x60864,0)
 elseif f==810 then
  checkTime(9) w(0x60860,1) w(0x60864,0)
 elseif f==820 then
  checkTime(0) assert(r(0x6080c)==12) w(0x60864,0)
 elseif f==828 then
  assert(r(0x6080c)==15 or r(0x6080c)==16,"timeout")
  print("PASS "..case) m:exit()
 end
end)
