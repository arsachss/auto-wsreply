@echo off
REM Creates the Flutter project and copies the Auto Reply source into it.
cd /d "%~dp0"
call flutter create --org com.autoreply --platforms android auto_reply || exit /b 1
xcopy /E /Y /I overlay auto_reply >nul
cd auto_reply
call flutter pub get
echo Done. Connect your Android phone and run:  cd auto_reply ^&^& flutter run
