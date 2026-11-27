#!/bin/sh
set -eu
set -f

repo_dir=$(git rev-parse --show-toplevel)
script_dir="$repo_dir/.github/scripts"
work_dir="${RUNNER_TEMP:?}/rtems-build"
prefix="${RTEMS_PREFIX:?}"
bsp=sparc-rtems6-erc32
version=6.3
jobs=2
mkdir -p "$work_dir"

# Release archives include the version metadata absent from the Git tags.
if [ ! -f "$prefix/lib/pkgconfig/$bsp.pc" ]; then
    cd "$work_dir"
    release_url="https://ftp.rtems.org/pub/rtems/releases/6/$version/sources"
    curl -fsSL "$release_url/rtems-source-builder-$version.tar.xz" -o "rtems-source-builder-$version.tar.xz"
    curl -fsSL "$release_url/rtems-$version.tar.xz" -o "rtems-$version.tar.xz"
    sha512sum --check <<CHECKSUMS
0e8e7faddeeba8e1d754a738319de79913a1432191efa8801fbbcc761f7bd912c8f28d37287732c3956a7cf4b26d3f535b671f28bf6f1884ced95395098cecf3  rtems-source-builder-$version.tar.xz
e54fc431b2db19b77c8cd4d4ca1cb1450e698c22d94f0473ca1bcdd982f0945a76e97122ac015042d2fd1a36c1093f58fc9fa36b8ae949a1368a332448e475d3  rtems-$version.tar.xz
CHECKSUMS
    tar -xf "rtems-source-builder-$version.tar.xz"
    tar -xf "rtems-$version.tar.xz"
    (cd "rtems-source-builder-$version/rtems" && ../source-builder/sb-set-builder --prefix="$prefix" --jobs="$jobs" 6/rtems-sparc)
    cd "rtems-$version"
    printf '[sparc/erc32]\nRTEMS_POSIX_API = True\nBUILD_TESTS = False\n' > config.ini
    PATH="$prefix/bin:$PATH" ./waf configure --prefix="$prefix"
    PATH="$prefix/bin:$PATH" ./waf build -j"$jobs"
    PATH="$prefix/bin:$PATH" ./waf install
fi

# Save the completed SDK before compile checks can fail.
if [ "${1-}" = --prepare ]; then
    exit 0
fi

export PATH="$prefix/bin:$PATH"
export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig"
bsp_cflags=$(pkg-config --cflags "$bsp")
bsp_ldflags=$(pkg-config --libs "$bsp")
bsp_version=$(pkg-config --modversion "$bsp")
sparc-rtems6-gcc --version
printf 'RTEMS BSP %s %s\n' "$bsp" "$bsp_version"
printf 'BSP compiler flags: %s\nBSP linker flags: %s\n' "$bsp_cflags" "$bsp_ldflags"

# pkg-config supplies a whitespace-separated compiler argument list.
# shellcheck disable=SC2086
set -- $bsp_cflags
sparc-rtems6-gcc "$@" -c "$script_dir/rtems-init.c" -o "$work_dir/rtems-init.o"
export CFLAGS="$bsp_cflags"
export CXXFLAGS="$bsp_cflags"
export LDFLAGS="$bsp_ldflags \"$work_dir/rtems-init.o\""
cmake -S "$repo_dir" -B "$work_dir/progpath" \
    -DCMAKE_TOOLCHAIN_FILE="$repo_dir/.github/toolchains/rtems.cmake" \
    -DCMAKE_BUILD_TYPE=Debug -DPROGPATH_UTF8="${PROGPATH_UTF8_MODE:?}"
ctest --test-dir "$work_dir/progpath" --output-on-failure --no-tests=error \
    -R '^validate_config_symbols$'
set -- progpath-static test_basic test_cpp test_single_header_c \
    test_single_header_cpp test_single_header_split
if [ "$PROGPATH_UTF8_MODE" = ON ]; then
    set -- "$@" test_utf8_compiled test_utf8_header
fi
cmake --build "$work_dir/progpath" --parallel "$jobs" --target "$@"
