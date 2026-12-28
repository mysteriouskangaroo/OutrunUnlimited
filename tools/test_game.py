"""Run exact-package integration scenarios in independent MAME working directories."""
from concurrent.futures import ThreadPoolExecutor
from project import Path, json, run_mame, digest, require
import re
import test_performance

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
    rows=[line for line in log.splitlines() if re.match(r'^(hud|scenery|grass|audio|track|end|bend|clock|finish|steering|course|attract|traffic|PASS|10|140|150|240|270|340)\s',line)]
    return {'scenario':case,'tree':tree,'archive':info['archive'],'observations':rows}

if __name__=='__main__':
    original='originals'
    mod='outrun-unlimited'
    scenarios=[(mod,'hud',26),(mod,'hud_classic',26),
               (mod,'grass',36),(mod,'grass_classic',36),
               (mod,'menu_audio',21),(mod,'menu_audio_classic',21),
               (mod,'fork_speed',53),(mod,'fork_speed_classic',53),(mod,'badges',34),
               (mod,'finish_classic',75),(mod,'finish_zero',23),(mod,'finish',75),
               (mod,'clock',48),(mod,'clock_classic',108),(mod,'scores',19),
               (mod,'initials',36),(mod,'initials_coin',36),(mod,'initials_classic',36),
               (mod,'steering',21),(mod,'steering_classic',21),
               (mod,'course_finish',72),(mod,'course',35),(mod,'course_fork',35),
               (mod,'course_classic',35),(mod,'menu',12),(mod,'attract',79),(mod,'attract_classic',30),
               (mod,'credits',18),(mod,'unlimited',21),(mod,'reverse',69),(mod,'route',69),(mod,'classic',49),
               (mod,'traffic',36),(original,'handling',21),(mod,'handling',21)]
    report=Path('src/outrun-unlimited/build/game-tests.json')
    report.write_text('{"status":"incomplete"}')
    test_performance.main()
    with ThreadPoolExecutor(max_workers=2) as pool:
        results=list(pool.map(test_case,scenarios))
    report.write_text(json.dumps({'status':'passed','cases':results},indent=2)+'\n')
    print('Passed',len(results),'scripted cases')
