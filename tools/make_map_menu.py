# Writes fs_map.menu, the map with the routes: 32 numbers and 80 dots, placed by dvars.
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "ui_mp", "scriptmenus")

N=32; D=80; S=380; X0=-310; Y0=-190
pos=lambda v,off:f'{X0-off:g} + ( ( {v} - ( {v} % 2000 ) ) / 2000 ) * 0.25'
posy=lambda v,off:f'{Y0-off:g} + ( {v} % 2000 ) * 0.25'
o=[]
def item(*l): o.append('\t\titemDef\n\t\t{\n'+''.join('\t\t\t'+x+'\n' for x in l)+'\t\t}\n')
full=f'rect {X0} {Y0} {S} {S} 2 2'
# all but a window on the right, 85 -65 to 415 145, where the flyover is (_fs_fly.gsc)
for r in('-1000 -600 1085 1200','415 -600 700 1200','85 -600 330 535','85 145 330 500'):
    item(f'rect {r} 2 2','decoration','visible 1','style 3','forecolor 0 0 0 0.8','background "white"')
item('rect 85 -65 330 210 2 2','decoration','visible 1','border 1','bordersize 1','bordercolor 1 1 1 0.35')
item(full,'decoration','visible 1','style 3','border 1','bordersize 1','forecolor 0.1 0.12 0.14 0.8','bordercolor 1 1 1 0.35','background "white"')
M='visible when ( dvarInt( "ui_fs_mm" ) == 1 )'
item(full,'decoration',M,'type 8','ownerdraw 181','forecolor 1 1 1 1','background "compass_map_default"')
item(full,'decoration',M,'type 8','ownerdraw 183','forecolor 1 1 1 1','background "compassping_player"')
for i in range(D):
    v=f'dvarInt( "ui_fs_p{i}" )'
    item('rect 0 0 3 3 2 2','decoration',f'visible when ( dvarInt( "ui_fs_pn" ) > {i} )','style 3','forecolor 0.24 1 0.27 1','background "white"',f'exp rect x ( {pos(v,1.5)} )',f'exp rect y ( {posy(v,1.5)} )')
for var,size,col in(('ui_fs_pe',7,'1 0.8 0.2 1'),('ui_fs_ps',15,'1 1 1 1')):
    v=f'dvarInt( "{var}" )'
    item(f'rect 0 0 {size} {size} 2 2','decoration',f'visible when ( {v} >= 0 )','style 3',f'forecolor {col}','background "white"',f'exp rect x ( {pos(v,size/2)} )',f'exp rect y ( {posy(v,size/2)} )')
for i in range(1,N+1):
    v=f'dvarInt( "ui_fs_r{i}" )'
    item(f'name "route{i}"','rect 0 0 13 13 2 2',f'visible when ( dvarInt( "ui_fs_rn" ) >= {i} )','type 1','style 1','forecolor 1 1 1 1','backcolor 0.05 0.4 0.12 1','background "white"','textfont 1','textalign 9','textscale 0.25','textstyle 3',f'text "{i}"',
      f'exp rect x ( {pos(v,6.5)} )',f'exp rect y ( {posy(v,6.5)} )',
      'onFocus','{','\tplay "mouse_over";','\tsetItemColor self backcolor 0.1 0.75 0.2 1;',f'\tscriptMenuResponse "see{i}";','}',
      'leaveFocus','{','\tsetItemColor self backcolor 0.05 0.4 0.12 1;','}',
      'action','{','\tplay "mouse_click";',f'\tscriptMenuResponse "go{i}";','\tclose self;','}')
def text(y,size,t,font=1,exp=True,col='1 1 1 1'):
    item(f'rect 85 {y} 230 20 2 2','decoration','visible 1','textfont %d'%font,'textalign 8',f'textscale {size}','textstyle 3',f'forecolor {col}',('exp text ( %s )' if exp else 'text %s')%t)
def button(x,y,w,t,resp,align=8,vis='visible 1'):
    item(f'rect {x} {y} {w} 18 2 2',vis,'type 1','textfont 1',f'textalign {align}','textscale 0.375','textstyle 3','forecolor 0.8 0.8 0.8 1',t,
      'onFocus','{','\tplay "mouse_over";','\tsetItemColor self forecolor 0.4 1 0.4 1;','}',
      'leaveFocus','{','\tsetItemColor self forecolor 0.8 0.8 0.8 1;','}',
      'action','{','\tplay "mouse_click";',f'\tscriptMenuResponse "{resp}";','}')
LISTS=(('official','Official'),('server','Server'),('mine','Mine'))
for i,(l,t) in enumerate(LISTS):
    x=85+111*i
    item(f'rect {x} -190 108 18 2 2','decoration','visible 1','style 3','border 1','bordersize 1','bordercolor 1 1 1 0.35','forecolor 0.1 0.12 0.14 0.8','background "white"')
    item(f'rect {x} -190 108 18 2 2','decoration',f'visible when ( dvarString( "ui_fs_list" ) == "{l}" )','style 3','forecolor 0.05 0.4 0.12 1','background "white"')
    button(x,-190,108,f'exp text ( "{i+1}. {t} (" + dvarString( "ui_fs_n{i+1}" ) + ")" )',l,9)
text(-167,0.375,'"Route: " + dvarString( "ui_fs_route" )')
text(-151,0.375,'"Author time: " + dvarString( "ui_fs_author" )')
text(-135,0.375,'"Best: " + dvarString( "ui_fs_best" )')
text(-119,0.375,'"Yours: " + dvarString( "ui_fs_mine" )')
text(-103,0.375,'"Moves: " + dvarString( "ui_fs_moves" )')
text(-86,0.375,'dvarString( "ui_fs_note" )',col='1 0.8 0.3 1')
text(148,0.375,'"Click a number to race that route"',1,False,'0.8 0.8 0.8 1')
for y,v,r in((165,'ui_fs_delete','delete'),(182,'ui_fs_move','move')):
    button(85,y,330,f'exp text ( dvarString( "{v}" ) )',r,8,f'visible when ( dvarString( "{v}" ) != "" )')
text(199,0.375,'"ESC. Back to the game"',1,False,'0.8 0.8 0.8 1')
head='''// Freestyle for IW4x: the routes on the map of the level.
//
// ui_fs_r1 and on are where the routes start, ui_fs_p0 and on the dots along the
// one under the mouse, ui_fs_ps and ui_fs_pe its start and its finish. Each is
// one number, x * 2000 + y, in quarters of a unit from the top left of the map.
// _fs_map.gsc sets them all.
//
// ui_fs_list is the list that shows, ui_fs_n1 to n3 how many routes each has.
{
	menuDef
	{
		name "fs_map"
		rect 0 0 640 480 0 0
		focuscolor 1 1 1 1
		visible 1
		onESC
		{
			close self;
		}
		onClose
		{
			scriptMenuResponse "close";
		}
		execKey "m"
		{
			close self;
		}
'''+''.join(f'''		execKey "{k}"
		{{
			scriptMenuResponse "{r}";
		}}
''' for k,r in(('1','official'),('2','server'),('3','mine'),('0','delete'),('f','move')))
open(os.path.join(OUT, 'fs_map.menu'),'w',newline='\n').write(head+''.join(o)+'\t}\n}\n')
