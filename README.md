# SuperParia Combate

Versión de prueba, separada del juego principal. En el modo Run, cada pareja lanza el efecto de su carta contra un enemigo. Arcade, Zen y Versus siguen igual, y guarda la partida en su propia carpeta (`SuperPariaCombate`).

- **Palos:** ♠ daño, ♥ cura, ♣ escudo, ♦ fuego (2 por segundo, atraviesa el escudo). El número es la fuerza.
- **Figuras:** la J retrasa 3 s al enemigo, la Q enseña una pareja, la K vale 15 y el as vale 4 por cada pareja de la racha.
- **Racha:** cada pareja seguida suma un 25 %. Fallar la corta y adelanta 1 s al enemigo.
- **Run:** cuatro mazos y nueve enemigos. Tras cada victoria eliges una carta y antes de cada jefe hay tienda.
- **Números:** mazos, enemigos y precios están al principio de `src/combat/combat_run.gd`; las reglas, en `src/combat/battle.gd`; las pantallas, en `scenes/combat/`.
- **Prueba:** `godot --headless --fixed-fps 60 --path . -s res://tests/combat.gd` juega una run entera (`DECK=wall` para otro mazo).

---

# SuperParia · Godot 4.7

Juego de memoria en pixel art con partidas rápidas, campaña roguelite y duelos por red. El repositorio contiene el juego de Godot en la raíz y el servicio opcional de puntuaciones en `server/leaderboard/`.

## Empezar

1. Abre Godot 4.7 estándar (probado con 4.7.2), importa el [proyecto de la raíz](project.godot) y espera a que termine la importación.
2. Pulsa **F5**. La intro de Chafatronics da paso al título y al menú.
3. Para aprender las reglas, elige **Run** y sigue el tutorial. Para practicar sin reloj, elige **Zen**.

| Modo | Objetivo |
|---|---|
| Arcade | Encadena parejas antes de que se agote el tiempo. Elige el tamaño de la mesa. |
| Run | Recorre cinco barrios, gestiona el tiempo y las gemas y alcanza el mínimo de cada mesa. |
| Zen | Practica a tu ritmo. |
| Versus | Crea una partida o únete por IP desde otro equipo. |

En **Colección** puedes consultar comodines, cartas, mejoras, jefes y logros. El catálogo incluye 30 comodines, 32 cartas especiales entre ambos estilos y 18 jefes. Consulta [Catalog](src/engine/catalog.gd) para ver los efectos y las condiciones de desbloqueo.

## Controles

| Dispositivo | Seleccionar y aceptar | Cancelar o pausar |
|---|---|---|
| Ratón | Clic izquierdo | Clic derecho |
| Teclado en el menú | Flechas e Intro | Esc |
| Mando | Stick o cruceta para mover el puntero y A para aceptar | B o Start |
| Pantalla táctil | Toca un modo para verlo y vuelve a tocar para entrar | Volver o botón Atrás de Android |

En el hall puedes cancelar una quema o volver al menú guardando la partida. En el resumen, el clic izquierdo acelera el recuento.

## Versus en red

En dos equipos con la misma versión, abre Versus. Un jugador crea la sala y el otro introduce la IP del anfitrión. Cuando ambos estén conectados, el anfitrión inicia la partida. Para probar en la misma red, utiliza la IP local y comprueba la conectividad UDP en el puerto 24680. El transporte es ENet (`Net.PROTOCOL` 1). La pantalla VS de la campaña presenta al rival de una mesa y funciona sin conexión.

## Guías

- [Desarrollo, Git, pruebas y exportación](docs/DESARROLLO.md)
- [Guía visual](docs/GUIA_VISUAL.md) · [Inventario de arte](docs/arte/Inventario.csv) · [Catálogo para abrir en el navegador](docs/arte/Catalogo.html)
- [Steam, logros y clasificaciones de Run](docs/STEAM.md)
- [Servidor opcional de récords de Arcade y Run](server/leaderboard/README.md)

## Guardado de partidas

