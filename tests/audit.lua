-- Isolated subroutine calls in a disposable MAME session. Seed the
-- main CPU registers and RAM, leaving the packaged program intact.
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local reg=cpu.state
local function call(address,workspace)
 reg.A6.value=workspace or 0x60840
 reg.SP.value=0x67efc
 mem:write_u32(0x67efc,0x1905a) -- wait in the service screen loop
 reg.CURPC.value=address
end
local values={300000001,200000003,987654320,100000000,999999999,999999999,999999999,999999999}
local function seed(v)
 mem:write_u8(0x607c8,v//100000000)
 mem:write_u32(0x60884,tonumber(tostring(v%100000000),16))
end
local function check(a,v)
 local s=""
 for i=-1,7 do s=s..string.char(mem:read_u16(a+i*2)&255) end
 print("result",string.format("%x",a),s,v)
 assert(s==string.format("%9d",v),s)
end
local frame,total=0,0
emu.register_frame_done(function()
 frame=frame+1
 if frame==130 then call(0x1937c) end
 local n=frame-132
 if n>=1 and n<=#values then
  seed(values[n])
  total=total+values[n]
  mem:write_u16(0x60808,1)
  call(0x7e90)
 elseif n==#values+1 then
  assert(mem:read_u16(0x6780e)==#values,"games")
  assert(mem:read_u32(0x67830)*0x100000000+mem:read_u32(0x67834)==total,"total")
  call(0x1910a)
 elseif n==#values+3 then
  check(0x110564,999999999)
  check(0x110664,100000000)
  check(0x110464,total//#values)
  seed(100000001)
  call(0xd4ba)
 elseif n==#values+5 then
  check(0x110bdc,100000001)
  call(0x840a)
 elseif n==#values+7 then
  assert(mem:read_u16(0x607c8)==0 and mem:read_u32(0x60884)==0,"reset")
  seed(99999990)
  mem:write_u32(0x60880,0x10)
  call(0x7340)
 elseif n==#values+8 then
  assert(mem:read_u8(0x607c8)==1 and mem:read_u32(0x60884)==0,"exact carry")
  -- First 19 rows all outrank a superficially higher lower word.
  for i=0,19 do
   mem:write_u32(0x6046e+i*14,0)
   mem:write_u8(0x60475+i*14,i==19 and 0x21 or 0x22)
  end
  seed(99999999)
  call(0xd318,0x60400)
 elseif n==#values+9 then
  assert(mem:read_u8(0x60416)==20,"table full")
  seed(100000000)
  call(0xd318,0x60400)
 elseif n==#values+10 then
  assert(mem:read_u8(0x60416)==19,"last place tie")
  seed(200000000)
  call(0xd318,0x60400)
 elseif n==#values+11 then
  assert(mem:read_u8(0x60416)==0,"first place tie")
  print("PASS audit") m:exit()
 end
end)
