# SuperParia: guía visual (pixel art)

Versión 0.1, paso 1 de la migración a Godot. Todo el arte actual es **placeholder**,
generado por `tools/gen_placeholders.py`; esta guía fija las reglas para que el arte
definitivo encaje sin tocar código.

![Menú principal](img/menu.png)

## Dirección: "casino psicodélico de medianoche"

- Las cartas son lo único claro y limpio de la pantalla (crema con contorno tinta);
  el resto vive en morados profundos con acentos neón, como un casino nocturno.
- El logo tiene 14 diseños en pixel art con letras propias y sale uno al azar en cada
  arranque; el principal, y el del icono, es **la pegatina** (`tools/gen_logo.py`,
  `src/ui/logos.gd`). Todos caben en 289 × 138.
- Del juego web se conserva la firma visual: **el marco blanco grueso**. Aquí es el
  panel 9-slice crema con contorno tinta (`ui/panel.png`) que envuelve cada pantalla.
- Los fondos son psicodélicos y animados (patrón, distorsión por filas y ciclo de
  paleta), herederos de los fondos de batalla, pero **propios**: no se usa la ROM.
- Movimiento con peso: rebotes, *squash* al voltear, shake en combos. Nada se mueve
  a medias píxeles (snap activado).

## Reglas técnicas

| Regla | Valor |
| --- | --- |
| Resolución base | 640 × 360, escalado entero (×2 = 1280×720, ×3 = 1920×1080) |
| Filtro de texturas | Nearest en todo el proyecto |
| Snap | Transformaciones y vértices 2D al píxel |
| Renderer | Compatibility (OpenGL 3 / WebGL 2: sirve también para web y móvil) |
| Colores | Solo los 20 de la paleta (`src/autoload/palette.gd`) |
| Contornos | 1 px color `ink`, nunca negro puro |
| Luz | De arriba a la izquierda: brillo arriba, sombra abajo/derecha |
| Esquinas | Recortadas en escalera de 2 px (3 px en paneles) |

## Paleta "SuperParia 24"

![Paleta](img/paleta.png)

| Nombre | Hex | Uso principal |
| --- | --- | --- |
| ink | `#140b1f` | Contornos, texto oscuro, palos ♠ ♣ |
| night | `#261236` | Fondo de paneles |
| plum | `#43185a` | Dorso de carta, fondos |
| violet | `#6e2f8a` | Patrones de fondo, figuras ♠ |
| orchid | `#a74fb0` | Acento ♠ |
| magenta | `#e0468f` | Botones, sombra del título, comodines raros |
| pink | `#ff86b0` | Hover, acento ♥ |
| red | `#d9363e` | Palos ♥ ♦, aviso de tiempo |
| orange | `#f2853a` | Acento ♦, carta Bomb |
| gold | `#ffcc4d` | Título, fichas, carta Gold |
| cream | `#fff3d9` | Cara de carta, marco, texto claro |
| parchment | `#e8d3a8` | Sombra de la carta |
| stone | `#8b8579` | Deshabilitado, "piedra" del logo |
| skin | `#f0b089` | Caras de las figuras |
| brown | `#7a4632` | Pelo y barbas |
| teal | `#22b5a5` | Acento ♣, comodines comunes |
| mint | `#8af0c8` | Acento ♣ claro |
| cyan | `#6fd6ff` | Carta Glass, combos |
| blue | `#3d5ad6` | Comodines poco comunes |
| navy | `#1c2466` | Reserva para fondos fríos |
| maroon | `#8a1c3c` | Sombra de rojos y magentas |
| dusk | `#3d2a52` | Brillo de los palos negros, acero |
| amber | `#c9762a` | Sombra del oro y de la piel |
| sky | `#c4f0ff` | Brillo de cristal y hielo (Glass, Frozen) |

Desde la v0.3 el generador sombrea solo (`polish()`): sombra abajo/derecha con el color
de `SHADE`, brillo arriba/izquierda con `LIGHT` y contorno tinta.

Cada palo tiene una pareja de acento (oscuro, claro) que usan sus figuras e insignias:
♥ magenta/pink, ♦ orange/gold, ♠ violet/orchid, ♣ teal/mint.

## Tipografía

| Uso | Fuente | Tamaños | Licencia |
| --- | --- | --- | --- |
| Titulares, nombres de combo, números grandes | Jersey 10 | múltiplos de 20 (20, 40, 80) | OFL |
| Texto, botones, HUD | Silkscreen | 8 (y 16 para destacar) | OFL |

