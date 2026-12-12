#!/bin/sh
# Test an installed archive, never a shared libspectrum. Usage:
#   PKG_CONFIG_PATH=/installation/lib/pkgconfig sh test/static-link.sh
# CC and PKG_CONFIG may be overridden. Dependencies may remain shared: this
# checks the static libspectrum dependency closure, not a fully static binary.
set -eu
: "${CC:=cc}"
: "${PKG_CONFIG:=pkg-config}"
work=`mktemp -d "${TMPDIR:-/tmp}/libspectrum-static.XXXXXX"`
trap 'rm -rf "$work"' EXIT HUP INT TERM
libdir=`$PKG_CONFIG --variable=libdir libspectrum`
archive="$libdir/libspectrum.a"
test -f "$archive" || { echo "Missing archive: $archive" >&2; exit 1; }
cat > "$work/consumer.c" <<'EOF'
#include <libspectrum.h>
int main(void) { return libspectrum_init() != LIBSPECTRUM_ERROR_NONE; }
EOF
# Pull in every archive member, including optional compression/crypto/WAV code.
platform=`uname -s`
case "$platform" in
  Darwin|Linux|*BSD|MINGW*|MSYS*) ;;
  *) echo "Unsupported linker platform" >&2; exit 77 ;;
esac
# Intentional word splitting of compiler/pkg-config flags. Replace -lspectrum
# with the archive to prevent a shared library from masking missing metadata.
set --
for flag in `$PKG_CONFIG --libs --static libspectrum`; do
  case "$flag" in
    -lspectrum)
      case "$platform" in
        Darwin) set -- "$@" "-Wl,-force_load,$archive" ;;
        *) set -- "$@" -Wl,--whole-archive "$archive" -Wl,--no-whole-archive ;;
      esac ;;
    *) set -- "$@" "$flag" ;;
  esac
done
$CC ${CPPFLAGS:-} ${CFLAGS:-} `$PKG_CONFIG --cflags libspectrum` \
  "$work/consumer.c" ${LDFLAGS:-} "$@" -o "$work/consumer"
"$work/consumer"
