# Changelog

All notable changes to `progpath` should be documented in this file.

## Unreleased

- Both path queries now return complete results in native and UTF-8 mode.
  A short caller buffer fails with `ERANGE` and an empty result. Callers
  that previously relied on truncation should request allocation or resize.
- Capture the working directory at automatic initialization. Executable
  discovery selects the same path with or without diagnostic enumeration.

- Add an opt-in `PROGPATH_UTF8` build contract with strict Windows
  UTF-16 conversion, validation on byte-oriented platforms, compile-time
  capability errors, and non-ASCII path tests across the platform matrix.
- Prioritize authoritative operating-system executable-path APIs ahead of
  invocation-name and `PATH`-search fallbacks.
- Convert the public distribution artifact to a configured single-header
  `progpath.h` with `PROGPATH_IMPLEMENTATION`.
- Keep compiled shared/static/package flows backed by the single-header
  implementation.
- Add direct single-header tests and installed-header consumer coverage.
- Install package documentation alongside headers and libraries.
- Add an installed `progpath(3)` man page for API discovery.
