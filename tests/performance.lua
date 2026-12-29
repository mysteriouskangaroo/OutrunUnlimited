-- Stock-clock tests. All deadlines are emulated, independent of host speed.
local mode,scenario,top,driveRatio=...
local unlimited=mode=="unlimited"
local limit=unlimited and top or 293
local m=manager.machine
local cpu,sub,z=m.devices[":maincpu"],m.devices[":subcpu"],m.devices[":soundcpu"]
local mem,sm=cpu.spaces.program,sub.spaces.program
local function r(a) return mem:read_u16(a) end
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local gas=m.ioport.ports[":ADC.1"].fields["P1 Pedal 1"]
local gear=port.fields["Gear Shift"]
local brake=m.ioport.ports[":ADC.2"].fields["P1 Pedal 2"]
local function w(a,v) mem:write_u16(a,v) end
local function b(a) return mem:read_u8(a) end
local f,go=0
local function press(field,t)
 if f==t then field:set_value(1) elseif f==t+6 then field:set_value(0) end
end
local function boot()
 f=f+1
 press(coin,180)
 if mode=="unlimited" then
  if f==206 then wheel:set_value(210) elseif f==310 then wheel:set_value(128) end
 end
 press(start,290)
 if mode~="original" then press(start,390) end
 if not go and r(0x6080c)==12 then go=f end
end

