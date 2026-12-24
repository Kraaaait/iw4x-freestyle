# Writes fs.menu and fs_bots.menu, the menu on action slot 1 and its bots page, and
# fs_fps.menu, which tells the server com_maxfps.
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "ui_mp", "scriptmenus")

def menu(name,title,about,rows,keys,info=()):
    h=36+16*(len(info)+len(rows)+1)+(8 if info else 0)+8; y0=int(240-h/2+36)
    o=[]
    def item(*l): o.append('\t\titemDef\n\t\t{\n'+''.join('\t\t\t'+x+'\n' for x in l)+'\t\t}\n')
    item('rect -600 -800 2000 2000 0 0','type 1','visible 1','action','{','\tclose self;','}')
    item(f'rect -4 -4 250 {h} 0 0','type 1','visible 1','action','{','}')
    item(f'rect -2 -2 254 {h+4} 1 1','style 3','decoration','border 1','borderSize 2','visible 1','forecolor 0.2 0.2 0.22 0.65','bordercolor 0.4 0.405 0.42 1','background "white"')
    item(f'rect 0 0 250 {h} 1 1','style 3','decoration','visible 1','forecolor 1 1 1 0.7','background "gradient_bottom"')
    item('rect 125 2 0 0 1 1','decoration','visible 1','textalign 5','textscale 0.4583','textstyle 6','textfont 1','forecolor 0.69 0.69 0.69 1',f'text "{title}"')
    y=36
    def row(t):
        nonlocal y
        item(f'rect 16 {y} 0 0 0 0','decoration','visible 1','textaligny 8','textscale 0.375','textstyle 3','textfont 1',t); y+=16
    for t,v in info: row(f'exp text ( "{t}: " + dvarString( "{v}" ) )')
    if info: y+=8
    for t in rows: row(f'text "{t}"')
    row('text "ESC. Exit"')
    k=''
    for key,resp,close in keys:
        k+=f'\t\texecKey "{key}"\n\t\t{{\n'+('\t\t\tsetLocalVarBool ui_fs_alone 1;\n' if resp=='options' else '')+f'\t\t\tscriptMenuResponse "{resp}";\n'+('\t\t\tclose self;\n' if close else '')+'\t\t}\n'
    t=f'''// Freestyle for IW4x: {about}
{{
	menuDef
	{{
		name "{name}"
		rect 6 {y0} 250 {h} 1 1
		style 1
		focuscolor 1 1 1 1
		popup
		visible 1
		onOpen
		{{
			setLocalVarInt ui_centerPopup 1;
			setDvar cl_bypassMouseInput 1;
			scriptMenuResponse "open";
		}}
		onClose
		{{
			play "mouse_click";
			setLocalVarInt ui_centerPopup 0;
			setDvar cl_bypassMouseInput 0;
		}}
		onESC
		{{
			close self;
		}}
{k}'''+''.join(o)+'\t}\n}\n'
    open(os.path.join(OUT, name + '.menu'),'w',newline='\n').write(t)
menu('fs','Freestyle','the menu, on action slot 1.',
 ['M. Pick a route on the map','1. Race this route','2. Record a route from here','3. Set practice spot here','4. Leave the route','5. Bots','6. Pick a class','7. Back to the usual weapons','O. Options'],
 [('m','map',1),('1','race',1),('2','record',1),('3','spot',1),('4','leave',1),('5','bots',1),('6','class',1),('7','usual',1),('o','options',1)],
 [('Route','ui_fs_route'),('Author time','ui_fs_author'),('Best','ui_fs_best'),('Yours','ui_fs_mine'),('Moves','ui_fs_moves')])
menu('fs_bots','Bots','the bots, from the menu.',
 ['1. Shotgun jump bot at the crosshair','2. Enemy bot at the crosshair','3. Remove the bot at the crosshair'],
 [('1','jumpbot',0),('2','enemybot',0),('3','removebot',0)])

# com_maxfps in whole milliseconds a frame, like frameTime() in _fs_rules.gsc
def fps(t):
    o=[t+'if ( dvarInt( "com_maxfps" ) <= 0 || dvarInt( "com_maxfps" ) > 500 )\n'+t+'{\n'+t+'\tscriptMenuResponse "fps1";\n'+t+'}\n']
    for m in range(2,21):
        low='' if m==20 else f' && dvarInt( "com_maxfps" ) > {1000//(m+1)}'
        o.append(t+f'if ( dvarInt( "com_maxfps" ) {"> 0 && dvarInt( " + chr(34) + "com_maxfps" + chr(34) + " ) " if m==20 else ""}<= {1000//m}{low} )\n'+t+'{\n'+t+f'\tscriptMenuResponse "fps{m}";\n'+t+'}\n')
    return ''.join(o)

open(os.path.join(OUT, 'fs_fps.menu'),'w',newline='\n').write("""// Freestyle for IW4x: tells the server com_maxfps, as milliseconds a frame, and
// closes again before anyone sees it. The game's own perk_display is like this.
{
	menuDef
	{
		name "fs_fps"
		rect 0 0 640 1 1 0
		onOpen
		{
"""+fps('\t\t\t')+"""			close self;
		}
	}
}
""")
