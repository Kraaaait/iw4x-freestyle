"""Writes the HUD menus: the game's own, but hidden while ui_fs_clean is 1, and the speed graph.

    python3 tools/make_hud_menus.py <game's ui_mp> <iw4x-rawfiles' ui_mp>

The first folder holds the game's menus as OpenAssetTools' Unlinker writes them.
"""

import os
import re
import sys

S,R=sys.argv[1:3]
O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','src','ui_mp')
OFF='!dvarint("ui_fs_clean")'
HEAD='// Freestyle for IW4x: written by make_hud_menus.py. '

def quote(e):
    # Names without quotes are only good in the game's own files.
    return re.sub(r'(dvar(?:int|bool|string|float))\((\w+)\)',r'\1("\2")',e)

def stock(name,lists):
    text=open(f'{S}/{name}.menu').read()
    text=re.sub(r'    functionDef\n    \{.*?\n    \}\n','',text,flags=re.S)
    allf=re.findall(r'name\s+"(FUNC_\d+)"\s+value\s+(.*?);\n',open(f'{S}/{lists}').read())
    F=dict(allf); need=set(); todo=re.findall(r'FUNC_\d+',text)
    while todo:
        f=todo.pop()
        if f not in need: need.add(f); todo+=re.findall(r'FUNC_\d+',F[f])
    text,n=re.subn(r'(\n        visible +when\()(.*)\);',lambda m:f'{m[1]}({m[2]}) && {OFF});',text,count=1)
    assert n==1,name
    defs=''.join(f'    functionDef\n    {{\n        name                        "{f}"\n        value                       {v};\n    }}\n' for f,v in allf if f in need)
    assert text.lstrip().startswith('{')
    text=quote('{\n'+defs+text.lstrip()[1:].lstrip('\n'))
    open(f'{O}/{name}.menu','w').write(HEAD+"The game's own menu, hidden while ui_fs_clean is 1.\n"+text)

for l,s in(('hud_720.txt','hd'),('hud_480.txt','sd')):
    for n in('weaponbar','scorebar','xpbar','perks_info'): stock(f'{n}_{s}',l)
stock('dpad_sd','hud_480.txt')
t=open(f'{R}/dpad_hd.menu').read().replace('\r\n','\n')
t,n=re.subn(r'(visible when )(\([^\n]*\))',lambda m:f'{m[1]}( {m[2]} && {OFF} )',t,count=1); assert n==1
open(f'{O}/dpad_hd.menu','w').write(HEAD+"iw4x's own menu, hidden while ui_fs_clean is 1.\n"+t)
stock('hold_breath_hint','hud_720.txt')

# iw4x's own copy: no hints in the middle, and the messages above the keys.
t=open(f'{R}/hud_fullscreen.menu').read().replace('\r\n','\n')
for d in(80,72,113):
    t,n=re.subn(r'(ownerdraw %d\b[^{}]*?visible when )(\([^\n]*\))'%d,lambda m:f'{m[1]}( {m[2]} && {OFF} )',t,count=1)
    assert n==1,d
assert t.count('rect 6 -60 10 10 8 10')==1
t=t.replace('rect 6 -60 10 10 8 10','rect 6 -72 10 10 8 10')
open(f'{O}/hud_fullscreen.menu','w').write(HEAD+"iw4x's own menu, without the hints while\n// ui_fs_clean is 1, and with the messages a bit higher, above the keys.\n"+t)

# The speed graph. Each piece keeps its own value, ui_fs_g0 to g59, and only moves
# to the left as ui_fs_gh, the last one written, goes round.
N=60; W=3; H=36; X=-90; Y=-14
def graph(name):
    o=[HEAD+'The speed graph, in place of a menu of the game that only\n// shows the edges of the screen to its makers. _fs_keys.gsc sets the values.\n{\n\tmenuDef\n\t{\n']
    o.append(f'\t\tname "{name}"\n\t\trect 0 0 640 480 4 4\n\t\tforecolor 1 1 1 1\n\t\tvisible when ( dvarstring( "ui_fs_meter" ) == "graph" && dvarint( "ui_fs_keys" ) && !ui_active() && !inkillcam() && !spectatingclient() && !spectatingfree() )\n')
    def item(*l): o.append('\t\titemDef\n\t\t{\n'+''.join('\t\t\t'+x+'\n' for x in l)+'\t\t}\n')
    item(f'rect {X-3} {Y-H-3} {N*W+6} {H+6} 2 10','decoration','visible 1','style 3','forecolor 0 0 0 0.35','background "white"')
    item(f'rect {X} {Y} {N*W} 0.75 2 10','decoration','visible 1','style 3','forecolor 1 1 1 0.35','background "white"')
    item(f'rect {X-46} {Y-H-6} 40 12 2 10','decoration','visible 1','textfont 1','textalign 10','textscale 0.25','textstyle 3','forecolor 1 1 1 0.6','exp text ( dvarstring( "ui_fs_gm" ) )')
    for i in range(N):
        a=f'dvarint( "ui_fs_g{i}" )'; b=f'dvarint( "ui_fs_g{(i-1)%N}" )'; m='dvarint( "ui_fs_gm" )'
        at=f'( ( {i+N-1} - dvarint( "ui_fs_gh" ) ) % {N} )'
        item(f'rect 0 0 {W} 1.5 2 10','decoration',f'visible when ( {at} > 0 )','style 3','forecolor 0.4 1 0.4 0.9','background "white"',
          f'exp rect x ( {X} + {at} * {W} )',f'exp rect y ( {Y-1.5} - max( {a}, {b} ) * {H-1.5} / {m} )',
          f'exp rect h ( 1.5 + ( max( {a}, {b} ) - min( {a}, {b} ) ) * {H-1.5} / {m} )')
    o.append('\t}\n}\n')
    open(f'{O}/{name}.menu','w').write(''.join(o))
graph('safearea_hd'); graph('safearea_sd')
