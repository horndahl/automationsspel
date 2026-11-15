@echo off
rem Startar Skala 3D. Lagg till "-- --demo" for den fardiga demofabriken.
start "" "C:\Users\hornd\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe" --path "%~dp0." %*
