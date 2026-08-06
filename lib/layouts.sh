#!/usr/bin/env bash
# shellcheck shell=bash

layout_die() {
  printf 'tmux-layouts: %s\n' "$*" >&2
  return 1
}

layout_names() {
  local config=$1
  awk '
    /^\[layouts\.[A-Za-z0-9_-]+\]$/ {
      name = $0
      sub(/^\[layouts\./, "", name)
      sub(/\]$/, "", name)
      print name
    }
  ' "$config"
}

layout_has() {
  local config=$1
  local name=$2
  layout_names "$config" | grep -Fxq -- "$name"
}

layout_field() {
  local config=$1
  local name=$2
  local key=$3
  awk -v section="layouts.$name" -v key="$key" '
    /^\[/ {
      current = $0
      gsub(/^\[|\]$/, "", current)
      in_section = (current == section)
      next
    }
    in_section {
      line = $0
      sub(/#.*/, "", line)
      split(line, parts, "=")
      field = parts[1]
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", field)
      if (field == key) {
        value = substr(line, index(line, "=") + 1)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", value)
        if (value ~ /^".*"$/) {
          gsub(/^"|"$/, "", value)
        }
        print value
        exit
      }
    }
  ' "$config"
}

layout_windows() {
  local config=$1
  local name=$2
  local raw
  raw=$(layout_field "$config" "$name" windows) || return 1
  [ -n "$raw" ] || return 1
  printf '%s\n' "$raw" |
    sed 's/^\[//; s/\]$//' |
    tr ',' '\n' |
    sed 's/^[[:space:]]*"//; s/"[[:space:]]*$//' |
    sed '/^$/d'
}

layout_validate() {
  local config=$1
  local status=0
  local names name description root windows focus window found

  if [ ! -f "$config" ]; then
    layout_die "config not found: $config"
    return 1
  fi

  names=$(layout_names "$config") || return 1
  if [ -z "$names" ]; then
    layout_die "no layouts found in $config"
    return 1
  fi

  while IFS= read -r name; do
    [ -n "$name" ] || continue
    description=$(layout_field "$config" "$name" description)
    root=$(layout_field "$config" "$name" root)
    windows=$(layout_windows "$config" "$name" || true)
    focus=$(layout_field "$config" "$name" focus)

    if [ -z "$description" ]; then
      layout_die "layout $name is missing description"
      status=1
    fi
    if [ -z "$root" ]; then
      layout_die "layout $name is missing root"
      status=1
    fi
    if [ -z "$windows" ]; then
      layout_die "layout $name is missing windows"
      status=1
    fi
    if [ -n "$focus" ]; then
      found=0
      while IFS= read -r window; do
        if [ "$window" = "$focus" ]; then
          found=1
        fi
      done <<< "$windows"
      if [ "$found" -ne 1 ]; then
        layout_die "layout $name focus is not a declared window: $focus"
        status=1
      fi
    fi
  done <<< "$names"

  return "$status"
}
