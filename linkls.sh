#!/usr/bin/env bash
#
# linkls.sh - "ls" con hyperlink OSC 8 verso file://
# Compatibile Bash 4+, Kitty/WezTerm/GNOME/iTerm2 e altri terminali con OSC 8.
# Uso:
#   linkls.sh [OPZIONI] [DIR]
#
# Opzioni:
#   -a       includi file nascosti (come ls -a)
#   -d       mostra solo directory
#   -e EXT   mostra solo file con estensione EXT (senza il punto), ripetibile
#   -P       stampa solo path testuali, senza hyperlink OSC 8
#   -h       mostra questo help

set -o errexit
set -o nounset
set -o pipefail

show_hidden=false
only_dirs=false
filter_exts=() # array di estensioni richieste con -e
use_osc8=true

print_help() {
  cat <<'EOF'
linkls.sh - ls con link cliccabili (OSC 8 file://)

Uso:
  linkls.sh [OPZIONI] [DIR]

Opzioni:
  -a        includi anche file nascosti (.*)
  -d        mostra solo directory
  -e EXT    mostra solo file con estensione EXT (es: -e html), ripetibile
  -P        disabilita hyperlink OSC 8 (stampa solo nomi/path)
  -h        mostra questo messaggio

Esempi:
  linkls.sh
  linkls.sh -a
  linkls.sh -e html ~/progetti
  linkls.sh -e html -e htm -e txt
  linkls.sh -P .
EOF
}

# --- parsing opzioni ---
while getopts ":ade:Ph" opt; do
  case "$opt" in
  a) show_hidden=true ;;
  d) only_dirs=true ;;
  e) filter_exts+=("$OPTARG") ;; # supporta più -e
  P) use_osc8=false ;;
  h)
    print_help
    exit 0
    ;;
  :)
    printf 'Opzione -%s richiede un argomento\n' "$OPTARG" >&2
    exit 1
    ;;
  \?)
    printf 'Opzione sconosciuta: -%s\n' "$OPTARG" >&2
    exit 1
    ;;
  esac
done
shift $((OPTIND - 1))

# --- validazione combinazioni opzioni ---
if $only_dirs && [ "${#filter_exts[@]}" -gt 0 ]; then
  printf 'Errore: -d e -e non possono essere usate insieme\n' >&2
  exit 1
fi

DIR=${1:-.}

# --- controlli dir ---
if [ ! -d "$DIR" ]; then
  printf 'Errore: "%s" non è una directory\n' "$DIR" >&2
  exit 1
fi

if ! cd "$DIR"; then
  printf 'Errore: impossibile entrare in "%s"\n' "$DIR" >&2
  exit 1
fi

# --- funzione hyperlink OSC 8 ---
# url:  file://...
# text: testo da mostrare (nome visibile)
hyperlink() {
  local url=$1
  local text=$2

  if ! $use_osc8; then
    printf '%s\n' "$text"
    return
  fi

  # OSC 8: ESC ] 8 ; ; url BEL text ESC ] 8 ; ; BEL
  # Usiamo BEL (\a) come ST per massima compatibilità.[web:1][web:5]
  printf '\e]8;;%s\a%s\e]8;;\a\n' "$url" "$text"
}

# --- raccolta entry ---
entries=()

if $show_hidden; then
  # * e .* ma escludiamo . e ..
  for entry in .* *; do
    [ "$entry" = "." ] && continue
    [ "$entry" = ".." ] && continue
    [ -e "$entry" ] || continue
    entries+=("$entry")
  done
else
  for entry in *; do
    [ -e "$entry" ] || continue
    entries+=("$entry")
  done
fi

# Directory vuota
if [ "${#entries[@]}" -eq 0 ]; then
  exit 0
fi

# --- main loop ---
for entry in "${entries[@]}"; do
  # Filtri base
  if $only_dirs && [ ! -d "$entry" ]; then
    continue
  fi

  # Se è impostato almeno un -e, ignora tutte le directory
  if [ "${#filter_exts[@]}" -gt 0 ] && [ -d "$entry" ]; then
    continue
  fi

  name=$entry

  # Estensione (vuota se non c'è ".")
  ext=""
  case "$name" in
  *.*)
    ext=${name##*.}
    ;;
  esac

  # Filtro per estensioni, se richiesto (solo file)
  if [ "${#filter_exts[@]}" -gt 0 ] && [ ! -d "$entry" ]; then
    match=false
    for wanted in "${filter_exts[@]}"; do
      if [ "$ext" = "$wanted" ]; then
        match=true
        break
      fi
    done
    [ "$match" = true ] || continue
  fi

  abs_path=$PWD/$name

  if [ -d "$entry" ]; then
    # Directory: link alla dir stessa (file:///percorso/dir/)
    hyperlink "file://$abs_path/" "$name/"

  else
    # File regolari / altri tipi
    # Caso 1: html e txt → link diretti al file
    # (sarà xdg-open a decidere se aprire in browser o editor secondo MIME)
    if [ "$ext" = "html" ] || [ "$ext" = "htm" ] || [ "$ext" = "txt" ]; then
      hyperlink "file://$abs_path" "$name"

    # Caso 2: formati “tipici” apribili direttamente (immagini, pdf, video, audio, doc, ecc.)
    elif [[ "$ext" =~ ^(pdf|png|jpg|jpeg|gif|svg|webp|mp4|mkv|webm|mp3|wav|ogg|flac|odt|ods|odp|doc|docx|xls|xlsx|ppt|pptx)$ ]]; then
      hyperlink "file://$abs_path" "$name"

    # Caso 3: tutti gli altri → link alla directory contenente
    else
      dir_path=$(dirname "$abs_path")
      hyperlink "file://$dir_path/" "$name"
    fi
  fi
done
