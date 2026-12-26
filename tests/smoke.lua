local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local sub=m.devices[":subcpu"].spaces["program"]
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local f,last=0,-1
local seen={}
emu.register_frame_done(function()
 f=f+1
 local state=mem:read_u16(0x6080c)
 if state~=last then
  print(f,state,mem:read_u8(0x60052),mem:read_u16(0x60600),mem:read_u16(0x60860))
  last=state
 end
 if f>120 then seen[state]=true end
 if f==240 then coin:set_value(1) elseif f==246 then coin:set_value(0) end
 for _,t in ipairs({300,430,560}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==1100 then
  assert(seen[1] and seen[7] and state==12)
  assert(mem:read_u32(4)==0x7b1e and sub:read_u32(4)==0x1000)
  assert(mem:read_u16(0x260768)==1)
  if mem:read_u16(0x110162)==0x8452 then
   assert(mem:read_u16(0x1100f0)==0x835e and mem:read_u16(0x110170)==0x835e)
  else
   assert(mem:read_u16(0x11016e)==0x835e)
  end
  print("PASS smoke")
  m:exit()
 end
end)
