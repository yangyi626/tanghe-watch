#!/usr/bin/env python3
"""Build reproducible platform packages without publishing them or embedding credentials."""
from pathlib import Path
import hashlib,json,os,subprocess,zipfile
ROOT=Path(__file__).resolve().parents[1]
def run(args):subprocess.run(args,cwd=ROOT,check=True)
run(['python3','tools/verify_content.py'])
(ROOT/'export').mkdir(exist_ok=True)
(ROOT/'export/.gdignore').touch()
for platform,folder,name in [('Web','web','index.html'),('Windows Desktop','windows','TangheWatch.exe')]:
    output=ROOT/'export'/folder;output.mkdir(parents=True,exist_ok=True)
    run(['godot','--headless','--path',str(ROOT),'--export-release',platform,str(output/name)])
    if folder=='web':(output/'save-bridge.js').write_bytes((ROOT/'web/save-bridge.js').read_bytes())
    (output/'README.txt').write_text('守望·汤和 / 望秦社\nWASD 或方向键移动，右键拖动镜头。走近自动触发，E 重看/拿放石料/救援，Enter 继续，J 行记，Esc 暂停。\n战斗：左键或 U 攻击，F 或右键格挡，空格闪避，按住 R 再松开蓄力。\n对白已随包交付，游玩不需要网络语音服务。Web 需要 HTTP/HTTPS，不能直接双击 index.html。\n代码、字体与素材的来源和许可证见包内 licenses/ASSETS.md。\n',encoding='utf-8')
    for rel in ['LICENSE','docs/ASSETS.md','docs/HISTORY.md','assets/fonts/NotoSansCJK-OFL.txt','assets/fonts/NotoSerifCJK-OFL.txt','docs/licenses/QIN-EXE-MIT.txt','docs/licenses/Small-Magic-MIT.txt']:
        p=ROOT/rel;target=output/'licenses'/p.name;target.parent.mkdir(exist_ok=True);target.write_bytes(p.read_bytes())
    package=ROOT/'export'/('TangheWatch-'+folder+'.zip')
    with zipfile.ZipFile(package,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as archive:
        for p in sorted(output.rglob('*')):
            if p.is_file() and p.suffix!='.import':archive.write(p,p.relative_to(output))
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
head=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
manifest={'gitHead':head,'workingTreeDirty':bool(subprocess.check_output(['git','status','--porcelain'],cwd=ROOT,text=True).strip()),'engine':subprocess.check_output(['godot','--version'],text=True).strip(),'files':{str(p.relative_to(ROOT/'export')):{'sha256':sha(p),'bytes':p.stat().st_size} for p in sorted((ROOT/'export').rglob('*')) if p.is_file() and p.name!='manifest.json'}}
(ROOT/'export/manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
print('Built Web and Windows packages. Export success is separate from target-device acceptance.')
