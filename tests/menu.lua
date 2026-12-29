local top=dofile("../speed.lua")
-- Use coin, steering and Start inputs. Compare the rendered frames, including sprites.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local f,image=0,nil
local function r(a) return mem:read_u16(a) end
local function label(addr,word,color)
 for i=1,#word do assert(r(addr+2*(i-1))==(color or 0x8400)+word:byte(i)) end
end
local function checkMap()
 label(0x110abc,"293 KMH",0x8200)
 label(0x110ae4,top.." KMH",0x8200)
 label(0x110bb8,"NORMAL GRIP")
 label(0x110be0,"BETTER GRIP")
 label(0x110c5c,"FOR HIGHER SPEED")
 local classic,all=0,0
 for row=0,4 do
  local base=0x1103c2+row*0xfc
  for i=0,row do
   local node=base+8*i
   if r(node)==0x8c4f then classic=classic+1 else assert(r(node)==0x824f) end
   if r(node+40)==0x8c4f then all=all+1 end
  end
 end
 assert(classic==5 and all==15)
end
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==240 then
  assert(r(0x6080c)==6 and r(0x60f08)==0xffff and r(0x60f0a)==0xffff)
  assert(r(0x60604)==0 and r(0x110238)==0x863b and r(0x11025e)==0x8020)
  checkMap()
  image=m.screens[":screen"]:pixels()
  assert(type(image)=="string" and #image>0)
  m.video:snapshot()
 end
 if f>240 and f<=340 then assert(image==m.screens[":screen"]:pixels(),"motion") end
 if f==340 then wheel:set_value(210) end
 if f==370 then
  checkMap()
  assert(r(0x60604)==1 and r(0x110238)==0x8020 and r(0x11025e)==0x863b)
  m.video:snapshot()
 end
 if f==400 then start:set_value(1) elseif f==406 then start:set_value(0) end
 if f==450 then
  assert(r(0x6080c)==7 and r(0x60600)==1 and r(0x60602)==0)
  m.video:snapshot()
  print("PASS menu", "100 still frames, 5 / 15 lit stops, radio")
  m:exit()
 end
end)
