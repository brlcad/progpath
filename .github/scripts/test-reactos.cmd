@echo off
setlocal EnableExtensions DisableDelayedExpansion

if "%~1"=="" goto failed
pushd "%~1" || goto failed
set "expected_tests="
if exist expected-test-count.txt set /p expected_tests=<expected-test-count.txt
if not defined expected_tests (
  echo ERROR: missing expected test count
  goto failed
)
if exist tests\utf8-staging (
  restore-reactos-utf8.exe || goto failed
)
set "tests_run=0"

rem Discover binaries so newly added executable tests are included automatically.
for /r tests %%t in (test_*.exe) do (
  call :run_test "%%t" || goto failed
  set /a tests_run+=1 >nul
)
if "%tests_run%"=="0" (
  echo ERROR: no test executables found
  goto failed
)
if not "%tests_run%"=="%expected_tests%" (
  echo ERROR: expected %expected_tests% test executables, ran %tests_run%
  goto failed
)

set "PWD=%CD%"
progpath.exe >demo-output.txt 2>&1
set "demo_result=%errorlevel%"
type demo-output.txt
if not "%demo_result%"=="0" goto failed
find "ERROR:" demo-output.txt >nul
if errorlevel 2 goto failed
if not errorlevel 1 goto failed
rem ReactOS findstr lacks regex support; check the exact absolute path instead.
find /i "Program executable is [ %CD%\progpath.exe ]" demo-output.txt >nul || goto failed
echo PASS: %tests_run% test executables and demo output
popd
exit 0

:failed
rem EXIT /B loses the batch status in ReactOS; this script runs in cmd /c.
exit 1

:run_test
setlocal
pushd "%~dp1" || exit /b 1
rem Match CTest's startup directory, including the Unicode test directory.
set "PWD=%CD%"
if /i "%~nx1"=="test_method_priority.exe" set "PROGPATH_DEBUG=0"
echo Running %~f1
"%~f1"
set "test_result=%errorlevel%"
popd
endlocal & exit /b %test_result%
