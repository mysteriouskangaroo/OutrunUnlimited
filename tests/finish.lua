-- Enter the last road with seeded frame totals, checkpoint and countdown.
-- Leave the goal, tally, map and saved record to the game's own handlers.
local case=(...) or "finish"
local wide=case=="finish_wide" or case=="finish_wide_classic"
local classic=case=="finish_classic" or case=="finish_wide_classic"
local zero=case=="finish_zero"
local ticks=classic and 12720 or 39210
local lap=classic and 3878 or 2806
local due=wide and (classic and 1009 or 9999) or zero and 0 or classic and 399 or 391
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local cpu=m.devices[":maincpu"]
local period=m.screens[":screen"].frame_period
local function digits(a,n,base)
 local cs=math.floor(n*period*100)
 local text=string.format("%d%02d%02d",cs//6000,cs//100%60,cs%100)
 local seen=""
 if #text>5 then seen=tostring(r(a-2)-base) end
 for _,off in ipairs({0,4,6,10,12}) do seen=seen..tostring(r(a+off)-base) end
 assert(seen==text,string.format("time at %x expected %s got %s",a,text,seen))
 return seen
end
local function bcd(v) return tonumber(string.format("%x",v)) end
local function score(low)
 return mem:read_u8(0x607c8)*100000000+bcd(low or mem:read_u32(0x60884))
end
local paid,before,issued,added,batch=0
local f,shown,cleared,rank=0
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 50 or 210) end
 if f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==750 then
  assert(r(0x6080c)==12 and r(0x60600)==(classic and 0 or 1))
  -- Two live IRQs remain. Spread the same total across the native rows.
  w(0x6060c,ticks-2) w(0x6060e,ticks-lap)
  for i=0,3 do w(0x60b32+2*i,(ticks-lap)//4) end
  w(0x60b3a,lap-2+(ticks-lap)%4)
  if not classic then w(0x60606,14) end
  w(0x260002,4) w(0x260038,32) w(0x260006,0x79d)
  w(0x60860,wide and (classic and 0x100 or 0x999) or zero and 0 or 0x39)
  w(0x60864,wide and 28 or zero and 1 or classic and 28 or 4)
  if wide and not classic then mem:write_u32(0x60884,0x01000000) end
  -- Match the native award call to its completed BCD addition. Driving
  -- still adds points during the ending, so a raw score delta is ambiguous.
  issued=mem:install_write_tap(0x60880,0x60881,"bonus_issue",function(_,v)
   if cpu.state.CURPC.value==0x9a90 then
    batch=due-paid>=600 and 100 or 1
    assert(v==(batch==100 and 0x1000 or 0x10) and not before and r(0x60bda)==due-paid and due>paid)
    before=score()
   end
  end)
  added=mem:install_read_tap(0x60884,0x60885,"bonus_added",function(_,v)
   if before and cpu.state.CURPC.value==0x7368 then
    local after=score(v*65536+r(0x60886))
    assert(after==math.min(999999999,before+100000*batch),"incorrect award")
    paid=paid+batch before=nil
   end
  end)
 end
 if f>=750 and f<880 then w(0x260068,280) w(0x26079c,280) end
 local state=r(0x6080c)
 if state==14 then
  assert(r(0x6060c)==ticks and r(0x60610)==lap)
  assert(mem:read_u32(0x1100e4)==0x844c8441 and mem:read_u32(0x110162)==0x84528441)
  digits(0x1100ee,lap,0x8230)
  digits(0x11016e,ticks,0x8230)
  if not shown then
   shown=f
   assert(r(0x60bda)==due,"wrong initial bonus "..r(0x60bda))
   assert(r(0x11064a)==0x8c80+2*(due%10))
   if wide then
    assert(r(0x110642)==(classic and 0x8c82 or 0x8c92))
    assert(r(0x110644)==(classic and 0x8c80 or 0x8c92))
    assert(r(0x110646)==r(0x110644))
   end
   print("finish",case,"tenths",due,"lap",lap,"race",ticks)
  end
  if r(0x1103c6)==0x8446 then
   digits(0x1103da,lap,0x8230)
   assert(not cleared)
  elseif not cleared then
   cleared=f
   assert(f-shown>=240 and r(0x60bd6)==2,"early caption removal")
  end
  if f==shown+62 then
   if not classic then
    assert(mem:read_u8(0x60614)==15)
    assert(mem:read_u32(0x110cfa)==0x8be58bd0 and mem:read_u32(0x110d7a)==0x8fc18fd1)
   end
   m.video:snapshot()
  end
  if r(0x60bd6)==2 then
   assert(paid==due and not before,"paid "..paid.." expected "..due)
  end
  if wide and paid>0 and due-paid<900 and not cleared then
   assert(r(0x110642)==0x8420 and r(0x1106c2)==0x8420,"stale hundreds")
  end
  if (zero or wide) and cleared then
   if wide then
    local final=score()
    print("finish",case,"points",final)
    assert(paid==due and (classic and final>=100900000 and final<110000000 or
           not classic and final==999999999),"wide bonus")
    assert(cleared-shown<=1640,"late tally")
   end
   print("finish",case,"paid",paid,"caption frames",cleared-shown)
   print("PASS "..case) m:exit()
  end
 elseif state==20 then
  rank=rank or f
  if f==rank+150 then
   assert(issued and added and paid==due and cleared)
   assert(r(0x60476)==ticks,"record frame count")
   local badge=mem:read_u32(0x60478)
   assert(badge==(classic and 0xe5c8c1d1 or 15),"saved stage marks")
   local saved=digits(0x10e46a,ticks,0x8030)
   print("finish",case,"paid",paid,"caption frames",cleared-shown,"record",saved)
   m.video:snapshot()
   print("PASS "..case) m:exit()
  end
 end
end)
