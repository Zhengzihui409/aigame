"""Reproducible comparison of matched, completed seed 1214 Android replays."""
from pathlib import Path
import base64
import json
import re
import shutil
from statistics import median
from struct import unpack

from resvg_py import svg_to_bytes

BUILD=Path(__file__).resolve().parents[2]/'build'
EVIDENCE=BUILD/'avd-s1'
OUTPUT=BUILD/'review'/'S1'
MATCHES=[
    (1280,EVIDENCE/'baseline-1280-rerun',EVIDENCE/'quiet-1280'),
    (1600,BUILD/'avd-v0.5'/'cold-1600-1214',EVIDENCE/'raid-1600')
]
SHOTS=['01-hand','02-preview-14','03-scout','05-cast','05-outcome']


def frames(run, seed=1214):
    report=json.loads((run/'report.json').read_text(encoding='utf8'))
    logs='\n'.join(f.read_text(encoding='utf8') for f in sorted(run.glob('game-*.log')))
    assert 'ERROR:' not in logs and 'FATAL EXCEPTION' not in logs
    assert logs.count('result=WON ')==5 and 'result=LOST' not in logs
    assert f'start seed={seed} ' in logs and 'boss=boss_down ' in logs
    stats=[(int(fps),int(calls)) for tick,fps,calls,units in re.findall(
        r'sample tick=(\d+) fps=([0-9]+)\.0 draws=([0-9]+)\.0 units=(\d+)',logs)
        if int(tick)>1 and int(units)>0]
    assert len(stats)>=60
    ledger=report['nights']
    assert [row['night'] for row in ledger]==[1,2,3,4,5]
    for row in ledger:
        assert 'result=WON tick={ticks} fire={hp} kills={kills} breaches={leaks}'.format(**row) in logs
    return {'samples':len(stats),'median_fps':median(x for x,_ in stats),
            'median_draws':median(x for _,x in stats),'below_30':sum(x<30 for x,_ in stats),
            'kills':sum(r['kills'] for r in ledger),'breaches':sum(r['leaks'] for r in ledger),
            'interrupts':sum(r['interrupts'] for r in ledger)}


def pair(width,before,after,shot):
    header='<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"'
    content=f'{header} width="{width}" height="1440">'
    for y,base in [(0,before),(720,after)]:
        raw=(base/(shot+'.png')).read_bytes()
        assert unpack('>II',raw[16:24])==(width,720)
        url=base64.b64encode(raw).decode('ascii')
        content+=f'<image y="{y}" width="{width}" height="720" xlink:href="data:image/png;base64,{url}"/>'
    output=OUTPUT/str(width)
    output.mkdir(parents=True,exist_ok=True)
    (output/(shot+'.png')).write_bytes(svg_to_bytes(svg_string=content+'</svg>'))


if __name__=='__main__':
    summary={}
    for width,before,after in MATCHES:
        old=frames(before)
        new=frames(after)
        delta=round((new['median_fps']/old['median_fps']-1)*100,2)
        summary[str(width)]={'v0.5':old,'S1':new,'change_percent':delta}
        print(width,summary[str(width)])
        for shot in SHOTS:pair(width,before,after,shot)
    (OUTPUT/'results.json').write_text(json.dumps(summary,indent=2),encoding='utf8')
    sheet=BUILD/'cards-1280'/'faces.png'
    if sheet.exists(): shutil.copyfile(sheet,OUTPUT/'cards.png')
    html=Path(__file__).with_name('review.html').read_text(encoding='utf8')
    for link in ('cards.png','hand.mp4'):
        if not (OUTPUT/link).exists():
            html=re.sub(r'<a href="'+re.escape(link)+r'">[^<]*</a>','',html)
    (OUTPUT/'index.html').write_text(html,encoding='utf8')
    if any(row['change_percent'] < -10 for row in summary.values()):
        raise SystemExit('Frame-rate threshold exceeded. Investigate before merging.')
