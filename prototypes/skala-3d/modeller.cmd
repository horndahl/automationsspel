@echo off
rem Genererar om modellerna i models/ fran blender/make_models.py
"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python "%~dp0blender\make_models.py"
