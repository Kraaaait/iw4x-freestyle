import struct,os,math
# Writes the image and the effects of the line, and the list of them for the Linker. The material is raw/materials/fs_line.json.
here=os.path.dirname(os.path.abspath(__file__)); r=here+'/raw'
for d in('images','fx/freestyle'): os.makedirs(f'{r}/{d}',exist_ok=True)
# 16x16 plain green (BGRA), the effects have the opacity
w=h=16; px=bytes([70,255,60,255])*(w*h)
n=32+len(px); open(f'{r}/images/fs_line.iwi','wb').write(b'IWi\x08'+struct.pack('<IbbHHH4I',2,1,0,w,h,1,n,n,n,n)+px)
# The way across the line: a round tube, one ring for every split of the trail.
LIFE=12; R=1.25; S=6      # seconds (also level.fsLineLife in _fs_path.gsc), radius, sides
V=[(math.cos(-2*math.pi*k/S),math.sin(-2*math.pi*k/S)) for k in range(S)]
E=[i for k in range(S) for i in(k,(k+1)%S)]
flat=lambda c:'{ '+' '.join('0 %s 1 %s'%(c,c) for _ in range(1))+' }'
graph=lambda k,s,a,b:f'\t{k} {s}\n\t{{\n\t\t{flat(a)}\n\t\t{flat(b)}\n\t}};\n'
def efx(split,LIFE=LIFE,opacity=0.78):
    z='0 0'
    s='iwfx 3\n\n{\n\tname "";\n\telemClass looping;\n\tflags spawnOffsetNone runRelToWorld;\n\tspawnRange 0 0;\n\tfadeInRange 0 0;\n\tfadeOutRange 0 0;\n\tspawnFrustumCullRadius 0;\n\tspawnLooping 1 2147483647;\n\tspawnOneShot 1 0;\n\tspawnDelayMsec 0 0;\n'
    s+=f'\tlifeSpanMsec {LIFE*1000} 0;\n'
    for k in 'spawnOrgX spawnOrgY spawnOrgZ spawnOffsetRadius spawnOffsetHeight spawnAnglePitch spawnAngleYaw spawnAngleRoll angleVelPitch angleVelYaw angleVelRoll initialRot gravity'.split(): s+=f'\t{k} {z};\n'
    s+='\telasticity 1 0;\n\tatlasBehavior startFixed;\n\tatlasIndex 0;\n\tatlasFps 0;\n\tatlasLoopCount 1;\n\tatlasColIndexBits 0;\n\tatlasRowIndexBits 0;\n\tatlasEntryCount 1;\n'
    for k in('velGraph0X','velGraph0Y','velGraph0Z','velGraph1X','velGraph1Y','velGraph1Z'): s+=graph(k,0,'0','0')
    s+=graph('rotGraph',0,'0','0')+graph('sizeGraph0',R,'1','0')+graph('sizeGraph1',R,'1','0')+graph('scaleGraph',0,'0','0')
    s+=graph('colorGraph',2,'0.5 0.5 0.5','0.5 0.5 0.5')+graph('alphaGraph',2,'%g'%(opacity/2),'%g'%(opacity/2))
    s+='\tlightingFrac 0;\n\tuseItemClip 0;\n\tfadeInfo 0;\n\tcollOffset 0 0 0;\n\tcollRadius 0;\n\tfxOnImpact "";\n\tfxOnDeath "";\n\tsortOrder 0;\n\temission "";\n\temitDist 0 0;\n\temitDistVariance 0 0;\n'
    s+=f'\ttrailSplitDist {split};\n\ttrailSplitArcDist 0;\n\ttrailSplitTime 0;\n\ttrailScrollTime 0;\n\ttrailRepeatDist 256;\n\ttrailVerts\n\t{{\n'
    s+=''.join('\t\t%.6f %.6f %.6f %.6f %.6f\n'%(x,y,x,y,i/S) for i,(x,y) in enumerate(V))
    s+='\t};\n\ttrailInds\n\t{\n\t\t'+' '.join(map(str,E))+'\n\t};\n\ttrail\n\t{\n\t\t"fs_line"\n\t};\n}\n'
    return s
# An effect can't change its opacity in the game, so there is one for every step of
# the slider in the options: line_10 to line_100.
names=[]
def write(name,*a,**k):
    open(f'{r}/fx/freestyle/{name}.efx','w').write(efx(*a,**k)); names.append(name)
for p in range(10,101,10):
    write(f'line_{p}',5,opacity=p/100)
    write(f'line_long_{p}',12,opacity=p/100)
write('fly',8,3)     # behind the runner of the flyover
open(here+'/zone_source/mod.zone','w').write('>game,IW4MS\n\n'+''.join(f'fx,freestyle/{n}\n' for n in names))
