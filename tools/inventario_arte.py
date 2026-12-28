from pathlib import Path
import base64,csv,re,json,zipfile,collections,struct
root=Path(__file__).resolve().parents[1]
out=root/'docs/arte'
out.mkdir(exist_ok=True)
(out/'.gdignore').touch()
def read(p):return (root/p).read_text(encoding="utf-8")
def block(s,k):return s.split('const '+k+' := {',1)[1].split('\n}',1)[0]
cat=read('src/engine/catalog.gd')
def dic(k,src=cat):
 return {i:dict(re.findall(r'"(\w+)": "([^"]*)"',v)) for i,v in re.findall(r'^\s*"([\w]+)": \{([^\n]*)',block(src,k),re.M)}
J,B,S,E,D,H=[dic(k) for k in ['JOKERS','BUFFS','SPECIAL_CARDS','EVENTS','DECKS','BOSSES']]
R=dic('ROSTER',read('src/engine/rival.gd').replace('\n\t\t"bio"', ' "bio"'))
districts=dict(re.findall(r'"id": "(\w+)", "name": "([^"]+)"',read('src/engine/districts.gd')))
tr={r[0]:r[1] for r in csv.reader(read('i18n/strings.csv').splitlines()) if len(r)>1}
def name(d):return tr.get(d['name'],d['name'])
def desc(d):return d.get('desc',d.get('text',''))
suits=dict(H='Corazones',S='Picas',C='Tréboles',D='Diamantes',X='Palo oculto')
ranks=dict(J='Jota',Q='Reina',K='Rey',A='As')
rare=dict(common='Común',uncommon='Poco común',rare='Raro',legendary='Legendario',locked='Bloqueado',buff='Mejora')
groups={'board':'Mesa','elite':'Mesa difícil','boss':'Jefe','shop':'Tienda','event':'Evento','start':'Inicio','upgrade':'Mejora','mystery':'Misterio','card':'Carta','joker':'Comodín'}
items=[]
def add(group,title,key,path,size,note,kind='PNG',priority=2,ref=''):
 items.append([priority,kind,group,title,key,size,path,note,ref])
