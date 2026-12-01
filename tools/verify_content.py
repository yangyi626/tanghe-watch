#!/usr/bin/env python3
"""Validate authored data, frozen source documents and prepared model format."""
from pathlib import Path
import hashlib,json,struct,math
ROOT=Path(__file__).resolve().parents[1]
checks=0
def check(condition,message):
    global checks
    checks+=1
    if not condition:raise SystemExit('FAIL: '+message)
frozen=json.loads((ROOT/'tests/frozen_sources.json').read_text())
for name,sha in frozen.items():check(hashlib.sha256((ROOT/name).read_bytes()).hexdigest()==sha,'frozen source changed: '+name)
book=json.loads((ROOT/'data/story.json').read_text())
seen=set()
for p in sorted((ROOT/'data/acts').glob('*.json')):
    a=json.loads(p.read_text());check(a['id'] not in seen,'duplicate act');seen.add(a['id'])
    ids=[x['id'] for x in a['interactions']]
    check(len(ids)==len(set(ids)),'duplicate interaction')
    check(any(x['kind']=='story' for x in a['interactions']),'no main story entrance: '+a['id'])
    for c in a['choices']:
        if 'requires_clue' in c:check(c['requires_clue'] in ids,'unknown clue')
    extra=book['acts'][a['id']]
    for key in extra.get('points',{}):check(key in ids,'unknown override: '+key)
    for line in extra['dialogue']:
        check(0<=line['original']<len(a['dialogue']) if 'original' in line else isinstance(line.get('text'),str),'invalid dialogue')
        if 'probe' in line:check(bool(line.get('reply')),'probe has no reply')
    for point in extra.get('points',{}).values():
        for line in point.get('lines',[]):check(bool(line.get('speaker')) and bool(line.get('text')),'blank encounter line')
check(len(seen)==5,'five acts required')
third=json.loads((ROOT/'data/acts/03_ningcun.json').read_text())
listen=next(x for x in third['choices'] if x['id']=='listen')
check(listen['flags']=={'east_support':True,'community_trust':True},'SPEC flags')
check('每个缺口' not in listen['result'],'SPEC result wording')
for p in (ROOT/'assets/models').glob('*.glb'):
    b=p.read_bytes();check(b[:4]==b'glTF','invalid GLB')
    n,_=struct.unpack_from('<II',b,12);d=json.loads(b[20:20+n])
    check(not {'EXT_meshopt_compression','KHR_mesh_quantization'} & set(d.get('extensionsRequired',[])),'unsupported Godot GLB extension')
rig=(ROOT/'assets/models/tanghe_rig.glb').read_bytes();n,_=struct.unpack_from('<II',rig,12);g=json.loads(rig[20:20+n])
check({'idle','walk','sit'}<={x['name'] for x in g['animations']},'missing delivered motions')
check(bool(g.get('skins')),'missing character rig')
for name in ['palace.ogg','road.ogg','village.ogg','watch.ogg','sea_wind.ogg','room.ogg','step.wav','bell.wav','impact.wav','cloth.wav','blade_swing.wav','blade_parry.wav','body_hit.wav','wood_hit.wav','stone_drop.wav','step_soft.wav']:
    check((ROOT/'assets/audio'/name).stat().st_size>1000,'missing audio '+name)
voices=json.loads((ROOT/'assets/audio/voices/manifest.json').read_text())
check(voices['schema']==1 and not voices['missingClips'] and len(voices['clips'])==voices['plannedClips'],'voice batch incomplete')
for key,clip in voices['clips'].items():
    check(isinstance(clip.get('startTime'),(int,float)) and math.isfinite(clip['startTime']) and clip['startTime']>=0,'invalid voice container offset')
    check(key==hashlib.sha256((clip['speaker']+'\n'+clip['text']).encode()).hexdigest()[:24],'voice identity mismatch')
    check(clip['file'].startswith('res://assets/audio/voices/'),'voice path outside shipped directory')
    p=(ROOT/clip['file'].removeprefix('res://')).resolve()
    check(p.is_relative_to(ROOT) and p.is_file() and p.stat().st_size==clip['bytes'],'voice asset missing')
    check(hashlib.sha256(p.read_bytes()).hexdigest()==clip['sha256'],'voice asset fingerprint changed')
print(f'TangHe content: {checks} checks passed; frozen source documents unchanged.')
