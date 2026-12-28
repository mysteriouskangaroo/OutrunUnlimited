"""Source-only CPU builds and isolated local package validation. Run from project root."""
import re, argparse, hashlib, json, shutil, struct, subprocess, sys, tempfile
from pathlib import Path
sys.path.insert(0,'build/vendor')
cfg=json.loads(Path('project.json').read_text())
def require(ok, why):
    if not ok: raise ValueError(why)
def digest(data):
    return hashlib.sha256(data).hexdigest()
def lane_check(data):
    # $18450 advances A0 by two for each byte. Two byte rotates, then LSR.
    value=0
    for a,b in zip(data[::2],data[1::2]):
        value ^= a | b<<8
        value = (value>>1) ^ (0x8810 if value&1 else 0)
    return value
def checks(main,sub):
    return [lane_check(cpu[base+odd:end:2]) for cpu,base,end in
            [(main,0x1000,0x20000),(main,0x20000,0x40000),
             (sub,0,0x20000),(sub,0x20000,0x40000)] for odd in (1,0)]
def assemble(src,out,cpu):
    target=out/(cpu+'.bin')
    subprocess.run([cfg['assembler'],'-quiet','-m68000','-Fbin','-no-opt','-I'+str(src),
                    '-I'+str(out),'-L',out/(cpu+'.lst'),'-o',target,src/(cpu+'.asm')],check=True)
    data=target.read_bytes()
    require(len(data)==0x40000,cpu+' capacity')
    require(struct.unpack('>II',data[:8])==((0x68000,0x7b1e) if cpu=='main' else (0x64000,0x1000)),cpu+' reset')
    require(data[48:96]==bytes([255])*48,'reserved vectors')
    for pc in struct.unpack('>34I',data[8:48]+data[96:192]):
        require(pc%2==0 and 0x400<=pc<0x40000,cpu+' vector '+hex(pc))
    return data
def assemble_replay(src, out):
    target = out / 'replay.bin'
    subprocess.run([cfg['assembler'], '-quiet', '-m68000', '-Fbin', '-o', target,
                    src / 'replay.asm'], check=True)
    code = target.read_bytes()
    require(len(code) == 24, 'sound overlay length')
    for i, entry in enumerate((0x78c, 0x7a1, 0x7c3)):
        require(code[i*6:i*6+6] == struct.pack('<BHBH', 0xcd, 0x561, 0xc3, entry),
                'Z80 replay entry')
        require(struct.unpack_from('<H', code, 18+2*i)[0] == 0x4b+6*i, 'Z80 replay pointer')
    return code


def replay_driver(stock, code):
    require(len(stock) == 32768 and stock[0x48:0x4b] == bytes.fromhex('c33900')
            and stock[0x4b:0x66] == bytes(27)
            and stock[0xc11:0xc17] == bytes.fromhex('6009')*3, 'sound driver layout')
    for addr in (0x78c, 0x7a1, 0x7c3):
        require(stock[addr-11:addr] == bytes.fromhex('cd61053a08f8cbc73208f8'),
                'unexpected startup handler')
    result = bytearray(stock)
    result[0x4b:0x5d] = code[:18]
    result[0xc11:0xc17] = code[18:]
    require(len(result) == len(stock) and result[0xc17:] == stock[0xc17:], 'sound size or data')
    return bytes(result)


def package(out,chips,overlay):
    import py7zr
    with tempfile.TemporaryDirectory(dir=out) as folder:
        t=Path(folder)
        def contents(path,where):
            with py7zr.SevenZipFile(path) as archive:
                members=archive.getnames()
                require(len(set(members))==len(members),'duplicate member')
                archive.extractall(where)
            return {n:None if (where/n).is_dir() else (where/n).read_bytes() for n in members}
        original=contents(cfg['template'],t/'in')
        if overlay is not None:
            name = 'epr-10187.88'
            driver = replay_driver(original[name], overlay)
            (out / name).write_bytes(driver)
            chips = {**chips, name: driver}
        require(chips.keys()<=original.keys(),'parent chips missing')
        for name,data in chips.items():
            (t/'in'/name).write_bytes(data)
        with py7zr.SevenZipFile(t/'outrun.7z','w') as archive:
            for name in sorted(original): archive.write(t/'in'/name,name)
        require(contents(t/'outrun.7z',t/'test')==original|chips,'archive mismatch')
        (t/'outrun.7z').replace(out/'outrun.7z')
