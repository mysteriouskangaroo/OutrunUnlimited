-- Actual coins and two Start edges. Inspect the blitted tile codes.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local f=0
local function text()
 local t=""
 for i=0,10 do t=t..string.char(mem:read_u8(0x110d35+2*i)) end
 return t
end
local function check(value)
 print(f,mem:read_u8(0x60052),text())
 m.video:snapshot()
 assert(text()==value)
end
emu.register_frame_done(function()
 f=f+1
 if f==180 or f==350 then coin:set_value(1) end
 if f==186 or f==356 then coin:set_value(0) end
 if f==260 or f==450 then start:set_value(1) end
 if f==266 or f==456 then start:set_value(0) end
 if f==160 then check("COWREDIT  0") end
 if f==320 then check("COWREDIT  1") end
 if f==410 then check("COWREDITS 2") end
 if f==460 then
  assert(mem:read_u8(0x60052)==1 and mem:read_u16(0x6080c)==8)
  for i=0,10 do assert(mem:read_u16(0x110d34+2*i)==0x8620) end
 end
 if f==550 then
  -- The speed display now owns the middle of the former credit line.
  assert(mem:read_u16(0x6080c)==9 and mem:read_u16(0x110d3c)==0x8a77)
  assert(mem:read_u16(0x110d48)==0x8620)
  print("PASS credits") m:exit()
 end
end)