def dim(path):return ' × '.join(map(str,struct.unpack('>II',(root/path).read_bytes()[16:24])))
def png(path):
 p=Path(path); f=p.stem; folder=p.parent.name
 def a(g,n,note='',pr=2):add(g,n,f,path,dim(path),note,'PNG',pr,path)
 if path=='icon.png':return a('Identidad','Icono de SuperParia','Aplicación y ventana. Verificar a tamaño pequeño.',1)
 if folder=='menu':
  mode,layer=f.rsplit('_',1)
  return a('Menú · '+mode,{'front':'Primer plano','back':'Fondo'}[layer],'Conservar el margen para el paralaje.')
 if p.parent.parent.name=='logo':
  return a('Logotipo · '+folder,f,'Conservar la alineación con LogoData y la secuencia de fotogramas.')
 if folder=='cursor':return a('Interfaz · cursor',dict(point='Puntero',press='Pulsación',tap='Toque')[f],'Mantener el punto de contacto.')
 if folder=='districts':
  k,t=f.split('_')
  if k=='rival':
   d=R[t];return a('Rivales · '+districts[d['district']].title(),d['name'],d['style']+' · '+d['bio'],2)
  return a('Barrios · '+districts[k].title(),{'shop':'Interior de tienda','event':'Fondo de evento','map':'Mapa panorámico'}[t]+' · '+districts[k].title(),'Respetar el recorrido horizontal, los nodos y la franja del HUD.' if t=='map' else 'Dejar libre el centro para los paneles.',2)
 if folder=='map':return a('Mapa · nodos',groups[f],'Distinguir por silueta a 16 px.')
 if folder=='bosses':return a('Jefes',name(H[f]),desc(H[f])+' '+ ' '.join('También se usa para '+name(d)+'.' for d in H.values() if d.get('icon')==f),1)
 if folder=='events':return a('Eventos',name(E[f]),desc(E[f]))
 if folder=='figures':return a('Clásica · figuras',ranks[f[1]]+' de '+suits[f[0]].lower(),'Retrato de doble cabeza. El índice se añade por código.',1)
 if folder in ('suits','suits4'):
  s,t=f.split('_')
  return a('Palos · '+('4 colores' if folder=='suits4' else 'estándar'),suits[s]+' · '+{'5':'índice','7':'símbolo de carta','11':'símbolo grande','ace':'emblema del as'}[t],'Conservar el contorno al cambiar de paleta.',1)
 if folder=='icons' and p.parent.parent.name=='jokers':
  d=(J|B)[f];return a('Comodines · iconos' if f in J else 'Mejoras · iconos',name(d),desc(d)+' Se reutiliza en la modalidad ilustrada.',1)
 if f.startswith(('special_','badge_')):
  k=f.split('_',1)[1];d=S[k]
  g='Insignias' if folder=='icons' else ('Ilustrada · marcos' if folder=='square' else 'Clásica · marcos')
  return a(g,name(d),desc(d)+(' Legible a 9 px.' if folder=='icons' else 'Superposición con el centro transparente.'),2)
 if folder=='icons':return a('Interfaz · partida','Ficha' if f=='chip' else 'Cronómetro','Recurso histórico sin uso en la economía actual.' if f=='chip' else 'Tira horizontal de 8 fotogramas de 11 × 12 px. Conservar el orden.',1)
 if folder=='cards':
  if f.startswith('back_'):
   d=D[f[5:]];return a('Mazos','Dorso · '+name(d),desc(d)+' Selector y colección.')
  return a('Clásica · bases','Cara neutra' if f=='card_front' else 'Dorso común','Base compartida durante la partida. No incluir valores ni palos.',1)
 if folder=='jokers':
  if f in ['locked','buff','joker_bg']:return a('Comodines · bases',dict(locked='Carta bloqueada',buff='Base de mejora',joker_bg='Fondo de comodín')[f],'Reservar el centro para el icono.',1)
  t,k=f.split('_')
  return a('Comodines · bases',('Borde · ' if t=='border' else 'Marco alternativo · ')+rare[k],'Superpuesto al arte completo.' if t=='border' else 'Revisar antes de producir. La vista actual usa fondo y borde separados.',1 if t=='border' else 3)
 if folder=='placeholder':return a('Referencia','Paleta · '+('muestrario' if f.endswith('swatch') else 'textura'),'Referencia de color. Conservar el orden.',3)
 if folder=='ui':return a('Interfaz · paneles',dict(panel='Panel',button_normal='Botón · reposo',button_hover='Botón · foco',button_pressed='Botón · pulsado',button_disabled='Botón · inactivo')[f],'Nueve cortes. Margen de '+('6' if f=='panel' else '4')+' px.',1)
 if folder=='studio':
  if f.startswith('logo_'):
   i=int(f[-2:]);return a('Estudio · introducción',f'Chafatronics · {i+1:02} · ' + 'CHAFATRONICS'[i],'Letra independiente. Conservar los márgenes de la secuencia.',3)
  return a('Estudio · archivo',dict(tv_off='Televisor apagado',tv_on='Televisor encendido',wordmark='Firma tipográfica')[f],'Revisar uso. La introducción actual anima letras sueltas.',3)
 if folder=='square':
  if f=='back':return a('Ilustrada · bases','Dorso ilustrado','Dorso común.',1)
  t,k=f.split('_',1)
  if t=='boost':return a('Ilustrada · mejoras','Ficha · '+rare[k],'Marcar rareza y reservar espacio para icono.',2)
  if t=='motif':
   v,s=k.split('_');return a('Ilustrada · '+suits[s],ranks.get(v,v)+' · '+suits[s],'Motivo central en (9, 10). '+('Ocultar cualquier pista del palo.' if s=='X' else 'Distinguir valor y familia.'),2)
  return a('Ilustrada · bases',{'pip':'Índice','face':'Cara'}[t]+' · '+suits[k],'Se combina con el motivo central.',1)
 raise ValueError(path)
paths=['icon.png']+[p.relative_to(root).as_posix() for p in sorted((root/'assets').rglob('*.png'))]
for path in paths:png(path)
print(len(paths),len(items),len(J),len(B),len(S),len(H),len(R))
ph='assets/art/placeholder/'
for k,d in H.items():
 if 'icon' in d:
  add('Jefes',name(d),k,ph+'bosses/'+k+'.png','30 × 26',desc(d)+' Comparte icono con '+name(H[d['icon']])+'. Al integrar, retirar la referencia compartida en Catalog.BOSSES.','Nuevo',1,ph+'bosses/'+d['icon']+'.png')
