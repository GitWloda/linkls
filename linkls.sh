#!/usr/bin/env sh

DIR=${1:-.}

# Controlli sugli argomenti
if [ ! -d "$DIR" ]; then
  printf 'Errore: "%s" non è una directory\n' "$DIR" >&2
  exit 1
fi

cd "$DIR" || exit 1

for entry in ./*; do
  [ -e "$entry" ] || continue
  if [ -d "$entry" ]; then
    # Cartella: file://percorso/cartella/
    printf '\e]8;;file://%s/%s\e\\%s/\e]8;;\e\\\n' "$PWD" "$entry" "$entry"
  else
    # File: file://percorso/
    printf '\e]8;;file://%s\e\\%s\e]8;;\e\\\n' "$PWD" "$entry"
  fi
done