Las dos fuentes se dibujan sin antialias. Sustituyen a Bebas Neue manteniendo el tono
condensado y arcade.

## Tamaños de los assets

![Placeholders](img/placeholders.png)

| Asset | Tamaño | Archivo |
| --- | --- | --- |
| Carta (cara y dorso) | 48 × 64 | `cards/card_front.png`, `cards/card_back.png` |
| Figura J/Q/K (doble cabeza) | 30 × 51 | `figures/{palo}{J,Q,K}.png` (12), dibujadas píxel a píxel en `tools/portraits.py` |
| Emblema del as | 34 × 34 | `suits/{palo}_ace.png` |
| Marco de carta especial | 48 × 64 | `cards/special_{tipo}.png` (7) |
| Palo pequeño (índice) | 5 × 5 | `suits/{palo}_5.png` |
| Pip | 7 × 7 | `suits/{palo}_7.png` |
| Palo grande | 11 × 11 | `suits/{palo}_11.png` |
| Comodín (marco por rareza) | 48 × 64 | `jokers/joker_{common,uncommon,rare}.png` |
| Insignia de carta especial | 9 × 9 | `icons/badge_{gold,glass,clock,bomb}.png` |
| Ficha | 9 × 9 | `icons/chip.png` |
| Cronómetro (8 frames) | 11 × 12 cada uno | `icons/clock_strip.png` |
| Panel 9-slice (marco) | 24 × 24, márgenes 6 | `ui/panel.png` |
| Botón 9-slice (4 estados) | 16 × 16, márgenes 4 | `ui/button_{normal,hover,pressed,disabled}.png` |

Todo está en `assets/art/placeholder/`. Para poner arte definitivo basta con sustituir
un PNG por otro del mismo nombre y tamaño.

## Cartas

![Las 52 cartas, especiales y comodines](img/galeria.png)

- Como en la versión Angular, las cartas **se componen por código** (`src/cards/card_view.gd`):
  cara + índice + pips en rejilla 3 × 5 (las de la mitad inferior invertidas) +
  retrato en J/Q/K + palo grande en el as.
- Cartas especiales: borde interior de 1 px del color del tipo + insignia arriba a la
  derecha (Gold dorado, Glass cian, Clock crema, Bomb naranja).
- Comodines: marco del color de su rareza (teal, blue, magenta) y 1–3 gemas; la ventana
  central es para su icono.
- Hover: la carta sube 2 px y deja una sombra tinta debajo. Volteo: *squash* horizontal de 0,16 s.

## Pantallas (objetivo)

| Pantalla | Composición |
| --- | --- |
| Partida | Tablero 4 × 4 centrado (210 × 274 px), HUD arriba, comodines a la izquierda, combo a la derecha |
| Hall | Panel ancho con pestañas TIENDA / MAZO / COMODINES y pie fijo de acciones |
| Elegir comodín o mejora | 3 cartas grandes que entran escalonadas |
| Resumen | Panel con recuento animado, número a número |

## Pantalla de título

`scenes/title.tscn` va entre la intro de Chafatronics y el menú: tres pasadas de cámara
al azar sobre el logo (`title.gd`), caída con estallido y destello blanco (respeta «Destellos» y
«Vibración de pantalla» de Opciones) y «PULSA START». Capturas: `tests/title_tour.tscn`.

## Pendiente para el arte definitivo

- Iconos de los 15 comodines, 8 mejoras y 5 jefes.
- Fondos animados propios por ante y por jefe (paso 4).
- Diseño propio de figuras: los retratos actuales son solo de relleno.

## Pantallas actuales

| | |
| --- | --- |
| ![](img/pantallas/02_arcade_combo.png) | ![](img/pantallas/03_hall_shop.png) |
| ![](img/pantallas/06_boss_intro.png) | ![](img/pantallas/08_picker.png) |
| ![](img/pantallas/09_summary.png) | ![](img/pantallas/11_time_up.png) |

Fondos por contexto (`BattleBackground.PRESETS`): menú morado, ante 1 azul/teal,
ante 2 orquídea, ante 3 ámbar, jefe rojo, Zen menta lento, victoria dorada y derrota
apagada. Cambian con una onda de 1,4 s, como la entrada a combate.
