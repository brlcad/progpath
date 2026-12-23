#ifndef PROGPATH_TEST_PATH_COMPARE_H
#define PROGPATH_TEST_PATH_COMPARE_H

#ifdef __CYGWIN__
#  include <sys/stat.h>
#endif

static int test_paths_equal(const char *left, const char *right) {
#ifdef __CYGWIN__
  /* Win32 and Cygwin use different drive names, and /proc/self/exe omits .exe. */
  struct stat a, b;
  return stat(left, &a) == 0 && stat(right, &b) == 0 &&
         a.st_dev == b.st_dev && a.st_ino == b.st_ino;
#else
  /* CTest's PWD uses '/', while Windows getcwd() returns '\\'. */
  for (; *left && *right; ++left, ++right) {
    if (*left == *right)
      continue;
#  ifdef _WIN32
    if ((*left == '/' || *left == '\\') && (*right == '/' || *right == '\\'))
      continue;
#  endif
    return 0;
  }
  return *left == *right;
#endif
}

#endif
