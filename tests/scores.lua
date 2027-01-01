-- Feed the native ranking state two large BCD scores. No writes to either table.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces["program"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local f=0
local function tabledata(a)
 local result={}
 for i=0,279 do result[i+1]=string.char(mem:read_u8(a+i)) end
 return table.concat(result)
end
local classic,unlimited
local function insert(score,high)
 mem:write_u8(0x607c8,high or 0)
 mem:write_u32(0x60884,score)
 w(0x6080c,19)
end
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 for _,t in ipairs({250,380,750,850}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f%50==0 then print(f,r(0x6080c),r(0x60600),r(0x60604),mem:read_u32(0x6046e),mem:read_u32(0x60620)) end
 if f==230 then assert(tabledata(0x6046e)==tabledata(0x60620)) end
 if f==280 then insert(0x91234567) end
 if f==330 then
  assert(mem:read_u32(0x6046e)==0x91234567)
  classic=tabledata(0x6046e)
  w(0x6080c,6) wheel:set_value(205)
 end
 if f==400 then
  assert(r(0x60600)==1 and classic==tabledata(0x60620))
  w(0x60bdd-1,1)
  w(0x60b32,24000) w(0x60b34,15210)
  insert(0x97654321)
 end
 if f==650 then
  -- At the board video rate, 39210 frames is 10 minutes 52.90 seconds.
  local digits=""
  for _,offset in ipairs({-2,0,4,6,10,12}) do
   digits=digits..tostring(r(0x10e46a+offset)-0x8030)
  end
  print("clock","record",39210,digits)
  assert(digits=="105290",digits)
  assert(r(0x110468)==0x8431 and r(0x11046a)==0x8430,"first row record palette")
  m.video:snapshot()
 end
 if f==700 then
  assert(mem:read_u32(0x6046e)==0x97654321 and classic==tabledata(0x60620))
  assert(r(0x60476)==39210)
  unlimited=tabledata(0x6046e)
  w(0x6080c,6) wheel:set_value(45)
 end
 if f==780 then
  assert(classic==tabledata(0x6046e) and unlimited==tabledata(0x60620))
  w(0x6080c,6) wheel:set_value(205)
 end
 if f==880 then
  assert(unlimited==tabledata(0x6046e) and classic==tabledata(0x60620))
  insert(0,1)
 end
 if f==926 then
  assert(mem:read_u32(0x6046e)==0 and mem:read_u8(0x60475)==0x21)
  assert(tabledata(0x6046e):sub(15)==unlimited:sub(1,266),"row shift")
  w(0x6080c,6)
 end
 if f==950 then insert(0x11110000,1) end
 if f==1000 then
  assert(mem:read_u8(0x60475)==0x21 and mem:read_u32(0x6046e)==0x11110000)
  assert(mem:read_u8(0x60483)==0x21 and mem:read_u32(0x6047c)==0)
  assert(mem:read_u32(0x6048a)==0x97654321 and classic==tabledata(0x60620))
  print("PASS scores") m:exit()
 end
end)
