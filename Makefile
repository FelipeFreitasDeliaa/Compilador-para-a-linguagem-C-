# ==========================================================
#  Makefile - compila o compilador C-
#
#  Uso no Windows (MinGW):
#      mingw32-make           compila (gera o cminus.exe)
#      mingw32-make clean     apaga os arquivos gerados
#  Em Linux, ou com o "make" instalado: make / make clean
#
#  O make so refaz o que mudou: se so o tabela.c for alterado,
#  o Bison e o Flex nao rodam de novo, so o gcc.
# ==========================================================

CC     = gcc
CFLAGS = -Wall
BISON  = win_bison
FLEX   = win_flex

EXEC    = cminus.exe
FONTES  = parser.tab.c lex.yy.c tabela.c semantico.c codigo.c main.c
HEADERS = parser.tab.h tabela.h semantico.h codigo.h
GERADOS = $(EXEC) parser.tab.c parser.tab.h lex.yy.c

# comando para apagar arquivos: "del" no Windows, "rm" no Linux
ifeq ($(OS),Windows_NT)
    APAGA = del /Q /F
else
    APAGA = rm -f
endif

# alvo padrao: o executavel do compilador
all: $(EXEC)

# 3) gcc: junta tudo no executavel
$(EXEC): $(FONTES) $(HEADERS)
	$(CC) $(CFLAGS) $(FONTES) -o $(EXEC)

# 1) Bison: gera o parser (parser.tab.c) e os tokens (parser.tab.h)
parser.tab.c parser.tab.h: parser.y
	$(BISON) -d parser.y -o parser.tab.c

# 2) Flex: gera o scanner (precisa dos tokens do parser.tab.h)
lex.yy.c: scanner.l parser.tab.h
	$(FLEX) -o lex.yy.c scanner.l

# apaga os arquivos gerados (o "-" ignora erro se algum nao existir)
clean:
	-$(APAGA) $(GERADOS)

.PHONY: all clean