for k,d in J.items():
 target=ph+'jokers/art/'+k+'.png'
 if not (root/target).exists():
  add('Comodines · ilustración completa',name(d),k,target,'48 × 64',rare[d['rarity']]+' · '+desc(d)+' El juego superpone el borde. Conservar también el icono para la vista cuadrada.','Opcional',2,ph+'jokers/icons/'+k+'.png')
for k,label,b in [('eye','Ojo','lantern'),('ice','Hielo','frozen'),('shield','Escudo','shield'),('magnet','Imán','magnet'),('bolt','Rayo','bolt'),('rewind','Rebobinar','rewind'),('hold','Reserva de tienda','chest')]:
 ref=ph+'icons/badge_'+b+'.png'
 add('Objetos y reserva',label,k,ref,'9 × 9','Usa la insignia de '+name(S[b])+'. Separarla solo si se necesita una silueta específica.','Compartido',2,ref)
def code(g,n,k,path,size='Variable',note='Se genera en Godot. Acordar la integración antes de exportar.',pr=3):
 add(g,n,k,path,size,note,'Código',pr)
avatar='src/ui/avatar.gd';av=read(avatar)
for i,n in enumerate(re.findall(r'\{"name": "([^"]+)"',av)):
 code('Avatar · personajes',n,'preset_'+str(i),avatar,'48 × 48','Retrato modular y personaje de mapa de 12 × 20 px.',2)
def strings(s):return dict(re.findall(r'"(\w+)": "([^"]+)"',s))
parts=strings(block(av,'PART_NAMES'));opts=strings(block(av,'OPTION_NAMES'))
for k,line in re.findall(r'"(\w+)": (.*)',block(av,'PARTS')):
 choices=re.findall(r'"(\w+)"',line)
 for x in choices or [line.rstrip(',')]:
  if x=='none':continue
  code('Avatar · capas',parts[k]+' · '+opts.get(x,'paleta'),k+'_'+x,avatar,'48 × 48','Capa modular. Mantener el anclaje en todas las combinaciones.' if choices else 'Cambios de color del mismo dibujo.')
code('Avatar · mapa','Caminata e inactividad','walker',avatar,'12 × 20','Conservar los rasgos del retrato al reducirlo.')
code('Menú','Ilustración por modo','picture','src/ui/mode_picture.gd','280 × 188','Dos capas con margen y animaciones por código.')
code('Personajes','Gestos en la mesa','fighter','src/ui/fighter.gd')
code('Personajes','Reparto de jefes','cast','src/ui/cast.gd')
code('Mesa 3D','Esfera del Gran Crupier','sphere','src/cards/sphere_table.gd')
for k,n in dict(gear='Opciones',exit='Salir',left='Anterior',right='Siguiente').items():code('Interfaz · controles',n,k,'src/ui/icon_button.gd','26 × 26' if k in ['gear','exit'] else '28 × 32')
for key,g,path in [('META_UPGRADES','Mejoras permanentes','scenes/meta/upgrades.gd'),('EDITIONS','Ediciones · cartas','src/cards/card_view.gd'),('JOKER_EDITIONS','Ediciones · comodines','src/ui/joker_view.gd')]:
 for k,d in dic(key).items():code(g,name(d),k,path,note=desc(d))
for k,d in dic('ACHIEVEMENTS').items():
 add('Logros',name(d),k,'src/engine/catalog.gd','Por definir',desc(d)+' Concepto opcional. No hay PNG individual en el proyecto.','Opcional',3)
for i,n in enumerate(['Acierto','GREAT','COOL','CRAZY','MANIAC','INSANE','SEER','GODLIKE'],1):
 code('Combos',f'×{i} · {n}','combo_'+str(i),'src/ui/combo_impact.gd',note=('Impacto y vibración sin rótulo.' if i==1 else 'Rótulo dinámico, degradado y destello.' if i<8 else 'Remate. Letras, rayos, onda expansiva y eco. Ver también combo_text.gd.'),pr=2)
for k in dic('DESIGNS',read('src/ui/logo_data.gd')):
 code('Identidad · Super Paria',k,k,'src/ui/logos.gd',note='Animación por piezas de LogoData.')