**Continuar** recupera la partida desde el mapa, la tienda, una elección o el inicio de la mesa.
En la diaria solo se guarda entre mesas. Abandonar una mesa diaria consume el intento.
Hay una ranura por versión (`user://run.bin` o `user://run_demo.bin`) con respaldo `.bak`.

## Menú principal

Botones a la izquierda (`ModeButton`) y, a la derecha, la imagen del modo señalado (`ModePicture`) con su
nombre y una frase. Al pasar por cada botón cambian la imagen y el fondo (`LOOKS` en `main_menu.gd`). Con
el dedo, el primer toque señala y el segundo (o el botón ENTRAR/JUGAR) entra. Con teclado, flechas e Intro.

- Arte: `python3 tools/gen_menu_art.py` escribe dos capas por modo en `assets/art/menu/` (296x204; se ven
  280x188 y el resto es margen para el parallax). Lo animado se dibuja en `mode_picture.gd`.
- Capturas y comprobación de ratón, teclado y toques: `res://tests/menu_tour.tscn -- carpeta`
  (`SP_MOBILE=1` para móvil, `SHOTS_RUN=1` con una run guardada, `SHOTS_LOCALE=en` en inglés).

## Modalidad ILUSTRADA (cartas cuadradas)

Al elegir RUN, ARCADE, ZEN o VERSUS en el menú, los botones de la izquierda pasan a ser
**CLASICA** e **ILUSTRADA** (y en Arcade, después, el tamaño de mesa: 4x4, 5x4, 6x4 o 6x5, cada uno
con su tiempo). Clic derecho, Esc o VOLVER vuelve un paso atrás. La elección se guarda en `settings.cfg`;
la run en curso guarda la suya en `RoguelikeRun.style`.

- **Cartas cuadradas de 44 x 44 con dibujos**: cada valor es un dibujo (A estrella, 2 cerezas, 3 seta,
  4 llave, 5 pez, 6 luna, 7 herradura, 8 ojo, 9 gema, 10 calavera, J gato, Q fantasma, K corona) y cada
  palo una familia de color (♥ rojo, ♦ naranja, ♠ azul, ♣ verde azulado). Los palos siguen siendo los
  mismos, así que todas las reglas, jefes y textos valen igual. Al ser cuadradas, el 6x5 de la barrio 5
  cabe sin encoger.
- **Boosts en vez de comodines** (modo Run): mismos efectos, pero son fichas octogonales con el icono
  (el color del anillo marca la rareza), no cartas. Ocupan menos y dejan más sitio a la mesa.
- **Construir el mazo**: la tienda ofrece una carta más y hay 25 cartas de efecto propias (además de las 7
  clásicas) pensadas para combinar entre sí: por palo (Hoguera), por valor (Escalera, Calderilla, Corte),
  por combo (Estrella, Turbo, Megáfono, Semilla), por cartas de efecto (Coleccionista, Eco, Catalizador),
  por ediciones (Prisma, Holograma), por tiempo (Arena dorada, Remanso, Rebobinar), por fallos (Rencor,
  Precisión, Escudo) y de mesa (Rayo, Linterna, Imán, Dado, Cofre, Tragaperras). Diez se desbloquean con
  hitos (`Catalog.UNLOCKS`). Las ediciones valen para cartas normales y de efecto.
- Arte: `python3 tools/gen_square_cards.py` (escribe `assets/art/square/`). Hoja de contacto en
  `docs/img/cartas_ilustradas.png`. Capturas: `res://tests/square_tour.tscn`.

## Puntos mínimos por mesa

El objetivo base es el número de parejas de todas las oleadas multiplicado por **5.500 + 1.650 × (barrio − 1)**. Una mesa de ocho parejas en el primer barrio parte de 44.000 puntos. `RoguelikeRun.board_target()` aplica un factor según el encuentro.

| Encuentro | Factor |
|---|---|
| Rival | El valor `target` de su ficha |
| Mesa difícil | ×1,05 |
| Jefe ordinario | ×1,10 |
| El Sabueso | ×0,90 |
| El Gran Crupier | ×0,60, contando las 27 parejas de la esfera |

