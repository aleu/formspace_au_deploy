@echo off
setlocal

pushd "%~dp0" || exit /b 1
call vagrant halt -f
set "EXIT_CODE=%ERRORLEVEL%"
popd
exit /b %EXIT_CODE%
