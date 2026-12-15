#!/bin/sh

set -eu

ARCH=$(uname -m)
VERSION=$(pacman -Q emacs | awk '{print $2; exit}') # example command to get version of application here
export ARCH VERSION
export OUTPATH=./dist
export ADD_HOOKS="self-updater.hook"
export UPINFO="gh-releases-zsync|${GITHUB_REPOSITORY%/*}|${GITHUB_REPOSITORY#*/}|latest|*$ARCH.AppImage.zsync"
export ICON=/usr/share/icons/hicolor/128x128/apps/emacs.png
export DESKTOP=/usr/share/applications/emacs.desktop

# Stage the GCC files libgccjit's driver needs to assemble and link native code
GCC_LIBDIR=$(dirname "$(gcc -print-libgcc-file-name)")
GCC_STAGE=$(mktemp -d)
GCC_STAGE_LIB="$GCC_STAGE/lib/gcc/${GCC_LIBDIR#/usr/lib/gcc/}"
mkdir -p "$GCC_STAGE_LIB"
for d in "$GCC_LIBDIR" /usr/lib; do
	for f in crtbeginS.o crtendS.o libgcc.a libgcc_eh.a \
		libgcc_s.so libgcc_s_asneeded.so \
		libatomic.a libatomic_asneeded.a libatomic_asneeded.so \
		crti.o crtn.o libc_nonshared.a; do
		[ -f "$d/$f" ] || continue
		cp -L "$d/$f" "$GCC_STAGE_LIB/$f"
	done
done
sed 's|/usr/lib/||g' /usr/lib/libc.so > "$GCC_STAGE_LIB/libc.so"

export KEEP_STATIC_LIBS=1

# Deploy dependencies
quick-sharun \
   /usr/bin/emacs* \
   /usr/lib/emacs \
   /usr/share/emacs \
   /usr/bin/as \
   /usr/bin/ld \
   "$GCC_LIBDIR/collect2" \
   /usr/lib/libgcc_s.so.1 \
   "$GCC_STAGE/lib/gcc"

rm -rf "$GCC_STAGE"

# Additional changes can be done in between here

# Emacs only loads a bundled .eln in place of its .elc when the .eln is at
# least as new as the .elc (maybe_swap_for_eln1 in src/lread.c), and the
# deployment gives the two trees copy timestamps, so a .eln can end up older
# than its .elc and be silently skipped.  Refresh them after the deployment.
find ./AppDir -name '*.eln' -exec touch {} +

# Turn AppDir into AppImage
quick-sharun --make-appimage

# Test the app for 12 seconds, if the test fails due to the app
# having issues running in the CI use --simple-test instead
quick-sharun --test ./dist/*.AppImage
