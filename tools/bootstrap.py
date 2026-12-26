"""One-time import. Never used by the builder."""
import hashlib, json, sys, re
from pathlib import Path
sys.path.insert(0, 'build/vendor')
import py7zr
cfg = json.loads(Path('project.json').read_text())
source = Path('src/originals/asm')
out = Path('build/import')
out.mkdir(exist_ok=True)
with py7zr.SevenZipFile(cfg['template']) as archive:
    archive.extract(out, targets=cfg['main']+cfg['sub'])
manifest = {}
for cpu in ('main','sub'):
    rom = bytearray(0x40000)
    for i,name in enumerate(cfg[cpu]):
        data = (out/name).read_bytes()
        if len(data)!=65536: raise ValueError(name)
        start = (i//2)*131072
        rom[start+(i%2):start+131072:2] = data
    manifest[cpu] = hashlib.sha256(rom).hexdigest()
    print(cpu,rom[:16].hex(),rom[96:128].hex(),[(hex(m.start()),hex(m.end())) for m in re.finditer(rb'(?:\x00{96,}|\xff{96,})',rom)][:30])
    with (source/(cpu+'.asm')).open('x') as f:
        print('; Rev B interleaved 68000 program. Addresses in CPU byte order.\n    org 0',file=f)
        for i in range(0,len(rom),32):
            if i==0: print('; Initial stack, reset PC and exception vectors',file=f)
            if i==0x20000: print('; Second pair of program EPROMs',file=f)
            print('    dc.b '+','.join('$%02x'%b for b in rom[i:i+32])+' ; %05X'%i,file=f)
with (source/'baseline.json').open('x') as f: json.dump(manifest,f,indent=2)