**Las gemas son la puntuación acumulada de la Run.** Al limpiar la mesa debes alcanzar la meta antes de recibir los premios de victoria. La siguiente meta suma el mínimo anterior, las 50.000 gemas fijas de victoria y el nuevo mínimo de la mesa. La run empieza con 10.000 gemas y la primera meta se cuenta a partir de ellas. Las gemas que superen la meta sirven de margen para más adelante.

La tienda anticipa la siguiente meta y el saldo que quedaría al comprar tiempo. Si la ruta admite varias metas, muestra el intervalo entre la menor y la mayor. Si faltan gemas para comprar tiempo, indica cuántas faltan.

Comprar 10 segundos resta 40.000 gemas la primera vez, 60.000 la segunda y 20.000 más por cada compra en esa tienda, antes de descuentos. Cartas, comodines, herramientas, renovaciones y quemas cuestan segundos. Vender comodines devuelve tiempo. Puedes gastar el tiempo recién comprado, pero debes conservar algo en el reloj. Las mejoras permanentes entre partidas siguen usando almas.

El mínimo se redondea al múltiplo de 5.000 más cercano. Por ejemplo, los 44.000 puntos del primer ejemplo se convierten en 45.000 si el encuentro no lleva otro ajuste.

## Combos y Fiebre

La primera pareja vale 2.500 puntos. La segunda lleva el total base de la cadena a 20.000 y la octava a 160.000. Las gemas 3D muestran el incremento de cada acierto. Las gemas esperan en un montón y vuelan de una en una al marcador. Cada llegada suma su parte y suena. El reloj muestra segundos con centésimas y se detiene durante el cobro. En Arcade, al ganar se suman 10.000 puntos por segundo completo restante.

Al llegar a **GODLIKE ×8** se activa **Fiebre**. Cambia el fondo, la música se acelera y las siguientes parejas dan el doble de puntos, incluidos sus efectos de puntuación. El tiempo y las bonificaciones fijas de gemas mantienen su valor. El combo vuelve a empezar al llegar a ocho, salvo con Infinity. El multiplicador de Fiebre sigue activo entre oleadas y entre mesas de la misma Run o sesión Zen.

Un fallo apaga la Fiebre. La mejora **Fiebre persistente** permite un fallo por activación. El segundo la apaga aunque hayas acertado otras parejas entre ambos. El escudo de combo solo protege la cadena.

## Mazo ilustrado

El mazo, las cartas marcadas y la tienda identifican las cartas por dibujo y color. La marca de la esquina permite distinguir familias sin depender del color. La correspondencia interna con la baraja clásica conserva los efectos y las partidas guardadas.

## Barrios de Paria

Cada mundo de la run es un barrio de Paria, con su mapa ilustrado (1280x360, se recorre de izquierda a derecha por un camino con un nombre para cada sitio), su tienda y sus eventos dibujados de fondo, cuatro rivales y una regla propia que se nota en todas sus mesas:

| Barrio | Del... al jefe | Tienda / eventos | Regla |
|---|---|---|---|
| El Puerto | La Estación → El Faro | El Bazar / El Callejón de las Redes | La Marea: cada 20 s cambia dos cartas tapadas |
| El Casco Viejo | La Puerta de la Muralla → La Catedral | Ultramarinos Pepa / Los Soportales | Callejones: 25 % menos de vista previa |
| El Centro | La Salida del Metro → La Estación Central | Las Galerías / El Andén | El Metro: cada 25 s enseña una pareja |
| Los Rascacielos | El Vestíbulo → La Torre Paria | El Escaparate / La Azotea | Vértigo: los fallos cuestan un 25 % más |
| La Feria | La Taquilla → La Noria | La Tómbola / El Tren de la Bruja | La Tómbola: 1 de cada 5 parejas da 5.000 gemas |