for k,n in [('table','Mesa y tapete'),('rail','Canto de mesa'),('card','Volumen y papel de carta'),('light','Luz del combo'),('shadow','Sombras de contacto')]:
 code('Mesa 2.5D',n,k,'src/cards/table_3d.gd',note='Material o geometría en tiempo real. Validar con inclinación e iluminación.',pr=2)
for p in sorted((root/'src').rglob('*.gdshader')):
 code('Materiales y efectos',p.stem.replace('_',' ').capitalize(),p.stem,p.relative_to(root).as_posix())
for g,names in [('Patrones','Rombos|Anillos|Rayas|Tablero|Ondas|Espiral|Plasma|Túnel|Rayos|Cuadrados concéntricos|Zigzag|Lunares|Panal|Remolino|Cuadrícula ondulada'),('Distorsiones','Horizontal|Entrelazada|Vertical|Bamboleo|Remolino central|Entrelazada vertical')]:
 for i,n in enumerate(names.split('|')):code('Fondos · '+g,n,str(i),'src/ui/battle_background.gdshader','640 × 360')
bg='src/ui/battle_background.gd'
for k in dic('FAMILIES',read(bg)):code('Fondos · escenas',k.capitalize(),k,bg,'640 × 360','Combinación de patrones y paletas.')
for k,v in re.findall(r'"(\w+)": \[([^\]]+)\]',block(read(bg),'PALETTES')):code('Fondos · paletas',k.capitalize(),k,bg,'4 tonos',v.replace('"',''))
for n,k,p in [('Ayudas del tutorial','tutorial','src/ui/tutorial.gd'),('Información contextual','popup','src/ui/info_popup.gd'),('Torre y tejado','tower','scenes/run/map.gd'),('Cielo y paisaje','sky','scenes/run/map.gd'),('Rutas y selección','links','scenes/run/map.gd'),('Progreso de mesa','goal','scenes/game/game_screen.gd'),('Vuelo de gemas','gem','src/ui/reward_flight.gd'),('Partículas de acierto','burst','src/ui/ui.gd')]:
 code('Interfaz · efectos',n,k,p)
for s in 'HSDC':
 for v in ['A',*map(str,range(2,11)),'J','Q','K']:
  add('Baraja · '+suits[s],ranks.get(v,v)+' de '+suits[s].lower(),v+s,'src/cards/card_view.gd','48 × 64','Control de lectura de la carta montada. Se compone con cara, índice, palos o figura. No entregar otra imagen.','Montaje',3)
for p in sorted((root/'assets/fonts').glob('*.ttf')):
 add('Tipografías',p.stem,p.stem,p.relative_to(root).as_posix(),'TTF','Fuente existente con licencia OFL. Revisar acentos y símbolos.','Fuente',3)
items.sort(key=lambda r:(r[0],r[1]!='Nuevo',r[2],r[3]))
print(collections.Counter(r[1] for r in items),len(items))
cols=['Prioridad','Tipo','Familia','Nombre','ID','Tamaño px','Ruta o destino','Indicaciones','Referencia','Estado','Responsable','Notas']
def status(r):return {'PNG':'Revisar','Nuevo':'Pendiente','Opcional':'Por decidir','Compartido':'Reutilizado','Código':'Referencia','Montaje':'Validar','Fuente':'Referencia'}[r[1]]
for r in items:
 r[0]='P'+str(r[0]);r.extend([status(r),'',''])
assert len({r[6] for r in items if r[1]=='PNG'})==len(paths)
assert all((root/r[8]).exists() for r in items if r[8])
assert all((root/r[6]).exists() for r in items if r[1] not in ('Nuevo','Opcional'))
assert all(len(r)==len(cols) and r[3] and r[4] for r in items)
with (out/'Inventario.csv').open('w',encoding='utf-8-sig',newline='') as f:
 w=csv.writer(f,delimiter=';',lineterminator='\n');w.writerow(cols);w.writerows(items)
