#!/bin/sh
if test ! -d "${WEBRTC_SRC_DIR}"; then
   echo "Missing WEBRTC_SRC_DIR environment variable"
   exit 1
fi

if test ! -d "${WEBRTC_SRC_DIR}/rtc_base"; then
   echo "Missing 'rtc_base' directory in ${WEBRTC_SRC_DIR}"
   echo "WEBRTC_SRC_DIR environment variable should point to WebRTC source tree"
   exit 1
fi

if test ! -f twinlife/bin/webrtc-setup.sh; then
   echo "You should run the script from a Twinlife/webrtc.git cloned repository"
   echo 1
fi

rm -rf third_party tools base buildtools testing build
ln -s ${WEBRTC_SRC_DIR}/tools
ln -s ${WEBRTC_SRC_DIR}/buildtools
ln -s ${WEBRTC_SRC_DIR}/testing
ln -s ${WEBRTC_SRC_DIR}/build

# Create symbolic link to each third_party directory
# For some of these third_party, we may do fixes and adaptations.
# For these limited cases, we copy the WebRTC official directory and apply
# our patch twinlife/patches/<dir>.patch on it (see apply_patch below).
COPY_THIRD_PARTY_LIBS="jni_zero"

mkdir third_party && (cd third_party &&
  for i in ${WEBRTC_SRC_DIR}/third_party/*; do
     ln -s $i
  done
  for i in ${COPY_THIRD_PARTY_LIBS}; do
     rm -rf $i
     cp -r ${WEBRTC_SRC_DIR}/third_party/$i $i
  done
)

# Replace the symbolic link $1 to a directory by a real directory that contains
# a symbolic link to each entry of the original directory.
expand_link() {
  if test -L "$1"; then
    target=`readlink -f "$1"`
    rm "$1" && mkdir "$1" || exit 1
    for i in "$target"/* "$target"/.[!.]*; do
      # Never link .git: the directory would become a checkout of the official
      # repository whose working tree is our directory of symbolic links, and a git
      # command run there (checkout, pull) would delete files in WEBRTC_SRC_DIR.
      if test -e "$i" && test `basename "$i"` != ".git"; then
        ln -s "$i" "$1"/ || exit 1
      fi
    done
  fi
}

# Apply the patch $2 on the directory $1.
# Each patched file is replaced by a copy of the WebRTC official file before
# being patched: only the directories that lead to a patched file are expanded,
# everything else stays a symbolic link to the WebRTC official directory.
# The setup fails if a patch does not apply (after a WebRTC update): the patch
# must then be updated (see twinlife/BUILDING.md).
apply_patch() {
  for f in `awk '/^\+\+\+ b\// { print substr($2, 3) }' $2`; do
    dir=$1
    expand_link $dir
    for c in `dirname $f | tr / ' '`; do
      if test "$c" != "."; then
        dir=$dir/$c
        expand_link $dir
      fi
    done
    if test -L $1/$f; then
      target=`readlink -f $1/$f`
      rm -f $1/$f && cp $target $1/$f || exit 1
    fi
  done
  echo "Applying $2"
  patch -p1 -d $1 --forward --batch --no-backup-if-mismatch < $2 || {
    echo "Patch $2 does not apply on $1: it must be updated" 1>&2
    exit 1
  }
}

# Our adaptations of jni_zero (JNI without the org.jni_zero Java classes, Linux/Java build).
apply_patch third_party/jni_zero twinlife/patches/jni_zero.patch

# Our adaptations of //build for the Linux build with Java support (rtc_has_java).
apply_patch build twinlife/patches/build.patch
