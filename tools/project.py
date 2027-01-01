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


def package(out,chips,overlay,signs):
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
            import billboards
            artwork = billboards.apply(original, signs)
            chips = {**chips, name: driver, **artwork}
        require(chips.keys()<=original.keys(),'parent chips missing')
        for name,data in chips.items():
            (t/'in'/name).write_bytes(data)
        with py7zr.SevenZipFile(t/'outrun.7z','w') as archive:
            for name in sorted(original): archive.write(t/'in'/name,name)
        require(contents(t/'outrun.7z',t/'test')==original|chips,'archive mismatch')
        (t/'outrun.7z').replace(out/'outrun.7z')
        if overlay is not None:
            return {name:digest(data) for name,data in artwork.items()}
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
def speed_settings(cap):
    # MOVEQ encodes the positive extra grip numerator in a signed byte.
    classic = 293
    require(type(cap) is int and classic < cap <= classic + 127,
            'Unlimited top speed must be a whole number from 294 to 420 km/h')
    # $6904-$692A multiplies whole revs by $1A90, shifts right 8,
    # swaps the words and shifts right 4 before dividing by the gear.
    # Preserve the first truncation, which matters at e.g. 346 km/h.
    def numerator(revs):
        return ((revs * 0x1a90) >> 8) << 12
    ratio = numerator(239) // ((cap * 512 + 8) // 9)
    def speed(revs):
        return (numerator(revs) // ratio) * 9 // 512
    require(speed(238) < cap == speed(239), 'unreachable final drive')
    return dict(top_kmh=cap, classic_kmh=classic, final_drive=ratio,
                extra_grip=cap-classic, score_words=max(21, cap//16+1))


def prepare_speed(src, out):
    raw = (src/'top-speed.txt').read_text(encoding='utf-8-sig').strip()
    require(re.fullmatch('[0-9]{3}', raw), 'top-speed.txt must contain a three-digit km/h value')
    settings = speed_settings(int(raw))
    cap, base = settings['top_kmh'], settings['classic_kmh']
    (out/'speed.inc').write_text(
        f"ClassicMax equ {base}\nUnlimitedMax equ {cap}\n"
        f"UnlimitedDrive equ {settings['final_drive']}\n"
        f"GripExtra equ {settings['extra_grip']}\n"
        f"SpeedScores equ {0x3f400 if cap >= 336 else 0xbf3e}\n"
        f"ScoreWords equ {settings['score_words']}\n")
    (out/'speed.lua').write_text(f"return {cap}, {settings['final_drive']}\n")
    print(f"Unlimited {cap} km/h, drive 0x{settings['final_drive']:04X}, "
          f"paved steering and drift {cap}/{base}")
    return settings


def verify_speed(main, original, settings):
    cap = settings['top_kmh']
    require(main[0x3d9b4:0x3d9b6] == struct.pack('>H', settings['final_drive']), 'final drive')
    for offset in (0x3d9d8, 0x3d9e0):
        require(main[offset:offset+4] == struct.pack('>I', cap << 16), 'speed limit')
    require(main[0x3e238:0x3e240] == f'{cap} KMH '.encode(), 'speed label')
    require(main[0x3f1d8:0x3f1da] == bytes([0x72, cap-293]), 'full-speed grip')
    require(main[0x3f1fa:0x3f1fe] == struct.pack('>HH', 0x83fc, settings['classic_kmh']),
            'shared steering and drift scale')
    table = 0xbf3e if cap < 336 else 0x3f400
    require(main[0xbe58:0xbe5e] == struct.pack('>HI', 0x41f9, table), 'speed score pointer')
    for i in range(cap//16+1):
        ref = 0xbf3e+2*min(i,20)
        require(main[table+2*i:table+2*i+2] == original[ref:ref+2], 'speed score band')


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
    variation=tree!='originals'
    if variation: speed=prepare_speed(src,out)
    sub=assemble(src,out,'sub')
    require(digest(sub)==baseline['sub'],'unexpected sub CPU change')
    signs = None
    if variation: (out/'checks.inc').write_text('    dcb.w 8,0\n')
    main=assemble(src,out,'main')
    sums=checks(main,sub)
    if variation:
        (out/'checks.inc').write_text('    dc.w '+','.join('$%04x'%v for v in sums)+'\n')
        main=assemble(src,out,'main')
        reference=Path('src/originals/asm/main.asm').read_text()
        original=bytes(int(x,16) for x in re.findall(r'\$([a-f0-9]{2})(?=,| ;)',reference))
        require(digest(original)==baseline['main'],'canonical source mismatch')
        verify_speed(main,original,speed)
        import billboards
        spans=[(0xf80,16),*((pos,32) for pos in billboards.START_PAIRS),(0x344e,8),(0x4812,8),(0x4b58,6),(0x4e54,8),(0x4e80,8),(0x5188,6),
               (0x631e,6),(0x637a,6),(0x6388,10),(0x63a0,18),(0x6448,16),(0x6936,16),
               (0x6acc,6),(0x6ce8,6),(0x6d06,6),(0x6d14,6),(0x6e78,8),(0x735e,10),(0x736e,6),(0x7398,6),(0x7948,6),(0x7980,6),(0x7b76,10),(0x7d22,8),(0x7ebe,6),
               (0x8174,6),(0x817e,6),(0x8234,6),(0x840a,10),(0x8718,12),(0x8848,44),(0x8884,20),(0x89c2,20),
               (0x8ff6,6),(0x903a,6),(0x97e4,6),(0x9a2c,8),(0x9a64,6),(0x9ab8,10),(0x9b7c,8),(0x9e80,8),
               (0xb20e,8),(0xb21c,6),(0xb266,8),(0xb2ca,6),(0xb304,6),(0xb31e,6),
               (0xb342,8),(0xb3a6,22),(0xb420,6),(0xb44a,8),(0xb4a8,20),(0xb586,10),(0xb700,8),(0xb74e,6),(0xb8a6,10),(0xbc3e,4),(0xbc4c,4),(0xbc5a,4),(0xbc66,4),
               (0xbe58,6),(0xbf92,20),(0xc244,6),(0xc280,6),(0xcfd5,1),(0xd010,6),
               (0xd08c,10),(0xd0d8,6),(0xd12c,40),(0xd2e0,8),(0xd2f4,6),(0xd320,6),(0xd4ca,14),(0xd9c6,8),(0xda5e,8),(0xda8e,8),
               (0xdb40,6),(0xdb8e,6),(0xdc3e,6),
               (0x11eea,4),(0x11f7a,4),(0x12142,4),(0x121d2,4),(0x158da,28),(0x15c5a,28),
               (0x1913a,6),(0x1914e,6),(0x1916a,22),
               (0x38544,2),(0x39668,8),*((pos,8) for pos in billboards.BEACH_BOARDS),
               (0x3bd04,8),(0x3d800,0x2800)]
        signs = billboards.encode(src/'wheres.pixels',main)
        billboards.validate_placements(main)
        # No new instructions in the object renderer. Duplicate only the
        # directional art lookup and the stock collision bounds.
        sign_data = {
            0x11eea: struct.pack('>I',0x3f840),
            0x12142: original[0x1214e:0x12152],
            0x15c5a: bytes.fromhex('0100 4322 5127 124b 025e 737f 4741 0a61 6d83 0cba 137b 34bf 39ef 7fff'),
            0x3bd04: bytes.fromhex('0217 0000 0006 006c'),
            0x11f7a: struct.pack('>I',0x3f800),
            0x121d2: original[0x121b6:0x121ba],
            0x158da: bytes.fromhex('2201 2421 0751 6a71 0dc4 1cca 2206 121b 324f 5446 168f 32af 59ff 7dff'),
            0x39668: bytes.fromhex('0217 0000 002a 0050'),
        }
        for pos in billboards.BEACH_BOARDS:
            require(original[pos:pos+8] == bytes.fromhex('0017 0000 0009 0034'), 'blue sign')
            sign_data[pos] = original[pos:pos+5] + bytes.fromhex('06 00 6c')
        cursor=0
        for start,size in spans:
            require(start>=cursor and main[cursor:start]==original[cursor:start],hex(start))
            cursor=start+size
            if 0xf80<start<0x3d800:
                if start == 0x38544:
                    require(original[start:cursor]==original[0x385b6:0x385b8]==b'\x0c\x81'
                            and main[start:cursor]==original[cursor:cursor+2]==b'\x0c\x80',
                            'music backdrop sky')
                    continue
                if start in billboards.START_PAIRS:
                    # validate_placements checked all fields of the new pair.
                    for side in (0,16):
                        pos=start+side
                        require(original[pos+4:pos+6]==b'\x00\x3c' and
                                original[pos+12:pos+16]==main[pos+12:pos+16], 'grid palm')
                    continue
                if start == 0xbe58:  # exact LEA checked in verify_speed
                    continue
                if start in sign_data:
                    require(main[start:cursor]==sign_data[start], 'billboard data '+hex(start))
                    continue
                if start == 0x631e:
                    require(main[start:cursor]==bytes.fromhex('4a79 00060860'), 'zero seconds')
                    continue
                if start == 0x6e78:
                    require(main[start:cursor]==bytes.fromhex('5239 000607c2 4e71'), 'coin counter')
                    continue
                if start == 0xcfd5:
                    require(original[start] == 0x1f and main[start] == 0x20, 'record palette')
                    continue
                if start in (0xbc3e,0xbc4c,0xbc5a,0xbc66):
                    # Keep the existing instruction and blit records. Only the
                    # text destination moves one cell left on each row.
                    field=cursor-4
                    expected={0xbc3e:0x1100c4,0xbc4c:0x110144,
                              0xbc5a:0x1100b2,0xbc66:0x110132}[start]
                    require(main[start:field]==original[start:field] and
                            struct.unpack_from('>I',main,field)[0]==expected,'HUD position')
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
        info['speed'] = speed
        info['replay_overlay'] = digest(overlay)
        info['billboards'] = [digest(data) for data in signs]
    if local:
        require(digest(Path(cfg['template']).read_bytes())=='c28f13aed942a7c182de2a365c98bab674838e7045a32d46e4930294f8dd2dff','unexpected archive')
        try:
            graphics = package(out,chips,overlay,signs)
            if variation:
                info['graphics'] = graphics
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