- **Rivales** (`src/engine/rival.gd`, 20 en total): en las mesas normales del mapa (no en la primera de la run) juega un rival en tu misma mesa. Cada pocos segundos, si no tienes una carta levantada, levanta dos: si son pareja se la lleva (sin puntos para ti), si no las enseña. Recuerda lo que ve según su atención y lo olvida; nunca se lleva la última pareja. El mínimo de puntos baja según el rival. Cada uno tiene carácter (despistado, fino, avaricioso, tramposo, nervioso, implacable...), biografía, frases y retrato (boceto por piezas).
- Datos en `src/engine/districts.gd`; arte con `python3 tools/gen_districts.py` (boceto generado por código).
- Capturas: `res://tests/districts_all_tour.tscn`.

## Tu personaje

- Editor (`scenes/avatar/avatar_editor.tscn`, desde Preparar run u Opciones): 12 piezas (piel, peinado, color de pelo, ojos, cejas, boca, sombrero y su color, ropa, cuello, complemento y fondo), 6 personajes ya hechos y un botón ALEATORIO que mezcla piezas.
- `src/ui/avatar.gd` lo dibuja en píxeles como retrato (48x48) o como figurita del mapa (12x20), que camina de sitio en sitio. Sale también en la pantalla de VS y sentado a la mesa. Se guarda en los ajustes (`avatar`).

## Pantalla de VS y personajes en la mesa

- Al elegir en el mapa una mesa, una mesa difícil o el jefe sale `scenes/run/versus_table.tscn`: tu personaje contra el enemigo, las reglas de la mesa y la apuesta (2 segundos opcionales que recuperas si ganas el reto). La primera mesa de la run empieza sin ella.
- Contra quién se juega y con qué reglas lo dicen `RoguelikeRun.table_enemy()` y `table_rules()`, que leen `Catalog.BOSSES`, `Catalog.BOSS_PHASES`, `Rival.ROSTER` y `Districts.RULES`. Un jefe nuevo aparece solo; su aspecto y su frase van en `src/ui/cast.gd` (sin ficha sale un encapuchado con su icono).
- `Session.open_table(run, vuelta)` abre la pantalla con cualquier run en fase HALL, también fuera de una partida (con `vuelta` no guarda nada).
- `src/ui/fighter.gd` dibuja a los personajes de medio cuerpo con brazos y 11 humores (`MOODS`). En la mesa, `_react()` de `game_screen.gd` les hace celebrar, enfadarse, reírse o hundirse según aciertos, fallos, rachas, poco tiempo y el final.
- Capturas y comprobación de gestos: `res://tests/versus_tour.tscn`.

## El Sabueso, el jefe final y la esfera

- **El Sabueso** (`hound`): la mesa levanta una carta y hay que encontrar su pareja de un solo toque. Si no es, cuenta como fallo y sigue pidiendo la misma. En el motor es la regla `called`.
- **El Gran Crupier** (`croupier`): jefe final, siempre el del barrio 5 (y uno de cada cinco en el modo infinito). Siete mesas seguidas, definidas en `Catalog.FINAL_STAGES`: las seis primeras, de 4x4, juntan las reglas de todos los demás jefes; las de cada mesa se van al limpiarla. Llegar a la siguiente da 15 s, y a la esfera, 60 s.
- **La esfera** (`src/cards/sphere_table.gd`): 6 mesas de 3x3 alrededor de la cámara, 54 cartas y 27 parejas repartidas entre todas. El número de mesas tiene que ser par: con 9 cartas por mesa, si fuera impar sobraría una. Puede haber dos parejas del mismo dibujo. Toca fuera de la mesa para volver a la vista general. Arrastrar gira la esfera (también con el dedo), tocar una mesa la acerca y entonces se tocan sus cartas. Los botones `<` y `>` permiten cambiar de mesa. Antes de empezar, la cámara da una vuelta con las cartas a la vista.
- **Peleas de prueba**: Colección dev → PELEAS. Todos los rivales y jefes, con el estilo de cartas, el barrio en el que se juega y la mesa del jefe final por la que se empieza. No guardan ni cuentan para el progreso, y la run que tengas a medias queda intacta.
- Capturas y comprobación de ratón y dedo: `SHOTS_DIR=carpeta xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tests/boss_tour.tscn` (`SP_MOBILE=1` para el dedo).