local taps={}
local function watch(space,op,a,last,fn)
 taps[#taps+1]=space[op](space,a,last,"perf"..#taps,fn)
end
local function write(space,a,fn) watch(space,"install_write_tap",a,a+1,fn) end
local function read(space,a,fn) watch(space,"install_read_tap",a,a+1,fn) end
local screen=m.screens[":screen"]
local period=screen.frame_period*1e6
local function now() return emu.time()*1e6 end
local function pc(c) return c.state.CURPC.value end
local function stage() return 1+r(unlimited and 0x60606 or 0x260002) end
local function scene()
 if r(0x60b58)~=0 then return "crash" end
 if r(0x260310)~=0 then return "fork" end
 if scenario=="drive" then return "traffic" end
 return "stage"..stage()
end
local times,events,prev={}, {}, {}
local function count(k,by) events[k]=(events[k] or 0)+(by or 1) end
local function peak(k,v) events[k]=math.max(events[k] or 0,v) end
local function sample(k,us)
 local row=times[k]
 if not row then row={n=0,sum=0,worst=0} times[k]=row end
 row.n=row.n+1 row.sum=row.sum+us
 if us>row.worst then row.worst=us row.frame=f-go end
end
local function cadence(key)
 count(key)
 if prev[key] then
  local gap=f-prev[key]
  if gap~=2 then count(key.."_irregular") end
  peak(key.."_gap",gap)
 end
 prev[key]=f
end
local started,irq,edge={},{},{}
local function begin(k)
 cadence(k)
 if started[k] then count("unfinished") end
 started[k]=now()
end
local function done(k)
 if not started[k] then return end
 local us=now()-started[k]
 sample(k,us)
 sample(k.."_"..scene(),us)
 if us>=2*period then count(k.."_over_budget") end
 started[k]=nil
end
local pending,queued,sent,tx,rx=nil,{},nil,0,0
local swaps,firstMain,firstSub=0
local function observe()
 firstMain=r(0x60ba4) firstSub=r(0x26004a)
 write(mem,0x60800,function(_,v)
  if pc(cpu)==0x7df4 then begin("main")
  elseif pc(cpu)==0x7cbe then
   count("vblank") irq.main=now()
   if v==0xffff then edge.main=f end
  end
 end)
 write(mem,0x60806,function(_,v) if v==0 and pc(cpu)==0x7bfc then done("main") end end)
 read(mem,0x140010,function()
  if pc(cpu)==0x7d78 and irq.main then sample("irq4_window",now()-irq.main) irq.main=nil end
 end)
 write(sm,0x63800,function(_,v)
  if pc(sub)==0x1196 then begin("sub")
  elseif pc(sub)==0x1090 then
   count("sub_irq")
   if v==0xffff then edge.sub=f end
  end
 end)
 read(sm,0x6054a,function() if pc(sub)==0x107a then done("sub") end end)
 write(mem,0x260116,function()
  if pc(cpu)==0x7986 then
   cadence("publish")
   if pending then count("overwrite") end
   pending=now()
   peak("sprites",r(0x260058))
  end
 end)
 write(mem,0x140070,function()
  if pc(cpu)==0x7ce8 then
   cadence("swap")
   swaps=swaps+1
   if pending then sample("publish_to_swap",now()-pending) pending=nil
   elseif swaps>1 then count("orphan") end
  end
 end)
 read(sm,0x90000,function() if pc(sub)==0x1074 then cadence("road") end end)
 if scenario=="tour" then
  write(mem,0x26006c,function()
   if pc(cpu)==0x6afa then
    local speed=r(0x260068)
    peak("speed_"..stage(),speed)
    if speed==limit and r(0x260310)==0 then count("cap_"..stage()) end
   end
  end)
 end
 -- Track the producer and the actual command slot read. Parameter
 -- bytes use the same latch but bypass the 32-entry command FIFO.
 watch(mem,"install_write_tap",0x60920,0x6093f,function(a,v,mask)
  local slot=a+(mask==255 and 1 or 0)
  if queued[slot] then count("fifo_overwrite") end
  queued[slot]={time=now(),value=mask==255 and v&255 or v>>8}
  count("queued")
 end)
 write(mem,0xffff06,function(_,v)
  local p=pc(cpu)
  if p==0x567c then
   local slot=0x60920+r(0x6090e)
   local q=queued[slot]
   if q then
    if q.value~=(v&255) then count("fifo_mismatch") end
    sample("command_wait",now()-q.time)
    queued[slot]=nil
   end
   count("commands")
  end
  if sent then count("lost") end
  if prev.byte then sample("audio_gap",now()-prev.byte) end
  prev.byte=now()
  sent=v&255 tx=tx+1
 end)
 watch(z.spaces.io,"install_read_tap",0x40,0x7f,function(_,v)
  if sent~=v then count("wrong_byte") end
  if sent then sample("delivery",now()-prev.byte) end
  sent=nil rx=rx+1
 end)
end
local function report()
 count("frames",f-go)
 count("main_late",(r(0x60ba4)-firstMain)&0xffff)
 count("sub_late",(r(0x26004a)-firstSub)&0xffff)
 count("sent",tx) count("received",rx)
 for _ in pairs(queued) do count("undelivered") end
 print("period",string.format("%.4f",period))
 for k,row in pairs(times) do
  print("time",k,row.n,string.format("%.2f",row.sum/row.n),string.format("%.2f",row.worst),row.frame or 0)
 end
 for k,v in pairs(events) do print("event",k,v) end
 print("complete",mode,scenario,#taps)
 m:exit()
end
-- Edges on both halves of the 30 Hz update. Sample after video frames,
-- with frame 1 the first frame completed after setting the input.
local edges={[30]="gas",[181]="gas",[82]="right",[203]="right",
 [111]="left",[232]="left",[152]="brake",[263]="brake",[276]="shift",[331]="shift"}
local input
local function tune(t)
 if t==30 or t==181 then gas:set_value(255) elseif t==140 then gas:set_value(0) end
 if t==82 or t==203 then wheel:set_value(210) elseif t==111 or t==232 then wheel:set_value(40)
 elseif t==97 or t==126 or t==218 or t==247 then wheel:set_value(128) end
 if t==152 or t==263 then brake:set_value(255) elseif t==164 or t==275 then brake:set_value(0) end
 if t==276 or t==331 then gear:set_value(1) elseif t==282 or t==337 then gear:set_value(0) end
end

local function inputs(t)
 if input then
  local key=input.key
  local steer=mem:read_i16(0x2600ce)
  local dx=mem:read_i16(0x260050)+r(0x260314)
  local control,action
  if key=="right" or key=="left" then
   local dir=key=="right" and 1 or -1
   control=dir*steer>0
   action=dir*dx<0
  elseif key=="gas" then
   control=r(0x2600d0)>0
   action=mem:read_i32(0x260790)>0
  elseif key=="brake" then
   control=r(0x2600d2)>0
   action=mem:read_i32(0x260778)<0
  else
   control=r(0x26078c)~=input.gear
   action=r(0x26078e)>0
  end
  local dt=t-input.t
  if control and not input.read then input.read=dt end
  if input.read and action and not input.effect then
   input.effect=dt input.swaps=swaps
  end
  if input.effect and swaps>input.swaps then
   print("input",key,input.t,input.read,input.effect,dt)
   input=nil
  elseif dt>13 then count("dropped") print("drop",key,input.t,input.read,input.effect) input=nil end
 end
 if edges[t] then input={key=edges[t],t=t,gear=r(0x26078c)} end
 tune(t)
end
local crashed,recovered=false,false
local function drive(t)
 if t<350 then
  inputs(t)
  w(0x260006,140)
  w(0x260050,-r(0x260314))
  local active=0
  for i=r(0xf20a),r(0xf20a)+r(0xf20c)-1 do
   local a=0x61800+64*i
   if b(a)>=128 and mem:read_u32(a+2)==0x4daa then active=active+1 end
  end
  peak("cars",active)
  if active>=5 then count("busy") end
 elseif not crashed then
  -- Put the car on the shoulder. The roadside objects and game code
  -- must trigger the crash and complete the entire recovery themselves.
  if r(0x60b58)>0 then crashed=true count("crashes")
  else
   w(0x260068,293) w(0x26079c,293)
   w(0x260050,-r(0x260314)-420)
  end
 else
  if r(0x60b58)==0 then
   w(0x260050,-r(0x260314))
   if r(0x260768)~=0 and r(0x260068)>30 then
    if not recovered then recovered=t count("recovered") end
    if t-recovered>=45 then report() end
   end
  end
 end
 if t==2200 then count("timeout") report() end
end

local last,age=-1,0
local function tour(t)
 if r(0x6080c)==13 then
  if not events.finish then count("finish") end
  if next(queued)==nil or events.drain==30 then report() else count("drain") end
  return
 end
 local n,s=stage(),r(0x260310)
 if n~=last then
  print("stage",n,r(0x260038),t)
  age=0 last=n
 end
 age=age+1
 -- Jump to the split after sampling the beginning of each stage.
 -- Use seeded position, engine, timer and crash state only in this tour.
 -- The two CPUs handle every fork and gate.
 local width=r(0x260314)
 -- If traffic interrupts the speed sample, retain the busy frames
 -- and wait up to four additional seconds for the same ten updates.
 -- A shortfall at the timeout still fails in test_performance.py.
 local waiting=age>=210 and (events["cap_"..n] or 0)<10 and age<450
 if waiting and s==0 then
  -- The tour keeps placing the car in the same lane. Repeated hits
  -- can hold the skid and pending spin even after crash reset below.
  -- Only in the extra sampling window, restore these two controls
  -- along with the seeded engine. The drive test runs real recovery.
  count("retry_frames_"..n)
  w(0x60b18,0) w(0x60bde,0)
 end
 if s==0 and age>=210 and not waiting then w(0x260006,0x79d) end
 local left=n%2==1
 w(0x260050,s==0 and -width or (s>=8 or left) and width or -width)
 w(0x260068,limit) w(0x26079c,limit)
 if s==0 and (age<=160 or waiting) then
  w(0x260786,31) w(0x260780,unlimited and driveRatio or 0x66c)
  mem:write_u32(0x260782,(unlimited and 241 or 252)*65536)
 end
 w(0x60b58,0) w(0x60860,0x60)
 if t==0 then gas:set_value(255) gear:set_value(1) end
end
emu.register_frame_done(function()
 boot()
 if not go then return end
 if f==go then
  if mode~="original" then assert(r(0x60600)==(unlimited and 1 or 0),"mode") end
  observe()
  if scenario=="tour" then tour(0) end
  return
 end
 if r(0x6080c)~=12 and not (scenario=="tour" and r(0x6080c)==13) then
  print("unexpected",f,r(0x6080c)) m:exit() return
 end
 -- Each VBlank must release exactly one of the two alternating tasks.
 if (edge.main==f-1)==(edge.sub==f-1) then count("phase_error") end
 local slots=tx-(prev.tx or 0)
 if slots~=3 then
  print("gap",f-go,stage(),scene(),slots)
  if slots>3 then count("extra_slots") else count("missed_slots",3-slots) end
 end
 prev.tx=tx
 if tx~=rx then count("outstanding_byte") end
 peak("queue",b(0x6090b))
 if scenario=="drive" then drive(f-go) else tour(f-go) end
end)
