#!/bin/bash

# ─── Colores ───────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
NC='\033[0m'

clear
echo -e "${CYAN}${BOLD}"
echo "  ███╗   ███╗██╗██████╗ ██████╗  █████╗ "
echo "  ████╗ ████║██║██╔══██╗██╔══██╗██╔══██╗"
echo "  ██╔████╔██║██║██████╔╝██████╔╝███████║"
echo "  ██║╚██╔╝██║██║██╔══██╗██╔══██╗██╔══██║"
echo "  ██║ ╚═╝ ██║██║██║  ██║██║  ██║██║  ██║"
echo "  ╚═╝     ╚═╝╚═╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝"
echo -e "${NC}"
echo -e "  ${BOLD}Android Mirror & Control${NC} — powered by scrcpy"
echo -e "  ─────────────────────────────────────────"
echo ""

# ─── Verificar dependencias ────────────────────────────────────────────────
check_dep() {
  if ! command -v "$1" &>/dev/null; then
    echo -e "  ${RED}✗ '$1' no encontrado.${NC} Instálalo con: ${YELLOW}$2${NC}"
    return 1
  fi
  echo -e "  ${GREEN}✓${NC} $1 encontrado"
  return 0
}

echo -e "  ${BOLD}Verificando dependencias...${NC}"
OK=true
check_dep "adb"    "brew install android-platform-tools" || OK=false
check_dep "scrcpy" "brew install scrcpy"                 || OK=false
echo ""

if [ "$OK" = false ]; then
  echo -e "  ${RED}Instala las dependencias faltantes y vuelve a correr el script.${NC}"
  exit 1
fi

# ─── Detectar dispositivos ─────────────────────────────────────────────────
echo -e "  ${BOLD}Buscando dispositivos conectados...${NC}"
DEVICES=$(adb devices | grep -v "List of" | grep "device$" | awk '{print $1}')
COUNT=$(echo "$DEVICES" | grep -c "." 2>/dev/null || echo 0)

if [ -z "$DEVICES" ] || [ "$COUNT" -eq 0 ]; then
  echo -e "  ${RED}✗ No se encontraron dispositivos.${NC}"
  echo ""
  echo -e "  Asegúrate de:"
  echo -e "  ${YELLOW}1.${NC} Tener activada la ${BOLD}Depuración USB${NC} en tu teléfono"
  echo -e "  ${YELLOW}2.${NC} Haber aceptado la autorización en el teléfono"
  echo -e "  ${YELLOW}3.${NC} Estar conectado por USB"
  echo ""
  exit 1
fi

# ─── Seleccionar dispositivo ───────────────────────────────────────────────
echo ""
if [ "$COUNT" -eq 1 ]; then
  DEVICE_ID="$DEVICES"
  MODEL=$(adb -s "$DEVICE_ID" shell getprop ro.product.model 2>/dev/null | tr -d '\r')
  echo -e "  ${GREEN}✓ Dispositivo encontrado:${NC} ${BOLD}$MODEL${NC} ($DEVICE_ID)"
else
  echo -e "  ${BOLD}Dispositivos disponibles:${NC}"
  i=1
  while IFS= read -r dev; do
    MODEL=$(adb -s "$dev" shell getprop ro.product.model 2>/dev/null | tr -d '\r')
    echo -e "  ${CYAN}[$i]${NC} $MODEL ($dev)"
    i=$((i+1))
  done <<< "$DEVICES"
  echo ""
  read -rp "  Selecciona un número: " SEL
  DEVICE_ID=$(echo "$DEVICES" | sed -n "${SEL}p")
  MODEL=$(adb -s "$DEVICE_ID" shell getprop ro.product.model 2>/dev/null | tr -d '\r')
fi

echo ""
echo -e "  ─────────────────────────────────────────"
echo -e "  ${BOLD}Opciones de espejo${NC}"
echo ""

# ─── Resolución ────────────────────────────────────────────────────────────
echo -e "  Resolución máxima:"
echo -e "  ${CYAN}[1]${NC} Sin límite (nativa)"
echo -e "  ${CYAN}[2]${NC} 1080p"
echo -e "  ${CYAN}[3]${NC} 720p ${YELLOW}(recomendado)${NC}"
echo -e "  ${CYAN}[4]${NC} 480p"
read -rp "  Elige [1-4, Enter=3]: " RES_OPT
case "$RES_OPT" in
  1) MAX_SIZE="" ;;
  2) MAX_SIZE="--max-size=1080" ;;
  4) MAX_SIZE="--max-size=480" ;;
  *) MAX_SIZE="--max-size=720" ;;
esac

# ─── Bitrate ───────────────────────────────────────────────────────────────
echo ""
echo -e "  Calidad de video (bitrate):"
echo -e "  ${CYAN}[1]${NC} 2 Mbps (ahorra batería)"
echo -e "  ${CYAN}[2]${NC} 4 Mbps ${YELLOW}(recomendado)${NC}"
echo -e "  ${CYAN}[3]${NC} 8 Mbps (alta calidad)"
read -rp "  Elige [1-3, Enter=2]: " BIT_OPT
case "$BIT_OPT" in
  1) BITRATE="--video-bit-rate=2M" ;;
  3) BITRATE="--video-bit-rate=8M" ;;
  *) BITRATE="--video-bit-rate=4M" ;;
esac

# ─── Extras ────────────────────────────────────────────────────────────────
echo ""
read -rp "  ¿Grabar sesión en video? [s/N]: " RECORD_OPT
if [[ "$RECORD_OPT" =~ ^[sS]$ ]]; then
  RECORD_FILE="$HOME/mirra-$(date +%Y%m%d-%H%M%S).mp4"
  RECORD_ARG="--record=$RECORD_FILE"
  echo -e "  ${GREEN}✓${NC} Se guardará en: $RECORD_FILE"
else
  RECORD_ARG=""
fi

echo ""
read -rp "  ¿Mantener pantalla activa? [s/N]: " AWAKE_OPT
[[ "$AWAKE_OPT" =~ ^[sS]$ ]] && AWAKE_ARG="--stay-awake" || AWAKE_ARG=""

read -rp "  ¿Mostrar toques en pantalla? [s/N]: " TOUCH_OPT
[[ "$TOUCH_OPT" =~ ^[sS]$ ]] && TOUCH_ARG="--show-touches" || TOUCH_ARG=""

# ─── Lanzar ────────────────────────────────────────────────────────────────
echo ""
echo -e "  ─────────────────────────────────────────"
echo -e "  ${GREEN}${BOLD}Iniciando espejo de $MODEL...${NC}"
echo -e "  Cierra la ventana de scrcpy para terminar."
echo -e "  ─────────────────────────────────────────"
echo ""

scrcpy -s "$DEVICE_ID" \
  $MAX_SIZE \
  $BITRATE \
  $RECORD_ARG \
  $AWAKE_ARG \
  $TOUCH_ARG \
  --window-title="Mirra — $MODEL"

echo ""
echo -e "  ${CYAN}Sesión terminada.${NC}"
[ -n "$RECORD_FILE" ] && echo -e "  ${GREEN}✓ Grabación guardada en:${NC} $RECORD_FILE"
echo ""