images={p:'data:image/png;base64,'+base64.b64encode((root/p).read_bytes()).decode() for p in paths}
html="""<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>SuperParia · Inventario de arte</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#130f21;color:#fff4db;font:15px/1.48 system-ui,sans-serif}main,header,nav{padding:18px 5vw}header{background:#28183d;border-top:6px solid #ffcc4d}h1{font-size:clamp(28px,4vw,48px);letter-spacing:-.05em;line-height:1.05;margin:12px 0}b,summary{color:#ffce60}h2{font-size:21px;margin:6px 0 16px}p{margin:10px 0;max-width:95ch}summary{cursor:pointer}nav{background:#1d162e;display:flex;flex-wrap:wrap;gap:8px;align-items:center;position:sticky;top:0;z-index:2;box-shadow:0 6px 12px #100a2077}button,select,input{font:inherit;background:#35294a;padding:8px;border:1px solid #615073;border-radius:6px;color:#fff4db;max-width:100%}button{background:#ffcf61;color:#201331;font-weight:700;cursor:pointer}button:focus,input:focus,select:focus{outline:2px solid #8af0c8}#q{flex:1;min-width:145px}#cards{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,295px),1fr));gap:16px}article{display:flex;flex-direction:column;border:1px solid #443555;border-radius:12px;overflow:hidden;padding:15px;background:#231b34;min-width:0}article p{font-size:14px;color:#ddd4e9}article h3{margin:10px 0 2px;font-size:19px;line-height:1.25}small{color:#8af0c8;font-size:12px;font-weight:650}code{font:12px/1.45 monospace;overflow-wrap:anywhere;color:#cbc0df}a,figure{height:144px;display:grid;place-items:center;margin:10px 0;background:repeating-conic-gradient(#433852 0 25%,#393049 0 50%) 0/24px 24px;border-radius:6px;color:#fed479;text-decoration:none}img{image-rendering:pixelated;max-width:96%;max-height:136px;object-fit:contain}footer{margin-top:auto;display:grid;gap:7px;grid-template-columns:1fr 1fr}footer>*{width:100%;min-width:0;font-size:13px}footer input:last-child{grid-column:span 2}#count{color:#8af0c8}strong{color:#ffcf61}#more{margin:22px auto;display:block}#more[hidden]{display:none}@media(max-width:780px){nav{position:static}select{max-width:45%}}@media print{body,article{background:white;color:black}nav,button,footer{display:none}article{break-inside:avoid}code,small,article p{color:#333}}
</style>
<header><b>SUPERPARIA　/　ARTE Y PRODUCCIÓN</b><h1>Inventario visual</h1>
<p>__COUNTS__</p>
<details open><summary>Cómo empezar</summary>
<p><strong>P1</strong> · Probar primero una cara, un dorso, una figura y un comodín. Resolver los siete jefes compartidos. <strong>P2</strong> · Completar familias, barrios y personajes. <strong>P3</strong> · Revisar variantes y referencias. El orden es orientativo.</p>
<p><strong>PNG</strong> indica un archivo existente. <strong>Nuevo</strong> propone un icono propio para un jefe. <strong>Opcional</strong> incluye ilustraciones completas y logros. Las vistas de código, los montajes, las fuentes y los usos compartidos sirven para revisar el conjunto. Las miniaturas de piezas nuevas y opcionales muestran su referencia actual.</p>
<p>Trabajar a tamaño nativo sobre una base de 640 × 360. Conservar transparencia, dimensiones, mayúsculas y nombres. Comprobar la lectura al 100 %. Contorno tinta de 1 px, luz superior izquierda y textos traducibles separados. Las rutas parten de la raíz del proyecto.</p>
</details><p>Haz clic en una miniatura para descargar su PNG de referencia. Los cambios se guardan en este navegador si admite almacenamiento local. <strong>Exporta el CSV completo para compartir o conservar el avance.</strong></p></header>
<nav><input id="q" placeholder="Nombre, ID, ruta o efecto" aria-label="Buscar"><select id="type"></select><select id="family"></select><select id="pr"></select><select id="state"></select><button id="save">Exportar CSV</button></nav>
<main><h2 id="count"></h2><section id="cards"></section><button id="more">Ver más</button></main>
<script>
const [cols,rows,images]=__DATA__;
const $=s=>document.getElementById(s), norm=s=>s.toLowerCase().normalize('NFD').replace(/[\\u0300-\\u036f]/g,'');
const id=r=>'superparia.art.'+[r[1],r[2],r[4]].join('/');
const statuses=[...new Set([...rows.map(r=>r[9]),'En curso','En revisión','Aprobado','Integrado','Descartado'])];
for(const r of rows){try{let v=JSON.parse(localStorage.getItem(id(r)));if(v)r.splice(9,3,...v)}catch{}}
function options(el,values,label){if(label){el.add(new Option(label,''));el.setAttribute('aria-label',label)}for(let v of values)el.add(new Option(v,v))}
for(const [el,i,n] of [['type',1,'Todos los tipos'],['family',2,'Todas las familias'],['pr',0,'Prioridad'],['state',9,'Estado']])options($(el),i==9?statuses:[...new Set(rows.map(r=>r[i]))].sort(),n);
function node(parent,tag,text){let e=document.createElement(tag);e.textContent=text||'';parent.append(e);return e}
let max=60;
function render(){
let found=rows.filter(r=>[['type',1],['family',2],['pr',0],['state',9]].every(([e,i])=>!$(e).value||$(e).value==r[i])&&norm(r.join(' ')).includes(norm($('q').value)));
$('count').textContent=found.length+' de '+rows.length+' registros';$('cards').replaceChildren();$('more').hidden=found.length<=max;
for(let r of found.slice(0,max)){
let a=node($('cards'),'article');node(a,'small',r[0]+'　/　'+r[1]+'　/　'+r[2]);
if(r[8]){let l=node(a,'a');l.href=images[r[8]];l.download=r[8].split('/').pop();let img=node(l,'img');img.src=l.href;img.alt=r[3];img.onload=()=>img.width=img.naturalWidth*Math.max(1,Math.floor(Math.min(128/img.naturalHeight,270/img.naturalWidth)))}else node(a,'figure',r[1]);
node(a,'h3',r[3]);node(a,'small',r[4]+'　·　'+r[5]+(/^[0-9]/.test(r[5])?' px':''));node(a,'code',r[6]);node(a,'p',r[7]);
let f=node(a,'footer');for(let i=9;i<=11;i++){let e=node(f,i==9?'select':'input');if(i==9)options(e,statuses);e.placeholder=cols[i];e.setAttribute('aria-label',cols[i]+' '+r[3]);e.value=r[i];e.oninput=()=>{r[i]=e.value;try{localStorage.setItem(id(r),JSON.stringify(r.slice(9)))}catch{}}}
}}
$('save').onclick=()=>{let data=[cols,...rows].map(r=>r.map((v,i)=>{if(i>9&&/^[=+@-]/.test(v))v="'"+v;return '"'+v.replaceAll('"','""')+'"'}).join(';')).join('\\r\\n');let a=document.createElement('a');a.href=URL.createObjectURL(new Blob(['\\ufeff',data],{type:'text/csv;charset=utf-8'}));a.download='SuperParia_avance.csv';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),2000)};
$('more').onclick=()=>{max+=60;render()};document.querySelector('nav').oninput=()=>{max=60;render()};render()
</script></html>"""
counts=collections.Counter(r[1] for r in items)
html=html.replace('__COUNTS__',f'{len(items)} registros · {len(paths)} PNG existentes · {counts["Nuevo"]} iconos nuevos propuestos · {counts["Opcional"]} conceptos opcionales.').replace('__DATA__',json.dumps([cols,items,images],ensure_ascii=False).replace('</','<\\/'))
(out/'Catalogo.html').write_text(html,encoding='utf8',newline='\n')
with zipfile.ZipFile(out/'SuperParia_Arte.zip','w',zipfile.ZIP_DEFLATED) as z:
 for file in ['Catalogo.html','Inventario.csv']:z.write(out/file,file)
 for p in paths:z.write(root/p,'Referencias/'+p)
 for p in (root/'docs/img').rglob('*.png'):z.write(p,'Guia/img/'+p.relative_to(root/'docs/img').as_posix())
 z.write(root/'docs/GUIA_VISUAL.md','Guia/GUIA_VISUAL.md')
 z.writestr('LEEME.txt','Abre Catalogo.html en el navegador. Inventario.csv contiene la misma lista para Excel o LibreOffice (UTF-8, separador de punto y coma). Referencias conserva las rutas y los PNG originales. Las capturas son históricas. Para tamaños, nombres y recuentos utiliza el catálogo. Conserva los archivos editables aparte y entrega los PNG por carpetas. Los códigos de prioridad son una propuesta de trabajo.')

