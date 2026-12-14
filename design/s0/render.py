"""Build the S0 review folder from original vectors, with no Godot or device access."""
import argparse
import json
import base64
from concurrent.futures import ThreadPoolExecutor
import hashlib
import shutil
import struct
from xml.etree import ElementTree

from resvg_py import svg_to_bytes
from fortress import *

OUT = ROOT/'build'/'review'/'S0'
FONTS = ['NotoSerifCJKsc-Bold.otf','NotoSansCJKsc-Medium.otf']
HASHES = ['8af07d4b6c2e82bcc72a30e066eaf295f11b9424f4aad2eaa9fe0e9c3b38fc73',
          'ca094f6b0001fb048ca39ddd797a0cdb0179e1e55c6561e111c49c3e6a61d7b7']
ART = {'01-cards':plate,'02-workshop':workshop,'03-battle':fight,
       '05-recalled':lambda w:workshop(w,'recalled'),'06-mobile':lambda w:workshop(w,'mobile')}
CAPTURES = {1280:('quiet-1280','02-preview-14'),1600:('raid-1600','02-camp')}


def render(raw,dest,w,h=720):
    image=svg_to_bytes(svg_string=raw,skip_system_fonts=True,
                       font_files=[str(ROOT/'build'/file) for file in FONTS])
    assert image[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',image[16:24])==(w,h)
    dest.write_bytes(image)
    print('OK',dest.relative_to(OUT),w,h,flush=True)


def validate(source):
    root=ElementTree.fromstring(source)
    ids=[e.attrib['id'] for e in root.iter() if 'id' in e.attrib]
    assert len(set(ids))==len(ids),[key for key in ids if ids.count(key)>1]
    refs=set(re.findall(r'(?:url\(#|href="#)([-\w]+)',source))
    assert not refs-set(ids),refs-set(ids)
    assert '<image ' not in source
    ns='{http://www.w3.org/2000/svg}'
    def sizes(node,scale):
        t=node.get('transform','')
        match=re.search(r'scale\(([\d.-]+) ([\d.-]+)',t)
        if match:scale*=abs(float(match[2]))
        if node.tag==ns+'text':
            assert scale*float(node.get('font-size'))>=18-1e-4, (node.text,scale)
        if node.tag==ns+'use':
            sizes(objects[node.get('{http://www.w3.org/1999/xlink}href')[1:]],scale)
        for sub in node:
            if sub.tag!=ns+'defs':sizes(sub,scale)
    objects={e.attrib['id']:e for e in root.iter() if 'id' in e.attrib}
    sizes(root,1)


def grayscale(data):
    effect=('<filter id="no-colour" x="0%" y="0%" width="100%" height="100%" '
            'color-interpolation-filters="sRGB"><feColorMatrix type="saturate" values="0"/></filter>')
    data=re.sub(r'<text\b[^>]*>.*?</text>','',data)
    # Imported artwork may contain local <defs>. Filter the full composition.
    pos=data.index('<g inkscape:groupmode=')
    assert '<text ' not in data
    return (data[:pos]+ '<defs>'+effect+'</defs><g filter="url(#no-colour)">'+
            data[pos:].replace('</svg>','</g></svg>'))


def study(key,w,defs):
    name=key+('-wide' if w==1600 else '')
    data=root_svg(w,720,defs,ART[key](w))
    validate(data)
    (OUT/'svg'/(name+'.svg')).write_text(data,encoding='utf8',newline='\n')
    render(data,OUT/(name+'.png'),w)
    if key in ('01-cards','02-workshop','03-battle'):
        render(grayscale(data),OUT/'checks'/(name+'-gray.png'),w)


def compare(key,w):
    directory,stationed=CAPTURES[w]
    stem='05-cast' if key=='03-battle' else stationed
    before=ROOT/'build'/'avd-v0.5'/directory/(stem+'.png')
    if not before.exists():
        print('Local screenshot unavailable, skipping comparison:',before)
        return
    suffix='-wide' if w==1600 else ''
    baseline='old-'+key+suffix+'.png'
    shutil.copyfile(before,OUT/'checks'/baseline)
    after=OUT/(key+suffix+'.png')
    content=''
    for index,file in enumerate([before,after]):
        data=file.read_bytes()
        assert struct.unpack('>II',data[16:24])==(w,720)
        encoded=base64.b64encode(data).decode('ascii')
        content+=f'<image x="0" y="{720*index}" width="{w}" height="720" xlink:href="data:image/png;base64,{encoded}"/>'
    name='04-battle-compare' if key=='03-battle' else '04-workshop-compare'
    render(root_svg(w,1440,'',content),OUT/(name+suffix+'.png'),w,1440)


def main():
    args=argparse.ArgumentParser()
    args.add_argument('--only',choices=ART.keys())
    args.add_argument('--no-captures',action='store_true')
    flags=args.parse_args()
    for name,digest in zip(FONTS,HASHES):
        assert hashlib.sha256((ROOT/'build'/name).read_bytes()).hexdigest()==digest, name
    for sub in ('svg','checks'):(OUT/sub).mkdir(parents=True,exist_ok=True)
    defs=base_defs()+card_defs()+bench_defs()+fort_defs()
    cases=[(key,width) for key in ART if not flags.only or flags.only==key
           for width in ([1280] if key=='01-cards' else [1280,1600])]
    with ThreadPoolExecutor(max_workers=2) as pool:
        jobs=[pool.submit(study,k,w,defs) for k,w in cases]
        for job in jobs:job.result()
        if not flags.no_captures:
            jobs=[pool.submit(compare,k,w) for k,w in cases if k in ('03-battle','02-workshop')]
            for job in jobs:job.result()
    write_viewer()


def write_viewer():
    ready=[]
    for path in sorted((OUT/'checks').glob('old-*.png')):
        if (OUT/path.name[4:]).is_file(): ready.append(path.stem[4:])
    viewer=(SRC/'review.html').read_text(encoding='utf-8')
    viewer=re.sub(r'const originals = \[.*?\];','const originals = '+json.dumps(ready)+';',viewer)
    (OUT/'index.html').write_text(viewer,encoding='utf-8',newline='\n')


if __name__=='__main__':
    main()
