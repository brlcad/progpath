#!/bin/sh
set -eu

repo_dir=$(git rev-parse --show-toplevel)
script_dir="$repo_dir/.github/scripts"
prefix=${MINIX_PREFIX:?}
revision=deb9c8f035a7402a7bbd4ad4c81129cbe06c0ef3
jobs=2
work_dir=$(mktemp -d "${RUNNER_TEMP:?}/minix-build.XXXXXX")
case "$prefix" in
    /) echo 'MINIX_PREFIX must name a cache directory, not /' >&2; exit 1 ;;
    /*) ;;
    *) echo 'MINIX_PREFIX must be absolute' >&2; exit 1 ;;
esac
mkdir -p "$prefix"

# UEFIX64 supplies the matching kernel, libc++, sysroot and cross compiler.
if [ ! -f "$prefix/source-revision" ] || [ "$(cat "$prefix/source-revision")" != "$revision" ]; then
    src="$work_dir/src"
    git init "$src"
    git -C "$src" remote add origin https://github.com/nnonaka/minix.git
    git -C "$src" fetch --depth=1 origin "$revision"
    git -C "$src" checkout --detach FETCH_HEAD
    test "$(git -C "$src" rev-parse HEAD)" = "$revision"
    cd "$src"
    curl -fsSL https://ftp.gnu.org/gnu/texinfo/texinfo-4.8.tar.bz2 -o gnu/dist/texinfo-4.8.tar.bz2
    curl -fsSL https://ftp.gnu.org/gnu/binutils/binutils-2.34.tar.bz2 -o external/gpl3/binutils/binutils-2.34.tar.bz2
    sha256sum --check <<'CHECKSUMS'
f6bb61fb9c1d6a65523c786a4a74ab61e455420469e09a86929f2d403d9a21bb  gnu/dist/texinfo-4.8.tar.bz2
89f010078b6cf69c23c27897d686055ab89b198dddf819efb0a4f2c38a0b36e6  external/gpl3/binutils/binutils-2.34.tar.bz2
CHECKSUMS
    sh gnu/dist/fetch.sh
    sh external/gpl3/binutils/fetch.sh
    # Texinfo's older host detection predates aarch64 build hosts.
    cp external/gpl3/binutils/dist/config.guess external/gpl3/binutils/dist/config.sub gnu/dist/texinfo/
    ./build.sh -U -u -mamd64 -j"$jobs" -O "$work_dir/obj" \
        -T "$prefix/tools" -D "$prefix/sysroot" -R "$prefix/release" release

    mkdir -p "$work_dir/image-inputs"
    cat > "$work_dir/image-inputs/rc.local" <<'GUEST'
# Extract only the generated build subtree, with its original absolute path.
if mount -r -t isofs /dev/c0d1 /mnt &&
    (cd / && tar xpf /mnt/build.tar) && umount /mnt; then
    echo MINIX_CI_PAYLOAD_READY
else
    echo MINIX_CI_PAYLOAD_FAILED
    return 1
fi
GUEST
    printf './etc/rc.local type=file mode=0644 uname=root gname=wheel\n' > "$work_dir/image-inputs/spec"
    # Entry 3 in this pinned boot menu selects the serial console.
    sed -i 's/^default=1$/default=3/; s/^timeout=10$/timeout=1/' \
        distrib/amd64/liveimage/emuimage/boot.cfg.in
    ./build.sh -U -u -mamd64 -j"$jobs" -O "$work_dir/obj" \
        -T "$prefix/tools" -D "$prefix/sysroot" -R "$prefix/release" \
        -V "IMGFILE_EXTRA=$work_dir/image-inputs/rc.local etc/rc.local" \
        -V "SPEC_EXTRA=$work_dir/image-inputs/spec" live-image
    version=$(sh sys/conf/osrelease.sh)
    gzip -dc "$prefix/release/images/Minix-$version-x86_64-live.img.gz" > "$prefix/minix.img"
    printf '%s\n' "$revision" > "$prefix/source-revision"
fi

# Save the prepared SDK and image before project checks can fail.
if [ "${1-}" = --prepare ]; then
    exit 0
fi

printf 'MINIX UEFIX64 source %s\n' "$revision"
"$prefix/tools/bin/x86_64-elf64-minix-clang" --version
qemu-system-x86_64 --version
build_dir="$work_dir/progpath"
serial_socket="$work_dir/serial.sock"
cmake -S "$repo_dir" -B "$build_dir" \
    -DCMAKE_TOOLCHAIN_FILE="$repo_dir/.github/toolchains/minix.cmake" \
    "-DCMAKE_CROSSCOMPILING_EMULATOR=python3;$script_dir/minix-exec.py;$serial_socket;$build_dir" \
    -DCMAKE_BUILD_TYPE=Debug -DPROGPATH_UTF8="${PROGPATH_UTF8_MODE:?}"
cmake --build "$build_dir" --parallel "$jobs"

mkdir -p "$work_dir/payload"
tar --format=ustar -C / -cf "$work_dir/payload/build.tar" "${build_dir#/}"
genisoimage -quiet -R -o "$work_dir/payload.iso" "$work_dir/payload"
cp /usr/share/OVMF/OVMF_VARS_4M.fd "$work_dir/ovmf-vars.fd"
accelerator=tcg
if [ "$(uname -m)" = x86_64 ] && [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
    accelerator=kvm
fi
qemu-system-x86_64 -machine "q35,accel=$accelerator" -cpu qemu64 -m 1024 -smp 1 \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
    -drive "if=pflash,format=raw,file=$work_dir/ovmf-vars.fd" \
    -drive "if=none,id=system,format=raw,file=$prefix/minix.img" -device ide-hd,drive=system,bus=ide.0 \
    -drive "if=none,id=payload,format=raw,media=cdrom,readonly=on,file=$work_dir/payload.iso" \
    -device ide-cd,drive=payload,bus=ide.1 \
    -serial "unix:$serial_socket,server=on,wait=off" \
    -snapshot -nic none -display none -monitor none -no-reboot > "$work_dir/qemu.log" 2>&1 &
vm_pid=$!
stop_vm() {
    # A failed boot may already have terminated the VM.
    kill "$vm_pid" 2>/dev/null || :
    wait "$vm_pid" 2>/dev/null || :
    cat "$work_dir/qemu.log"
}
trap stop_vm EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
python3 "$script_dir/minix-exec.py" --boot "$serial_socket"
ctest --test-dir "$build_dir" --output-on-failure --verbose --no-tests=error -j1