## Tutorial del modo Run

- La primera vez que empiezas una run (nunca has jugado ninguna) el juego pregunta si quieres hacer el tutorial. Desde Opciones, **REPETIR TUTORIAL** hace que la siguiente run empiece con él.
- `src/ui/tutorial.gd` (autoload `Tutorial`): cada pantalla llama a `Tutorial.step(clave, nodo)` cuando toca; la ventana pausa el juego, atenúa la pantalla y marca la parte de la que habla, colocándose donde menos tape.
- Pasos: run y torres, reloj, puntos mínimos, comodines/boosts, mesa, pareja, fallo, combo, carta de efecto, mesa superada, recuento, mapa, tienda (comodines, mazo y opciones), elegir comodín, evento, mesa difícil, jefe, mejora y despedida. Se puede saltar en cualquier momento.
- Capturas: `xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/tutorial_tour.tscn`.

## Progresión en Run

- **Comodines con etiqueta** (Tiempo, Oro, Combo, Vista, Guardia): con 3 de la misma se activa su bonus de set. Tres **legendarios** (The Twins, Infinity, Photographic Memory), como mucho uno por run.
- **Mazos iniciales**: Clásico, Ciego, Avaro y Arcano (los tres últimos se desbloquean).
- **Ediciones de carta**: Holo, Fantasma y Marcada. Una por tienda y en algunos eventos.
- **Eventos** en el mapa con decisiones que afectan a la partida.
- **Jefes** con reglas por fase. Consulta `Catalog.BOSSES` y `Catalog.BOSS_PHASES`.
- **Ascensión 1–8**: ganar en un nivel desbloquea el siguiente; desde A5 los jefes tienen un segundo efecto.
- **Run diaria**: misma semilla, mazo y Ascensión para todos; un intento al día.
- **Modo infinito** tras ganar, e **historial** de las últimas 20 runs con botón para repetir la semilla.

## Accesibilidad, efectos y demo

- **Juice**: hit-stop en combos de 4 o más, tono que sube con el combo, puntuación que cuenta hacia arriba y sacudida con destello rojo al romper una racha larga.
- **Tutorial** de la primera run (ver «Tutorial del modo Run»; se puede repetir desde Opciones).
- **Accesibilidad** en Opciones: baraja de 4 colores (♦ azul, ♣ verde), parallax y destellos desactivables.
- **Demo**: exporta el preset "Windows Demo" (característica `demo`) o arranca con `SUPERPARIA_DEMO=1`. Run de 2 barrios, sin diaria ni infinito, Ascensión máxima 1, guardado aparte y botón de lista de deseados al final. Cambia `Session.STEAM_URL` cuando haya app id.

## Plataformas e idiomas

- **Capa `Platform`**: si está instalado GodotSteam usa logros y rankings de Steam; si no, guarda rankings locales. Ver [docs/STEAM.md](docs/STEAM.md).
- **15 logros** ligados a las estadísticas de `Progress` (pestaña LOGROS en Colección).
- **Rankings** de la diaria, del modo infinito y de cada Ascensión. Cada run guarda sus decisiones y solo se envía si al repetirla (`Replay.verify`) sale la misma puntuación.
- **Steam Cloud** requiere configurar Auto-Cloud. Los archivos locales se detallan en la guía de desarrollo.
- **Mando / Steam Deck**: el stick o la cruceta mueven el puntero, A = clic, B o Start = clic derecho.
- **Idiomas**: español, inglés, portugués de Brasil e italiano. Se cambia en Opciones → Juego → Idioma. Edita directamente `i18n/strings.csv` y comprueba las claves con `python tools/check_i18n.py`. Tras importar el CSV en Godot, ejecuta `godot --headless --path . -s res://tests/check_locales.gd`.
