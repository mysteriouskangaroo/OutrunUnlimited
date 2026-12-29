"""Run exact-package integration scenarios in independent MAME working directories."""
from concurrent.futures import ThreadPoolExecutor
from project import Path, json, run_mame, digest, require
import re
import sys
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
    rows=[line for line in log.splitlines() if re.match(r'^(grade|level|profile|raised|hud|scenery|grass|audio|track|end|bend|clock|finish|steering|course|attract|traffic|PASS|10|140|150|240|270|340)\s',line)]
    return {'scenario':case,'tree':tree,'archive':info['archive'],'observations':rows}

if __name__=='__main__':
    original='originals'
    mod='outrun-unlimited'
    if sys.argv[1:] == ['--grip']:
        report = Path('src', mod, 'build', 'grip-tests.json')
        report.write_text('{"status":"incomplete"}')
        cases = [(mod,'grip',56), (mod,'grip_classic',56),
                 (mod,'straight',95), (mod,'straight_classic',95),
                 (mod,'top_speed',52)]
        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(test_case,cases))
        require(len({r['archive'] for r in results}) == 1, 'archive changed during grip tests')
        def bend_rows(case):
            return [list(map(int, row.split()[2:])) for row in case['observations']
                    if row.startswith('steering\tbend\t')]
        speed = json.loads((report.parent/'verification.json').read_text())['speed']
        top,base = speed['top_kmh'],speed['classic_kmh']
        fast,stock = map(bend_rows,results[:2])
        require(len(fast)==len(stock)==16, 'short and long bend samples')
        peak = [0,0]
        for u,c in zip(fast,stock,strict=True):
            require(u[:3]==c[:3] and u[3]==top and c[3]==base, 'bend test settings')
            # Each signed displacement carries its own fractional remainder.
            for i in range(2):
                error=abs(base*u[4+i]-top*c[4+i])
                require(error<base, f'grip mismatch {u} versus {c}')
                peak[i]=max(peak[i],error)
        report.write_text(json.dumps({'status':'passed','cases':results,
            'speed':speed,'max_error_units':[x/base for x in peak]},indent=2)+'\n')
        print('Passed 16 bend pairs, both Stage 1 neutral steering runs and top-speed scoring')
        sys.exit(0)
    if sys.argv[1:] == ['--billboards']:
        import billboards
        report = Path('src', mod, 'build', 'billboard-tests.json')
        report.write_text('{"status":"incomplete"}')
        billboards.validate_placements((report.parent/'main.bin').read_bytes())
        results = [test_case((mod, 'billboards', 22)), test_case((mod, 'freeplay', 48))]
        report.write_text(json.dumps({'status':'passed', 'cases':results},indent=2)+'\n')
        sys.exit(0)
    if sys.argv[1:] in (['--grade'], ['--curves']):
        kind=sys.argv[1][2:]
        report=Path('src/outrun-unlimited/build',kind+'-tests.json')
        report.write_text('{"status":"incomplete"}')
        scenarios=([(mod,'grade',510)] if kind=='grade' else
                   [(mod,'curve_lines',95),(mod,'curve_lines_classic',95)])
        results=[test_case(case) for case in scenarios]
        require(len({r['archive'] for r in results})==1,"archive changed between cases")
        report.write_text(json.dumps({'status':'passed','cases':results},indent=2)+'\n')
        print('Passed',kind,'checks')
        sys.exit(0)
    if sys.argv[1:] == ['--traffic']:
        report=Path('src/outrun-unlimited/build/traffic-tests.json')
        report.write_text('{"status":"incomplete"}')
        cases=[(mod,'traffic_'+v,420) for v in ('260','333','245')]
        cases.extend([(mod,'traffic_rules',43),(mod,'traffic_rules_classic',43),
                      (mod,'traffic_hit1',65),(mod,'traffic_hit2',65),(mod,'traffic_trio',25)])
        with ThreadPoolExecutor(max_workers=3) as pool:
            results=list(pool.map(test_case,cases))
        require(len({r['archive'] for r in results})==1,"archive changed between cases")
        def late(result):
            line=next(x for x in result['observations'] if x.startswith('traffic\tfinal five'))
            return tuple(map(int,line.split()[3:5]))
        slow,fast=map(late,results[:2])
        require(fast[1]==slow[1]==4450 and fast[0]>slow[0]>0, 'late encounter rate')
        report.write_text(json.dumps({'status':'passed','cases':results},indent=2)+'\n')
        print('Traffic checks passed. Late passes at 260 and 333 km/h',slow[0],fast[0])
        sys.exit(0)
    if sys.argv[1:] == ['--extended']:
        report=Path('src/outrun-unlimited/build/extended-tests.json')
        report.write_text('{"status":"incomplete"}')
        with ThreadPoolExecutor(max_workers=3) as pool:
            forks=['fork_time','fork_time_outside','fork_time_left',
                   'fork_time_left_outside','fork_time_classic']
            results=list(pool.map(test_case,[(mod,case,30) for case in forks]))
            ticks=[]
            for result in results:
                line=next(s for s in result['observations'] if s.startswith('bend'))
                ticks.append(tuple(map(int,line.split()[3:5])))
            inside,outside,left,left_outside,classic=ticks
            require(inside==left and outside==left_outside, 'asymmetric forks')
            require(inside[0]<outside[0] and inside[1]<outside[1], 'inside line lost')
            require(inside==classic, 'bend timing differs between modes')
            results.extend(pool.map(test_case,[(mod,'radio_long'+str(i),365) for i in range(3)]))
        require(len({r['archive'] for r in results})==1,"archive changed between cases")
        report.write_text(json.dumps({'status':'passed','cases':results},indent=2)+'\n')
        print('Passed five complete bend comparisons and three full-length radio cases')
        sys.exit(0)
    require(len(sys.argv)==1,"usage: python tools/test_game.py [--extended | --grade | --curves | --traffic | --billboards | --grip]")
    scenarios=[(mod,'radio',18),(mod,'hud',26),(mod,'hud_classic',26),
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
    with ThreadPoolExecutor(max_workers=4) as pool:
        results=list(pool.map(test_case,scenarios))
    report.write_text(json.dumps({'status':'passed','cases':results},indent=2)+'\n')
    print('Passed',len(results),'scripted cases')
