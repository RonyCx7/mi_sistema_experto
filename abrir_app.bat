@echo off
title Sistema Experto - Diagnostico de PC
echo.
echo ============================================
echo   SISTEMA EXPERTO - DIAGNOSTICO DE PC
echo   Iniciando servidor SWI-Prolog...
echo ============================================
echo.

REM Iniciar el servidor Prolog en segundo plano
start "" swipl -s server.pl

REM Esperar 2 segundos para que el servidor arranque
timeout /t 2 /nobreak >nul

REM Abrir el navegador en la interfaz
start http://localhost:8080/index.html

echo Servidor activo en http://localhost:8080
echo Presione Ctrl+C o cierre esta ventana para detener.
pause >nul
