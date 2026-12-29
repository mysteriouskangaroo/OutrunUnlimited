-- Enter the first road normally, hold the player on the right, and
-- observe the actual scenery stream without writing to the objects.
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local function r(a) return mem:read_u16(a) end
local function w(a,v) mem:write_u16(a,v&65535) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local f,shown=0,0
local seen,boards,n={{},{}},{},{0,0}
local tap
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460 then gas:set_value(255) end
 if f==710 then
  gear:set_value(1)
  tap=mem:install_read_tap(0x61800,0x637ff,"nohits",function()
   if cpu.state.CURPC.value==0x50de then return 0 end
  end)
 end
 if f<710 then return end
 local pos=r(0x260006)
 local group=pos<0x454 and 1 or 2
 local offset=group==1 and math.min(194,math.max(0,(pos-748)*8)) or 182
 w(0x260050,-r(0x260314)-(pos<0x510 and offset or 0))
 if pos<0x2d5 then return end
 for a=0x61800,0x637c0,64 do
  local active=mem:read_u8(a)>=128
  assert(not active or mem:read_u32(a+24)~=0x10596,"remaining blue sign")
  if active and mem:read_u8(a+10)==0x6c then
   assert(r(a+42)==0x18 and mem:read_u32(a+24)==0x3f840)
   assert(r(a+34)==368 and mem:read_u32(0x12142)==0xffa00060)
   if not boards[a] then
    n[group]=n[group]+1
    assert(pos<0x2f6 or (pos>=0x454 and pos<0x4f4),"unexpected arcade group")
    -- The last record can be cut off by the next event at $4F4.
    -- This line reaches it just in time. Require seven distinct arrivals.
    if group==2 then
     assert(not boards.last or pos>boards.last,"duplicate board")
     boards.last=pos
    end
    print("board",f,pos,r(a+36),r(a+12),a)
    boards[a]=true
   end
   if r(a+36)>175 and f%2==0 and shown<group*15 then
    print("capture",shown,f,pos,r(a+36),mem:read_i16(a+12))
    m.video:snapshot()
    shown=shown+1
   end
  else
   boards[a]=nil  -- the allocator reuses slots between signs
  end
 end
 local pal=mem:read_u8(0x6146c)
 if n[group]>0 and pal>0 then
  for j=0x63800,0x63ff0,16 do
   if r(j)>=0x8000 then break end
   if r(j+10)%256==pal and r(j)<0x4000 then
    local bank=(r(j)>>9)&7
    local addr=r(j+2)
    for level,off in ipairs({0x7b10,0xf9d2,0xfb12,0xfb62,0xfb80}) do
     local pitch=({15,8,4,3,2})[level]
     if bank==(level==1 and 1 or 0) and addr>=off and addr<off+pitch then
      if not seen[group][level] then print("zoom",group,level,f,pal) end
      seen[group][level]=true
      for i=1,14 do assert(r(0x121000+32*pal+i*2)==r(0x15c58+i*2),"palette") end
     end
    end
   end
  end
 end
 if pos>0x789 then
  print("result",n[1],n[2],shown)
  assert(shown>15 and n[1]==3 and n[2]==7,"missing Free Play sign")
  for group=1,2 do
   for i=1,5 do assert(seen[group][i],"missing zoom "..i.." in group "..group) end
  end
  print("PASS freeplay - 3 early and 7 later signs, all sizes, palette and collision bounds") m:exit()
 end
end)
