@echo off
REM ==========================================================
REM  build.bat - compila o compilador C-
REM  Etapa 4: parser com a AST (bison) + scanner (flex) + tabela de simbolos + main
REM  Uso (no PowerShell ou no cmd):  .\build.bat
REM ==========================================================

REM Entra na pasta deste build.bat, de onde quer que ele seja chamado
pushd "%~dp0"

REM Procura o win_bison e o win_flex: primeiro no PATH, depois na pasta
REM winflexbison que fica ao lado da pasta do projeto (..\winflexbison)
set BISON=win_bison
set FLEX=win_flex
where win_bison >nul 2>nul || set BISON=..\winflexbison\win_bison.exe
where win_flex  >nul 2>nul || set FLEX=..\winflexbison\win_flex.exe

"%BISON%" -d parser.y -o parser.tab.c || goto erro
"%FLEX%" -o lex.yy.c scanner.l || goto erro
gcc -Wall -o cminus.exe parser.tab.c lex.yy.c tabela.c main.c || goto erro

echo Compilacao concluida: cminus.exe
goto fim

:erro
echo *** Falha na compilacao ***

:fim
popd
