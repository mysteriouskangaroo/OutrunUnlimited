-- Check a partial result through the game-over path, then seed the
-- displayed rows to inspect all counts and seven maximal overlay lists.
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local f,state,age=0,-1,0
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(210) end
 if f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 -- Inserting the partial result pushes these finishes to rows 2-7.
 -- Different row animation phases used to give the leading 1 route colors.
 if f==745 then
  for j=0,5 do w(0x60476+14*j,({36032,36033,55226,55226,55226,55226})[j+1]) end
 end
 if f==750 then
  mem:write_u32(0x60884,0x91234567)
  w(0x60606,6) mem:write_u8(0x60614,5)
  w(0x60860,0) w(0x60864,1) w(0x260006,1200)
 end
 if r(0x6080c)~=20 or r(0x60424)~=0x700 then return end
 age=age+1
 if age==12 then
  for row=1,6 do
   local a=0x110468+256*row
   local time=row==1 and " 95998" or row==2 and "100000" or "151959"
   for i,off in ipairs({0,2,6,8,12,14}) do
    assert(r(a+off)==0x8400+time:byte(i),string.format("row %d tile %04x",row,r(a+off)))
   end
  end
  print("clock","visible records","9:59.98","10:00.00","15:19.59")
 end
 if age==12 then assert(mem:read_u32(0x60478)==5) assert(mem:read_u32(0x11035c)==0x82538254) m.video:snapshot() end
 if age==20 or age==40 or age==60 or age==80 then
  for i=0,6 do
   local n=age==80 and 10 or ((age//20-1)*7+i)%16
   mem:write_u32(0x60478+i*14,n)
  end
 end
 if age==34 or age==54 or age==74 or age==94 then
  m.video:snapshot()
  local data=m.screens[":screen"]:pixels()
  local errors=0
  for row=0,6 do
   local count=mem:read_u32(0x60478+row*14)
   local index=0
   for col=0,4 do
    for j=0,col do
     index=index+1
     local y=66+row*16-col+2*j
     for x=184+3*col,186+3*col do
      local v=string.unpack("<I4",data,4*(y*320+x)+1)&0xffffff
      if v~=(index<=count and 0xf70000 or 0) then errors=errors+1 end

     end
    end
   end
  end
  assert(errors==0,"stage pixel mismatches "..errors)
 end
 if age==100 then print("PASS badges") m:exit() end
end)
