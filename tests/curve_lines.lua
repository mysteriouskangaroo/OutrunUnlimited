local top=dofile("../speed.lua")
-- Compare the 68000's actual road increment to that of a normal bend.
-- Seed reads only at the curve calculation, leaving the stage script alone.
local classic=(...)==true
local case=classic and "curve_lines_classic" or "curve_lines"
local m=manager.machine
local cpu=m.devices[":maincpu"]
local mem=cpu.spaces.program
local port=m.ioport.ports[":SERVICE"]
local coin,start=port.fields["Coin 1"],port.fields["1 Player Start"]
local wheel=m.ioport.ports[":ADC.0"].fields["Paddle"]
local rows={}
for _,v in ipairs({100,278,classic and 293 or top}) do
 for _,radius in ipairs({45,61,100}) do
  for _,turn in ipairs({2,3}) do
   for _,line in ipairs({-180,-80,0,80,180}) do
    local offset=line*(turn==2 and -1 or 1)
    for _,width in ipairs({0,300,-300,770,-770}) do
     local x=width+(width<0 and -offset or offset)
     rows[#rows+1]={v=v,radius=radius,turn=turn,x=x,width=math.abs(width),line=line}
    end
   end
  end
 end
end
-- Read all fifteen course records after the game initializes the slot
-- table. $8c80 resolves a slot, $8f7c selects its curve stream and
-- $b95e loads a six-byte record. Include short and shallow bends and
-- the two shared fork entries. Keep the ordinary-road baseline first.
local count,radii,ties,shortest=0,{},0,65535
local function courseBends()
 local function stream(addr,fork)
  for n=1,128 do
   local pos=mem:read_u16(addr)
   if pos==65535 then return end
   local radius,turn=mem:read_u16(addr+2),mem:read_u16(addr+4)
   if turn==1 then
    assert(radius==0)
   else
    assert((turn==2 or turn==3) and radius>0)
    local limit=mem:read_u16(addr+6)
    assert(limit>pos and limit<65535)
    if not fork then
     count=count+1
     radii[radius]=true
     shortest=math.min(shortest,limit-pos)
    end
    for _,line in ipairs({-120,-40,-39,0,39,40,120}) do
     local offset=line*(turn==2 and -1 or 1)
     for _,w in ipairs(fork and {0,770,-770} or {0}) do
      rows[#rows+1]={v=278,radius=radius,turn=turn,line=line,
       x=w+(w<0 and -offset or offset),width=math.abs(w),course=not fork}
     end
    end
   end
   addr=addr+6
  end
  error("unterminated curve stream")
 end
 for row=0,4 do
  for branch=row,0,-1 do
   local key=mem:read_u8(0x260010+8*row+branch)
   local record=mem:read_u32(0xe528+key*4)
   stream(mem:read_u32(record+24),false)
  end
 end
 stream(mem:read_u32(0x1dfa4),true)
 local distinct=0
 for _ in pairs(radii) do distinct=distinct+1 end
 assert(count==154 and distinct==77 and shortest==19 and radii[39] and radii[316])
 print("bend",case,"sections",count,"radii",distinct,"shortest",shortest)
end
-- Check both sides of the tire boundary, including a road where a
-- single step into the shoulder (27 + 213) would earn another band.
local function edgeCases()
 for _,radius in ipairs({39,316}) do
  for _,turn in ipairs({2,3}) do
   for _,lane in ipairs({0,27,72,162,212,255,256,300,-770,770}) do
    local fork=math.abs(lane)==770
    local edge=212+(fork and 0 or lane)
    for _,line in ipairs({-edge-100,-edge,edge-40,edge-1,edge,edge+1,edge+27,edge+28,edge+48,edge+49,edge+190}) do
     local x=turn==2 and -line or line
     if fork then x=lane+(lane<0 and -x or x) end
     rows[#rows+1]={v=278,radius=radius,turn=turn,x=x,width=fork and 770 or 0,
      road=math.abs(lane),line=line,edge=edge}
    end
   end
  end
 end
end
local beforeEdge,atEdge
local f,i,taps,base=0,1,{},nil
local function read(addr,key,fn)
 taps[#taps+1]=mem:install_read_tap(addr,addr+1,"seed_"..key,function(a,v)
  if rows[i] then return fn(cpu.state.CURPC.value,rows[i]) end
 end)
end
emu.register_frame_done(function()
 f=f+1
 if f==180 then coin:set_value(1) elseif f==186 then coin:set_value(0) end
 if f==206 then wheel:set_value(classic and 40 or 210) elseif f==310 then wheel:set_value(128) end
 for _,t in ipairs({290,390}) do
  if f==t then start:set_value(1) elseif f==t+6 then start:set_value(0) end
 end
 if f==750 then
  courseBends()
  edgeCases()
  assert(mem:read_u16(0x60600)==(classic and 0 or 1))
  read(0x260068,"speed",function(p,q) if p==0x6af4 or p==0x3ed5e then return q.v end end)
  read(0x60b10,"radius",function(p,q) if p==0x6ae6 or p==0x6aee or p==0x3ed3c or p==0x3ed44 then return q.radius end end)
  read(0x60b12,"turn",function(p,q) if p==0x6ac0 or p==0x3dcfe then return q.turn end end)
  read(0x260050,"x",function(p,q) if p==0x3dcee then return q.x&65535 end end)
  read(0x260310,"fork",function(p,q) if p==0x3dcf4 or p==0x3ed82 or (p>=0x3eda2 and p<0x3ee00) then return q.width==0 and 0 or 5 end end)
  read(0x260314,"width",function(p,q) if p==0x3ecce or (p>=0x3eda2 and p<0x3ee00) then return q.road or q.width end end)
  taps[#taps+1]=mem:install_write_tap(0x26006c,0x26006d,"verify",function()
   if cpu.state.CURPC.value~=0x6afa or not rows[i] then return end
   local q=rows[i]
   local step=cpu.state.D0.value&0xffffffff
   local center=q.v*303
   local effective=math.min(q.line,q.edge or q.line)
   local native=q.v*((303*(q.radius+math.modf(effective/40)))//q.radius)
   local expected=native
   if native>center then expected=center+(native-center)*5//4 end
   assert(step==expected,string.format("step %d expected %d at %d",step,expected,i))
   if q.edge then
    if q.line==q.edge-40 then beforeEdge=step
    elseif q.line==q.edge then
     assert(step>beforeEdge)
     atEdge=step
    elseif q.line>q.edge then assert(step==atEdge,"extra progress off pavement") end
   else
    if q.width==0 then base=step end
    assert(step==base,"fork mismatch at "..i)
   end
   if q.course then
    if math.abs(q.line)<40 then assert(step==center)
    elseif q.line<0 then assert(step<center)
    elseif q.line==40 and step==center then
     assert(q.radius==316)
     ties=ties+1
    else assert(step>center) end
   end
   i=i+1
  end)
 end
 if f>=750 then
  mem:write_u16(0x260006,40)
  if i>#rows and #taps==7 then
   assert(ties==1 and #rows==2010)
   print("bend",case,"pavement checks",#rows-1570)
   print("bend",case,"inside ties at 40",ties)
   print("PASS "..case,#rows,"matched ordinary and fork steps")
   m:exit()
  end
 end
end)
