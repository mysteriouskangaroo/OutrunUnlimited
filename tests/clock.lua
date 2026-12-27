-- Exercise the two real checkpoint objects. Seed road position before
-- each fork, then let the CPUs scroll the whole split and gate normally.
local classic=(...)=="clock_classic"
local m=manager.machine
local mem=m.devices[":maincpu"].spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local function r(a) return mem:read_u16(a) end
local function w(a,x) mem:write_u16(a,x) end
local period=m.screens[":screen"].frame_period
local function check(a,ticks)
 local cs=math.floor(ticks*period*100)
 local digits=string.format("%d%02d%02d",cs//6000,cs//100%60,cs%100)
 local seen=""
 for _,offset in ipairs({0,4,6,10,12}) do
  seen=seen..tostring(r(a+offset)-0x8230)
 end
 assert(digits==seen,string.format("%x after %d frames expected %s saw %s",a,ticks,digits,seen))
 assert(r(a+2)==0x835e and r(a+8)==0x835f)
 return digits
end

local f,go,tap=0
local gates,stamp,last,shown=0,0,0,0
local delay=classic and 3500 or 0
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 60 or 210) end
 if f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==460+delay then gas:set_value(220) end
 if r(0x6080c)~=12 then return end
 if not go then
  go=f
  assert(r(0x60600)==(classic and 0 or 1))
  tap=mem:install_write_tap(0x60b62,0x60b63,"checkpoint",function(_,v)
   if v==0xffff then
    -- The game posts this flag after IRQ4 and before frame_done.
    local now=f+1-go
    gates=gates+1
    last=now-stamp
    stamp=now
   end
  end)
 end
 local elapsed=f-go
 if elapsed==154+delay or elapsed==1104+delay then w(0x260006,0x79d) end
 if elapsed>=154+delay then
  local width=r(0x260314)
  w(0x260050,r(0x260310)==0 and -width or width)
  w(0x260068,280) w(0x26079c,280) w(0x60b58,0)
 end
 check(0x11016e,elapsed)
 if elapsed>stamp then
  local time=check(0x1100ee,elapsed-stamp)
  if elapsed==3603 or elapsed==3604 then print("clock","minute",elapsed,time) end
 end
 if gates>shown and elapsed-stamp>=6 then
  local digits=check(0x110554,last)
  if not classic then
   assert(mem:read_u8(0x60614)==gates)
   assert(r(0x110d7a)==(gates==1 and 0x8bc1 or 0x8bc2),"live stage icon")
  end
  assert(r(0x260002)==(classic and gates or 1))
  print("clock","gate",gates,"frames",last,"digits",digits,"row",r(0x260002))
  shown=gates
  m.video:snapshot()
 end
 if shown==2 and elapsed-stamp==68 then
  check(0x110554,last)
  assert(tap and stamp>last)
  print(classic and "PASS clock_classic" or "PASS clock")
  m:exit()
 end
end)
