#                C H E C K P R O G P A T H . C M A K E
# progpath
#
# Copyright (c) 2021-2026 Christopher Sean Morrison
#
# Permission is hereby granted, free of charge, to any person
# obtaining a copy of this software and associated documentation files
# (the "Software"), to deal in the Software without restriction,
# including without limitation the rights to use, copy, modify, merge,
# publish, distribute, sublicense, and/or sell copies of the Software,
# and to permit persons to whom the Software is furnished to do so,
# subject to the following conditions:
#
# The above copyright notice and this permission notice shall be
# included in all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
# EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
# MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
# NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS
# BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN
# ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
# CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.
###

include(CheckIncludeFile)
include(CheckFunctionExists)
include(CheckSymbolExists)
include(CheckCSourceCompiles)
include(CheckStructHasMember)

function(CHECK_PROG_PATH)

  set (cflags CFLAGS)
  cmake_parse_arguments(CHECK_PP "" "" "${cflags}" ${ARGN})

  # make sure application cflags are used during feature testing
  if (CHECK_PP_CFLAGS)
    set (CMAKE_REQUIRED_FLAGS ${CHECK_PP_CFLAGS})
  endif (CHECK_PP_CFLAGS)

  find_library(BSD_LIBRARY bsd)
  if (BSD_LIBRARY)
    set(PP_LIBRARIES ${PP_LIBRARIES} ${BSD_LIBRARY})
    set(CMAKE_REQUIRED_LIBRARIES "${BSD_LIBRARY}")
  endif (BSD_LIBRARY)

  find_library(C_LIBRARY c)
  if (C_LIBRARY)
    set(PP_LIBRARIES ${PP_LIBRARIES} ${C_LIBRARY})
    set(CMAKE_REQUIRED_LIBRARIES "${C_LIBRARY}")
  endif (C_LIBRARY)

  set(PROGPATH_LIBRARIES ${PP_LIBRARIES} CACHE STRING "ProgPath libraries")
  mark_as_advanced(PROGPATH_LIBRARIES)

  # sys/sysctl.h requires special attention because several platforms
  # don't present it usably out of the box without other types and
  # headers.
  check_c_source_compiles("typedef void *rusage_info_t;\ntypedef unsigned char u_char;\ntypedef unsigned int u_int;\ntypedef unsigned long u_long;\ntypedef unsigned short u_short;\n#define SOCK_MAXADDRLEN 255\n#include <sys/types.h>\n#include <sys/sysctl.h>\nint main() { return 0; }" HAVE_SYS_SYSCTL_H)
  # check_include_file("sys/sysctl.h" HAVE_SYS_SYSCTL_H)

  # headers with potentially relevant API
  check_include_file("FindDirectory.h" HAVE_FINDDIRECTORY_H)
  check_include_file("ctype.h" HAVE_CTYPE_H)
  check_include_file("direct.h" HAVE_DIRECT_H)
  check_include_file("dlfcn.h" HAVE_DLFCN_H)
  check_include_file("fcntl.h" HAVE_FCNTL_H)
  check_include_file("mach-o/dyld.h" HAVE_MACH_O_DYLD_H)
  check_include_file("procinfo.h" HAVE_PROCINFO_H)
  check_include_file("sys/auxv.h" HAVE_SYS_AUXV_H)
  check_include_file("sys/ioctl.h" HAVE_SYS_IOCTL_H)
  check_include_file("sys/param.h" HAVE_SYS_PARAM_H)
  check_include_file("sys/procfs.h" HAVE_SYS_PROCFS_H)
  check_include_file("sys/stat.h" HAVE_SYS_STAT_H)
  check_include_file("sys/types.h" HAVE_SYS_TYPES_H)
  check_include_file("sys/wait.h" HAVE_SYS_WAIT_H)
  check_include_file("libproc.h" HAVE_LIBPROC_H)
  check_include_file("unistd.h" HAVE_UNISTD_H)
  check_include_file("windows.h" HAVE_WINDOWS_H)
  check_include_file("io.h" HAVE_IO_H)
  check_include_file("process.h" HAVE_PROCESS_H)

  # global variables
  check_function_exists(__argv HAVE_DECL___ARGV)
  check_symbol_exists(__argv stdlib.h HAVE_DECL___ARGV2)
  check_function_exists(__progname HAVE_DECL___PROGNAME)
  check_symbol_exists(__progname stdlib.h HAVE_DECL___PROGNAME2)
  check_function_exists(__progname_full HAVE_DECL___PROGNAME_FULL)
  check_symbol_exists(__progname_full stdlib.h HAVE_DECL___PROGNAME_FULL2)
  check_function_exists(program_invocation_name HAVE_DECL_PROGRAM_INVOCATION_NAME)
  check_symbol_exists(program_invocation_name errno.h HAVE_DECL_PROGRAM_INVOCATION_NAME2)
  check_function_exists(program_invocation_short_name HAVE_DECL_PROGRAM_INVOCATION_SHORT_NAME)
  check_symbol_exists(program_invocation_short_name errno.h HAVE_DECL_PROGRAM_INVOCATION_SHORT_NAME2)

  # function declaration probes — used to conditionalize extern "C" forward-decls
  # that are needed on platforms where the function exists but its header may not
  # declare it (e.g. old Solaris, some BSDs without the right includes)
  check_symbol_exists(getprogname "stdlib.h" HAVE_DECL_GETPROGNAME)
  check_symbol_exists(getexecname "stdlib.h" HAVE_DECL_GETEXECNAME)
  check_symbol_exists(chdir "unistd.h" HAVE_DECL_CHDIR)
  # proc_pidpath — check libproc.h first, then fall back to source compile
  if (HAVE_LIBPROC_H)
    check_symbol_exists(proc_pidpath "libproc.h" HAVE_DECL_PROC_PIDPATH)
  else ()
    check_c_source_compiles(
      "#include <sys/types.h>\nint proc_pidpath(int, void *, unsigned int);\nint main() { return 0; }"
      HAVE_DECL_PROC_PIDPATH
    )
  endif ()

  # functions
  # Win32 declarations preserve the stdcall convention required on i386.
  check_symbol_exists(GetCurrentDirectory "windows.h" HAVE_GETCURRENTDIRECTORY)
  check_symbol_exists(GetCurrentDirectoryW "windows.h" HAVE_GETCURRENTDIRECTORYW)
  check_symbol_exists(GetModuleFileNameA "windows.h" HAVE_GETMODULEFILENAMEA)
  check_symbol_exists(GetModuleFileNameW "windows.h" HAVE_GETMODULEFILENAMEW)
  check_symbol_exists(SearchPathA "windows.h" HAVE_SEARCHPATHA)
  check_symbol_exists(WideCharToMultiByte "windows.h" HAVE_WIDECHARTOMULTIBYTE)
  check_function_exists(_NSGetExecutablePath HAVE__NSGETEXECUTABLEPATH)
  check_function_exists(_get_pgmptr HAVE__GET_PGMPTR)
  check_symbol_exists(_getcwd "direct.h" HAVE__GETCWD)
  check_function_exists(dladdr HAVE_DLADDR)
  check_function_exists(dlsym HAVE_DLSYM)
  check_function_exists(find_path HAVE_FIND_PATH)
  check_function_exists(getauxval HAVE_GETAUXVAL)
  check_symbol_exists(AT_EXECFN "sys/auxv.h" HAVE_DECL_AT_EXECFN)
  check_function_exists(getcwd HAVE_GETCWD)
  check_function_exists(getexecname HAVE_GETEXECNAME)
  check_function_exists(getprocs HAVE_GETPROCS)
  check_function_exists(getprocs64 HAVE_GETPROCS64)
  check_function_exists(getprogname HAVE_GETPROGNAME)
  check_function_exists(proc_pidpath HAVE_PROC_PIDPATH)
  check_function_exists(read HAVE_READ)
  check_function_exists(readlink HAVE_READLINK)
  check_function_exists(realpath HAVE_REALPATH)
  check_function_exists(sysctl HAVE_SYSCTL)
  check_function_exists(sysctlbyname HAVE_SYSCTLBYNAME)

  # sysctl-style symbols
  check_symbol_exists(CTL_KERN "sys/types.h;sys/sysctl.h" HAVE_DECL_CTL_KERN)
  check_symbol_exists(KERN_PROC "sys/types.h;sys/sysctl.h" HAVE_DECL_KERN_PROC)
  check_symbol_exists(KERN_PROCARGS2 "sys/types.h;sys/sysctl.h" HAVE_DECL_KERN_PROCARGS2)
  check_symbol_exists(KERN_PROCNAME "sys/types.h;sys/sysctl.h" HAVE_DECL_KERN_PROCNAME)
  check_symbol_exists(KERN_PROC_ARGS "sys/types.h;sys/sysctl.h" HAVE_DECL_KERN_PROC_ARGS)
  check_symbol_exists(KERN_PROC_ARGV "sys/types.h;sys/sysctl.h" HAVE_DECL_KERN_PROC_ARGV)
  check_symbol_exists(KERN_PROC_PATHNAME "sys/types.h;sys/sysctl.h" HAVE_DECL_KERN_PROC_PATHNAME)
  check_symbol_exists(PIOCPSINFO "sys/ioctl.h" HAVE_DECL_PIOCPSINFO)

  # procfs structures
  check_struct_has_member("struct psinfo" pr_argv sys/procfs.h HAVE_STRUCT_PSINFO)
  check_struct_has_member("struct prpsinfo" pr_fname sys/procfs.h HAVE_STRUCT_PRPSINFO)
  
  # Check known attribute support as well as syntax: some compilers silently
  # ignore constructor attributes, which would lose the startup directory.
  check_c_source_compiles(
    "#if defined(__has_attribute)\n#  if !__has_attribute(constructor) || !__has_attribute(destructor)\n#    error Automatic lifecycle attributes are unavailable\n#  endif\n#elif !defined(__GNUC__)\n#  error Automatic lifecycle attribute support cannot be established\n#endif\nstatic void init(void) {}\n__attribute__((constructor)) static void my_init(void) { init(); }\n__attribute__((destructor)) static void my_fini(void) {}\nint main(void) { return 0; }"
    HAVE_ATTRIBUTE_CONSTRUCTOR
  )
  check_c_source_compiles(
    "#ifndef _MSC_VER\n#  error The CRT section lifecycle requires an MSVC-compatible compiler\n#endif\n#pragma section(\".CRT$XCU\",read)\n#pragma section(\".CRT$XPU\",read)\nstatic void init(void) {}\n__declspec(allocate(\".CRT$XCU\")) void (* const init_ptr)(void) = init;\n__declspec(allocate(\".CRT$XPU\")) void (* const fini_ptr)(void) = init;\nint main(void) { return 0; }"
    HAVE_PRAGMA_SECTION
  )
  
