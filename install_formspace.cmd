@echo off
setlocal

pushd "%~dp0" || exit /b 1

call vagrant halt -f
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" goto :failed

call vagrant destroy -f
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" goto :failed

call vagrant up
set "EXIT_CODE=%ERRORLEVEL%"
popd
exit /b %EXIT_CODE%

:failed
popd
exit /b %EXIT_CODE%
