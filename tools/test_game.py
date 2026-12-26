"""Run exact-package integration scenarios in independent MAME working directories."""
from concurrent.futures import ThreadPoolExecutor
from project import Path, json, run_mame, digest, require
import re

def test_case(item):
    tree,case,seconds=item
    src=Path('src',tree,'asm')
    out=src.parent/'build'
    info=json.loads((out/'verification.json').read_text())
    package=out/'outrun.7z'
    require(info['mame']=='smoke passed' and digest(package.read_bytes())==info['archive'],tree)
    require(info['source']==digest(b''.join(p.name.encode()+p.read_bytes() for p in sorted(src.iterdir()))),src)
    work=out/case
    work.mkdir(exist_ok=True)
    run_mame(out,case,seconds)
    require(digest(package.read_bytes())==info['archive'],'package changed during test')
    log=(work/'log.txt').read_text()
    rows=[line for line in log.splitlines() if re.match(r'^(track|end|traffic|PASS|10|140|150|240|270|340)\s',line)]
    return {'scenario':case,'tree':tree,'archive':info['archive'],'observations':rows}

if __name__=='__main__':
    original='originals'
    mod='outrun-unlimited'
    scenarios=[(mod,'credits',18),(mod,'unlimited',21),(mod,'reverse',69),(mod,'route',69),(mod,'classic',49),(mod,'scores',19),
               (mod,'traffic',36),(original,'handling',21),(mod,'handling',21)]
    report=Path('src/outrun-unlimited/build/game-tests.json')
    report.write_text('{"status":"incomplete"}')
    with ThreadPoolExecutor(max_workers=2) as pool:
        results=list(pool.map(test_case,scenarios))
    report.write_text(json.dumps({'status':'passed','cases':results},indent=2)+'\n')
    print('Passed',len(results),'scripted cases')