def run_mame(out,script='smoke',seconds=25):
    work=out/script
    if script=='classic':
        work.mkdir(exist_ok=True)
        (work/'classic.flag').touch()
        script='route'
    work.mkdir(exist_ok=True)
    log=work/'log.txt'
    with tempfile.TemporaryDirectory(dir=work) as cfgdir, log.open('w') as f:
        result=subprocess.run([cfg['mame'],'outrun','-noreadconfig','-rompath',out.resolve(),
            '-cfg_directory',Path(cfgdir).resolve(),'-window','-video','none','-sound','none','-nothrottle','-skip_gameinfo',
            '-seconds_to_run',str(seconds),'-autoboot_delay','0','-autoboot_script',
            Path('tests',script+'.lua').resolve(),'-pluginspath',Path(cfg['mame']).parent/'plugins'],
            cwd=work,stdout=f,stderr=subprocess.STDOUT,timeout=max(120,seconds*6))
    text=log.read_text(errors='replace')
    print(text[-250:] if "PASS " in text else text[-900:])
    require(not result.returncode and 'PASS '+script in text and 'LUA ERROR' not in text,log)
def build(tree,local):
    root=Path('src')/tree
    src,out=root/'asm',root/'build'
    out.mkdir(exist_ok=True)
    report=out/'verification.json'
    report.write_text('{"status":"incomplete"}')
    archive=out/'outrun.7z'
    if local: archive.unlink(missing_ok=True)
    baseline=json.loads((src/'baseline.json').read_text())
    for file in src.glob('*.asm'):
        lines=file.read_text().splitlines()
        require(sum(bool(re.match(r'^\s*org\b',line,re.I)) for line in lines)==int(file.stem in ('main','sub')),file)
        require(not any(re.match(r'^\s*(?:incbin|rorg|section|phase|offset)\b',line,re.I) for line in lines),file)
    sub=assemble(src,out,'sub')
    require(digest(sub)==baseline['sub'],'unexpected sub CPU change')
    variation=tree!='originals'
    if variation: (out/'checks.inc').write_text('    dcb.w 8,0\n')
    main=assemble(src,out,'main')
    sums=checks(main,sub)
    if variation:
        (out/'checks.inc').write_text('    dc.w '+','.join('$%04x'%v for v in sums)+'\n')
        main=assemble(src,out,'main')
        reference=Path('src/originals/asm/main.asm').read_text()
        original=bytes(int(x,16) for x in re.findall(r'\$([a-f0-9]{2})(?=,| ;)',reference))
        require(digest(original)==baseline['main'],'canonical source mismatch')
        spans=[(0xf80,16),(0x344e,8),(0x4812,8),(0x4b58,6),(0x4e54,8),(0x4e80,8),
               (0x637a,6),(0x6388,10),(0x63a0,18),(0x6448,16),(0x6936,16),
               (0x6acc,6),(0x6ce8,6),(0x6d06,6),(0x6d14,6),(0x7398,6),(0x7948,6),(0x7980,6),(0x7b76,10),
               (0x8174,6),(0x817e,6),(0x8718,12),(0x8848,44),(0x8884,20),(0x89c2,20),
               (0x8ff6,6),(0x903a,6),(0x97e4,6),(0x9a2c,8),(0x9a64,6),(0x9ab8,10),
               (0xb20e,8),(0xb21c,6),(0xb266,8),(0xb2ca,6),(0xb304,6),(0xb31e,6),
               (0xb342,8),(0xb3a6,22),(0xb420,6),(0xb4a8,20),(0xb586,10),(0xb700,8),(0xb8a6,10),(0xbc3e,4),(0xbc4c,4),
               (0xc280,6),(0xcfd5,1),(0xd010,6),
               (0xd0d8,6),(0xd12c,40),(0xd2f4,6),(0xd9c6,8),(0xda5e,8),(0xda8e,8),
               (0xdb40,6),(0xdb8e,6),(0xdc3e,6),(0x3d800,0x2800)]
        cursor=0
        for start,size in spans:
            require(start>=cursor and main[cursor:start]==original[cursor:start],hex(start))
            cursor=start+size
            if 0xf80<start<0x3d800:
                if start == 0xcfd5:
                    require(original[start] == 0x1f and main[start] == 0x20, 'record palette')
                    continue
                if start in (0x7398,0xbc3e,0xbc4c):
                    # Keep the existing instruction and blit records. Only the
                    # text destination moves one cell left on each row.
                    field=cursor-4
                    expected={0x7398:0x11014e,0xbc3e:0x1100c4,0xbc4c:0x110144}[start]
                    require(main[start:field]==original[start:field] and
                            struct.unpack_from('>I',main,field)[0]==expected,'score position')
                    continue
                op,target=struct.unpack_from('>HI',main,start)
                if start in (0x6ce8,0x6d06,0x6d14):
                    require(op==0x41f9,'counter LEA')
                    if start==0x6ce8:
                        require(target==0x110d40,'counter number')
                    else:
                        label=b'COWREDIT'+(b' ' if start==0x6d06 else b'S')
                        require(main[target:target+17]==struct.pack('>IHH',0x110d34,8,0x8600)+label,'credit record')
                    continue
                require(op in (0x4eb9,0x4ef9) and target%2==0 and 0x3d800<=target<0x40000,hex(start))
                require(main[start+6:cursor]==bytes.fromhex('4e71')*((size-6)//2),'hook padding')
        require(original[0x3d800:]==b'\xff'*0x2800 and cursor==len(main),'tail')
    else: require(digest(main)==baseline['main'],'canonical mismatch')
    require(list(struct.unpack('>8H',main[0xf80:0xf90]))==checks(main,sub),repr(sums))
    chips={}
    for cpu,rom in [('main',main),('sub',sub)]:
        for i,name in enumerate(cfg[cpu]):
            base=i//2*0x20000
            data=rom[base+i%2:base+0x20000:2]
            require(len(data)==65536,name)
            chips[name]=data
            (out/name).write_bytes(data)
    info=dict(status='passed',tree=tree,source=digest(b''.join(p.name.encode()+p.read_bytes() for p in sorted(src.iterdir()))),
              checks=['%04X'%v for v in sums],chips={n:digest(data) for n,data in chips.items()},bytes_per_chip=65536,
              vectors='passed',mame='skipped',deployment='held for hardware and gameplay review')
    overlay = assemble_replay(src, out) if variation else None
    if variation:
        info['replay_overlay'] = digest(overlay)
    if local:
        require(digest(Path(cfg['template']).read_bytes())=='c28f13aed942a7c182de2a365c98bab674838e7045a32d46e4930294f8dd2dff','unexpected archive')
        try:
            package(out,chips,overlay)
            if variation:
                driver = (out / 'epr-10187.88').read_bytes()
                info['sound'] = dict(name='epr-10187.88', size=len(driver), sha256=digest(driver))
            run_mame(out)
            info.update(archive=digest(archive.read_bytes()),mame='smoke passed')
        except Exception:
            archive.unlink(missing_ok=True)
            raise
    report.write_text(json.dumps(info,indent=2)+'\n')
    print(tree,info['checks'],info['mame'])
if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('tree',choices=['originals','outrun-unlimited'])
    parser.add_argument('--source-only',action='store_true')
    args=parser.parse_args()
    build(args.tree,not args.source_only)



