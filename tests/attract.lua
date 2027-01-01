-- Distinguish both tables with test scores. A full run waits for the second
-- cycle. The shorter case interrupts the first Classic page.
local early=(...)==true
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local f,old,age,page=0,-1,0,0
local credited,title=nil,false
local records={}
local changes,previous=0
local function r(a) return mem:read_u16(a) end
local function tabledata(a)
 local bytes={}
 for i=0,279 do bytes[i+1]=string.char(mem:read_u8(a+i)) end
 return table.concat(bytes)
end
local function checkScores(mode)
 assert(r(0x60600)==mode)
 assert(tabledata(0x6046e)==records[mode] and tabledata(0x60620)==records[1-mode])
end
emu.register_frame_done(function()
 f=f+1
 if f==120 then
  mem:write_u32(0x6046e,0x91234567)
  mem:write_u32(0x60620,0x00000001)
  mem:write_u8(0x60627,0x23)
  mem:write_u32(0x6062a,10)
  records[0]=tabledata(0x6046e)
  records[1]=tabledata(0x60620)
 end
 local state,mode=r(0x6080c),r(0x60600)
 -- The demo wheel oscillates between -62 and -69 after the first
 -- bend. Check the real car slot without writing steering or position.
 if f>=629 and f<=716 then
  local car=0x61800+64*92
  local steer=mem:read_i16(0x2600ce)
  assert(state==1 and (steer==-62 or steer==-69))
  if previous and steer~=previous then changes=changes+1 end
  previous=steer
  assert(mem:read_u32(car+24)==0xf240 and mem:read_i16(car+12)==-1 and r(car+14)==221,"demo wobble")
  if f==716 then
   assert(changes==44)
   print("attract","Ferrari steady through steering changes",changes)
  end
 end
 local now=state*2+mode
 if now~=old then
  if not credited and (old==6 or old==7) then
   assert(age>=360 and age<=380,"score timer")
   if old==6 then assert(now==7) else assert(state==4) end
  end
  if state==5 then assert(page==2) title=true end
  if state==3 then
   page=page+1
   assert(mode==(page-1)%2 and (page<=2 or title))
   print("attract",page,mode,f)
  end
  old=now age=0
 end
 age=age+1
 if state==5 and age==90 then
  local word="UNLIMITED"
  for j=1,#word do assert(r(0x1107d8+j*2)==0x8e00+word:byte(j)) end
  m.video:snapshot()
 end
 if state==1 and title and age==60 then
  for j=1,9 do assert(r(0x1107d8+j*2)==0x20) end
 end
 if state==3 and age==220 then
  checkScores(mode)
  if mode==0 then assert(r(0x1101ca)==0x8aa4) else assert(r(0x1101c8)==0x8ac8) end
  if mode==1 then
   assert(r(0x11035c)==0x8253 and r(0x11045e)==0x0fc1)
   local data=m.screens[":screen"]:pixels()
   for x=193,195 do
    assert((string.unpack("<I4",data,4*(69*320+x)+1)&0xffffff)==0xf70000)
   end
  else assert(r(0x11035c)==0x8252) end
  local digits=mode==0 and "91234567" or "300000001"
  for i=1,#digits do
   assert(r(0x10e43c+i*2)==0x8100+digits:byte(i))
   assert(r(0x11043c+i*2)&255==digits:byte(i))
  end
  m.video:snapshot()
  if early or page==4 then coin:set_value(1) credited=f end
 end
 if credited then
  local elapsed=f-credited
  if elapsed==6 then coin:set_value(0) end
  if elapsed==45 then
   assert(state==6 and r(0x60602)==1 and r(0x60604)==0)
   checkScores(early and 0 or 1)
   m.video:snapshot()
   wheel:set_value(early and 210 or 50)
  end
  if elapsed==80 then start:set_value(1) elseif elapsed==86 then start:set_value(0) end
  if elapsed==120 then
   assert(state==7)
   checkScores(early and 1 or 0)
   print(early and "PASS attract_classic" or "PASS attract")
   m:exit()
  end
 end
end)
