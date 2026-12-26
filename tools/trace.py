import sys,re
sys.path.insert(0,'build/vendor')
import capstone as c
from pathlib import Path
cpu='sub' if '-s' in sys.argv else 'main'
args=[a for a in sys.argv[1:] if a!='-s']
rom=Path('src/originals/build/'+cpu+'.bin').read_bytes()
md=c.Cs(c.CS_ARCH_M68K,c.CS_MODE_M68K_000|c.CS_MODE_BIG_ENDIAN)
md.skipdata=True
for a in args:
 if a.startswith('@'):
    print(a,' '.join('%x'%m.start() for m in re.finditer(re.escape(bytes.fromhex(a[1:])),rom)))
 elif a.startswith('='):
    start,end=[int(v,16) for v in a[1:].split('-')]
    for i in range(start,end,32): print('%05x'%i,rom[i:i+32].hex(' ',2))
 else:
    start,end=[int(v,16) for v in a.split('-')]
    for i in md.disasm(rom[start:end+8],start):
        if i.address>=end:break
        print('%05x'%i.address,i.mnemonic,i.op_str)
