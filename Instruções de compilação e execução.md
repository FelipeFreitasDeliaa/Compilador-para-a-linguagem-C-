# Instruções de compilação e execução

## Requisitos

- `gcc` (MinGW, no Windows)
- `win_bison` e `win_flex` (WinFlexBison), de preferência no PATH
- `mingw32-make` (opcional, para usar o Makefile)

## Compilação

Com o Makefile:

```
mingw32-make
```

Ou com os comandos manuais:

```
win_bison -d parser.y -o parser.tab.c
win_flex -o lex.yy.c scanner.l
gcc parser.tab.c lex.yy.c tabela.c semantico.c codigo.c main.c -o cminus.exe
```

Para apagar os arquivos gerados (`parser.tab.c`, `parser.tab.h`, `lex.yy.c` e `cminus.exe`):

```
mingw32-make clean
```

## Execução

```
.\cminus.exe arquivo.txt
```

Exemplo:

```
.\cminus.exe exemplos\teste.txt
```

O arquivo de entrada pode ter qualquer extensão (`.cm`, `.txt`, ...).

## Saída

- **Programa sem erros:** tabela de símbolos, AST e código intermediário de três endereços.
- **Erro léxico:** a compilação é interrompida com `ERRO LEXICO: "lexema" - LINHA: X`.
- **Erros sintáticos:** `ERRO SINTATICO: token inesperado "x", esperado "y" - LINHA: X` (o parser se recupera e mostra todos os erros).
- **Erros semânticos:** `ERRO SEMANTICO: identificador "id" - LINHA: X (motivo)`, seguidos da tabela de símbolos e da AST.
