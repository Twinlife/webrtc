Building WebRTC can be difficult (it is a nightmare compared to some other OpenSource projects)
and over time we have used different approches.
To build this GitHub project we have made the choice to rely on an external manual
and full extraction of WebRTC.

https://webrtc.github.io/webrtc-org/native-code/development/

## Get WebRTC official sources

1. Create webrtc_google dedicated repository
   ```bash
   $ mkdir .../webrtc_google
   $ cd .../webrtc_google
   ```

2. Install depo-tools repository
   ```bash
   $ git clone https://chromium.googlesource.com/chromium/tools/depot_tools.git
   $ export PATH=.../webrtc_google/depot_tools:$PATH
   ```

3. Getting WebRTC code
   If you want to build for Android, use (be patient):

   ```bash
   $ fetch --nohooks webrtc_android
   ```

   If you want to build for iOS, use (be patient:

   ```bash
   $ fetch --nohooks webrtc_ios
   ```

   Then, following the process to get WebRTC code:

   ```bash
   $ gclient sync
   $ du -sh .
	19G	.
   ```

4. Switch to the same WebRTC branch as our integration: WebRTC 150
   ```bash
   $ cd src
   $ git checkout -b 7871/master branch-heads/7871
   $ git pull origin
   $ gclient sync
   $ gclient sync -D
   ```
   The second call `gclient sync -D` is optional but it seems necessary.
   It does not harm to run it.

## Prepare source tree

Our preparation script will set up: 
- symbolic links to WebRTC 150 tools, buildtools and testing directories
- a build and a third_party directory with both symlinks and our own patched files (see below)

Set up the `WEBRTC_SRC_DIR` environment variable to refer to the WebRTC extraction and run our `webrtc-setup.sh` script.

   ```bash
   $ export WEBRTC_SRC_DIR=.../webrtc_google/src
   $ bash ./twinlife/bin/webrtc-setup.sh
   ```

## Generating Ninja project files

Run the `build.sh` script at the top of our WebRTC source tree.
On Linux, the script will configure to build WebRTC for Android and
on macOS, it will configure for iOS target.
This generates the Ninja project files by using `gn` and our specific
configuration:

```bash
./twinlife/bin/build.sh
```

## Compiling

Run the `build-release.sh` script to build the Android ARM32, ARM64 and x86_64 libraries, 
or iOS 64-bit libraries (both device and emulator).

```bash
./twinlife/bin/build-release.sh
```


## Linux x86_64 library (engines)

The engines (twinme-engines) use a Linux x86_64 `libjingle_peerconnection_so.so`
with the same JNI bindings as Android (`rtc_has_java=true`).  Only the native library
is built: the Java sources are provided by the `twinlife-2.0/engine` branch of `webrtc-java`.

```bash
./twinlife/bin/build.sh linux
./twinlife/bin/build-release.sh linux
```

The library is generated in `out-linux/Release` and copied in `libs/linux-x86_64`.

## Patches on WebRTC official sources

`webrtc-setup.sh` applies our patches on a copy of some WebRTC official files:

- `twinlife/patches/build.patch` on `build/` (Linux build with Java support, `rtc_has_java`),
- `twinlife/patches/jni_zero.patch` on `third_party/jni_zero/`.

All the other files stay symbolic links to `WEBRTC_SRC_DIR`.

After a WebRTC update, `webrtc-setup.sh` stops if a patch does not apply anymore.
To update a patch, fix the patched files in the source tree (`build/...` or
`third_party/jni_zero/...`, they are copies) and regenerate the patch from them,
for example for `build.patch`:

```bash
files=`awk '/^\+\+\+ b\// { print substr($2, 3) }' twinlife/patches/build.patch`
: > twinlife/patches/build.patch
for f in $files; do
  diff -u --label a/$f --label b/$f ${WEBRTC_SRC_DIR}/build/$f build/$f >> twinlife/patches/build.patch
done
```

To patch a new file, don't edit it in `build/`: it is still a symbolic link to
`WEBRTC_SRC_DIR` (or inside a linked directory), so the change would go to the
WebRTC official sources.  Edit a copy instead, append its diff to the patch and
run `webrtc-setup.sh` again: the file then becomes a copy in `build/` and the
loop above picks it up from the patch.  For example, for `config/compiler/BUILD.gn`:

```bash
f=config/compiler/BUILD.gn
mkdir -p tmp-patch && cp ${WEBRTC_SRC_DIR}/build/$f tmp-patch/BUILD.gn
vi tmp-patch/BUILD.gn
diff -u --label a/$f --label b/$f ${WEBRTC_SRC_DIR}/build/$f tmp-patch/BUILD.gn >> twinlife/patches/build.patch
rm -rf tmp-patch
bash ./twinlife/bin/webrtc-setup.sh
```