endfunction(CHECK_PROG_PATH)

# Validate that every HAVE_* symbol is consistent across the header
# template, the CMake detection module, and the implementation usage
# inside the header template.  Warns at configure time if any symbol
# falls through the cracks.
function(VALIDATE_CONFIG_SYMBOLS header_template cmake_module source_file)
  set(_warnings)

  # 1. Read progpath.h.in — extract HAVE_* from #cmakedefine lines
  file(READ "${header_template}" _config_content)
  string(REGEX MATCHALL "HAVE_[A-Za-z0-9_]+" _config_symbols "${_config_content}")
  list(REMOVE_DUPLICATES _config_symbols)

  # 2. Read CheckProgPath.cmake — extract HAVE_* from check_* calls
  file(READ "${cmake_module}" _cmake_content)
  string(REGEX MATCHALL "HAVE_[A-Za-z0-9_]+" _cmake_symbols "${_cmake_content}")
  list(REMOVE_DUPLICATES _cmake_symbols)

  # 3. Read progpath.cpp — extract HAVE_* from #ifdef / #if defined() usage
  file(READ "${source_file}" _source_content)
  string(REGEX MATCHALL "HAVE_[A-Za-z0-9_]+" _source_symbols "${_source_content}")
  list(REMOVE_DUPLICATES _source_symbols)

  # Check: every symbol in config template should have a CMake check
  foreach(_sym ${_config_symbols})
    list(FIND _cmake_symbols "${_sym}" _idx)
    if (_idx EQUAL -1)
      list(APPEND _warnings "CONFIG_NO_CMAKE: ${_sym} in ${header_template} but no CMake check")
    endif()
  endforeach()

  # Check: every symbol used in source should be in config template
  foreach(_sym ${_source_symbols})
    list(FIND _config_symbols "${_sym}" _idx)
    if (_idx EQUAL -1)
      list(APPEND _warnings "SOURCE_NO_CONFIG: ${_sym} used in ${source_file} but not in ${header_template}")
    endif()
  endforeach()

  # Report
  list(LENGTH _warnings _nwarn)
  if (_nwarn GREATER 0)
    message(WARNING "validate_config_symbols: ${_nwarn} HAVE_* mismatch(es) found:")
    foreach(_w ${_warnings})
      message(WARNING "  ${_w}")
    endforeach()
    set(PROGPATH_CONFIG_WARNINGS "${_warnings}" CACHE INTERNAL "Config symbol warnings")
  else()
    message(STATUS "validate_config_symbols: all HAVE_* symbols are consistent")
    set(PROGPATH_CONFIG_WARNINGS "" CACHE INTERNAL "Config symbol warnings")
  endif()
endfunction(VALIDATE_CONFIG_SYMBOLS)
