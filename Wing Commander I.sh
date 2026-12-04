#!/bin/bash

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

source $controlfolder/control.txt

#export PORT_32BIT="Y" # If using a 32 bit port
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"

get_controls

GAMEDIR=/$directory/ports/wc/
CONFDIR="$GAMEDIR/conf/"

mkdir -p "$GAMEDIR/conf"

cd $GAMEDIR

> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

export XDG_DATA_HOME="$CONFDIR"
export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
#export TEXTINPUTINTERACTIVE="Y"

# if XDG Path does not work
# Use bind_directories to reroute that to a location within the ports folder.
bind_directories ~/.wc1 $GAMEDIR/conf/.wc1

# If using gl4es
#if [ -f "${controlfolder}/libgl_${CFW_NAME}.txt" ]; then 
#  source "${controlfolder}/libgl_${CFW_NAME}.txt"
#else
#  source "${controlfolder}/libgl_default.txt"
#fi

GAME_ARGS=()
case "${ANALOG_STICKS:-0}" in
    1)
        GAME_ARGS+="--joystick-mode=4button-2axis"
        ;;
    2)
        GAME_ARGS+="--joystick-mode=4button-4axis"
        ;;
esac

cd $GAMEDIR
cp ./wc1-modern.${DEVICE_ARCH} gamedata1/
cd gamedata1

# Volky Keyboard name+callsign+stats+date: if isim.txt and callsign.txt exist, write pilot name, all points/medals/badges and campaign date into the save file.
ISIM_FILE="/$directory/ports/vkklavye/isim.txt"
CALLSIGN_FILE="/$directory/ports/vkklavye/callsign.txt"
python3 - "$ISIM_FILE" "$CALLSIGN_FILE" "$GAMEDIR/gamedata1/GAMEDAT/SAVEGAME.WLD"  << 'PYEOF'
import os, sys, struct
isim_f, cs_f, save_p = sys.argv[1], sys.argv[2], sys.argv[3]
def oku(yol):
    try:
        t = open(yol).read().strip()
    except Exception:
        return ''
    if not t or len(t) > 12 or not all(32 <= ord(c) < 127 for c in t):
        return ''
    return t
isim = oku(isim_f)
if not isim:
    print('No name/invalid, skipping'); sys.exit(0)
callsign = oku(cs_f) or isim
SIZE = 828*8
if os.path.isfile(save_p):
    d = bytearray(open(save_p,'rb').read())
    if len(d) != SIZE:
        d = bytearray(SIZE); fresh = True
    else:
        fresh = (d[6*828+17] != 1)
else:
    d = bytearray(SIZE); fresh = True
def put(o, t, n):
    b = t.encode('ascii')[:n-1]
    d[o:o+n] = b + b'\x00'*(n-len(b))
def put16(o, v):
    d[o:o+2] = struct.pack('<h', v)
base = 6*828
d[base+0:base+13] = (isim.encode('ascii')[:12] + b'\x00'*13)[:13]
put(base+322, isim, 14); put(base+336, callsign, 14)
d[base+17] = 1
if fresh:
    d[base+381] = 0
    d[base+382] = 0
    d[base+426] = 0
    d[base+364:base+369] = bytes([3, 3, 3, 1, 1])
    d[base+369:base+381] = bytes([0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
# pilot stats (jump pilot)
put16(base+352, 4)   # rank: LT. COL.
put16(base+354, 99)  # mission count
put16(base+356, 999) # kills
put16(base+420, 9999)  # promotionScore
put16(base+422, 9999)  # missionScore
put16(base+424, 9999)  # seriesScore
# campaign date (after 99 missions, end of 2655)
put16(base+412, 300)   # currentDate day
put16(base+414, 2655)  # currentDate year (dateline 2655.300)
put16(base+416, 196)   # elapsedDate day
put16(base+418, 1)     # elapsedDate year
# wingmen: if name empty, write first records from source (bar "Talk to" + score table)
KANAT=[('TANAKA','SPIRIT',3,1,11,14,1),('ST.JOHN','HUNTER',4,2,25,32,4),('CHEN','BOSSMAN',1,3,35,37,2),('CASEY','ICEMAN',0,3,28,43,1),('DEVEREAUX','ANGEL',0,2,22,20,1),('TAGGART','PALADIN',2,3,42,34,2),('MARSHALL','MANIAC',4,0,5,6,1),('KHUMALO','KNIGHT',3,2,18,23,3)]
for _i,(_n,_c,_po,_r,_m,_k,_pe) in enumerate(KANAT):
    _o=base+18+_i*38
    if not bytes(d[_o:_o+14]).split(b'\x00')[0]:
        put(_o,_n,14); put(_o+14,_c,14)
        put16(_o+28,_po); put16(_o+30,_r); put16(_o+32,_m); put16(_o+34,_k); put16(_o+36,_pe)
open(save_p,'wb').write(bytes(d))
print('Name+stats+date written:', isim, '/', callsign, '->', save_p)
PYEOF

# $GPTOKEYB "portexecutable.${DEVICE_ARCH}" -c "./wc1.gptk.$ANALOGSTICKS" &
$GPTOKEYB "wc1-modern.${DEVICE_ARCH}" -c "../wc1.gptk.$ANALOGSTICKS" &
pm_platform_helper "$GAMEDIR/wc1-modern.${DEVICE_ARCH}"
./wc1-modern.${DEVICE_ARCH} "${GAME_ARGS[@]}"

pm_finish