#!/bin/bash
# SuperParia para muOS y otros sistemas con PortMaster (Linux arm64).
# Godot 4 necesita un escritorio y OpenGL: los pone Westonpack.

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source "$controlfolder/control.txt"
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
get_controls

GAMEDIR="/$directory/ports/superparia"
CONFDIR="$GAMEDIR/conf"
BINARY="superparia.arm64"

mkdir -p "$CONFDIR"
cd "$GAMEDIR" || exit 1
> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1
echo "SuperParia · $CFW_NAME · $DEVICE_NAME · ${DISPLAY_WIDTH}x${DISPLAY_HEIGHT}"

$ESUDO chmod +x "$GAMEDIR/$BINARY"

# Westonpack: PortMaster lo descarga solo la primera vez (hace falta Wi-Fi)
weston_dir=/tmp/weston
weston_runtime="weston_pkg_0.2"
$ESUDO mkdir -p "$weston_dir"
if [ ! -f "$controlfolder/libs/${weston_runtime}.squashfs" ]; then
  if [ ! -f "$controlfolder/harbourmaster" ]; then
    pm_message "Falta Westonpack: actualiza PortMaster y vuelve a probar."
    sleep 5
    exit 1
  fi
  $ESUDO "$controlfolder/harbourmaster" --quiet --no-check runtime_check "${weston_runtime}.squashfs"
fi
if [[ "$PM_CAN_MOUNT" != "N" ]]; then
  $ESUDO umount "$weston_dir" 2>/dev/null
fi
$ESUDO mount "$controlfolder/libs/${weston_runtime}.squashfs" "$weston_dir"

export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"

# superparia.pck se carga solo por estar al lado y llamarse igual: las plantillas
# oficiales de Godot no aceptan --main-pack.
# El juego lee el mando directamente: gptokeyb solo sirve para salir a la fuerza
$GPTOKEYB "$BINARY" &
pm_platform_helper "$GAMEDIR/$BINARY"

$ESUDO env $weston_dir/westonwrap.sh headless noop kiosk crusty_x11egl \
  XDG_DATA_HOME="$CONFDIR" "$GAMEDIR/$BINARY" \
  --resolution "${DISPLAY_WIDTH}x${DISPLAY_HEIGHT}" -f \
  --rendering-driver opengl3_es --audio-driver ALSA

$ESUDO $weston_dir/westonwrap.sh cleanup
if [[ "$PM_CAN_MOUNT" != "N" ]]; then
  $ESUDO umount "$weston_dir"
fi
pm_finish
