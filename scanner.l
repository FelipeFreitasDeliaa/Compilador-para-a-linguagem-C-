%option noyywrap
%option yylineno
%option nounput
%option noinput

%{
/* ==========================================================================
 * scanner.l  -  Analisador lexico (scanner) da linguagem C-
 *
 * Convencoes lexicas do C- (Apendice A.1 do Louden):
 *   palavras-chave : else  if  int  return  void  while
 *   simbolos       : +  -  *  /  <  <=  >  >=  ==  !=  =  ;  ,  (  )  [  ]  {  }
 *   ID             : letra (letra | digito | _)*
 *                    (comeca com letra; depois pode ter letras, digitos e '_';
 *                    maiusculas != minusculas). Regra definida pelo professor:
 *                    o Apendice A.1 so permite letras.
 *   NUM            : digito digito*   (somente inteiros)
 *   comentarios    : entre barra-asterisco e asterisco-barra, podem ocupar
 *                    varias linhas e NAO podem ser aninhados
 *   espacos, tabulacoes e quebras de linha sao ignorados
 *
 * Em caso de erro lexico, a compilacao e interrompida com a mensagem:
 *   ERRO LEXICO: "lexema" - LINHA: X
 * ========================================================================== */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "parser.tab.h"   /* codigos dos tokens, gerado pelo Bison a partir do parser.y */

/* O flex normalmente chama a funcao do scanner de yylex(). Aqui ela se chama
   proximo_token(), e o yylex() que o parser chama fica no fim deste arquivo:
   ele pega o proximo token e anota a linha dele para o parser. */
#define YY_DECL static int proximo_token(void)

int linha_ultimo_token = 1; /* linha do ultimo token (para erros no fim do arquivo) */

/* linha onde comecou o comentario aberto (para o erro de comentario nao fechado) */
static int linha_inicio_comentario = 0;

static void erro_lexico(const char *lexema, int linha);
%}

LETRA   [a-zA-Z]
DIGITO  [0-9]

    /* estado exclusivo usado enquanto o scanner esta dentro de um comentario */
%x COMENTARIO

%%

    /* ---------------- comentarios ---------------- */
"/*"                    { linha_inicio_comentario = yylineno; BEGIN(COMENTARIO); }
<COMENTARIO>"*/"        { BEGIN(INITIAL); }
<COMENTARIO>[^*\n]+     { /* ignora o texto do comentario */ }
<COMENTARIO>"*"         { /* ignora um '*' que nao fecha o comentario */ }
<COMENTARIO>\n          { /* ignora (o yylineno conta a linha sozinho) */ }
<COMENTARIO><<EOF>>     { erro_lexico("/*", linha_inicio_comentario); }

    /* ---------------- palavras-chave ----------------
       Vem ANTES da regra de ID: "if" casa com as duas regras com o mesmo
       tamanho, e nesse empate o flex escolhe a regra que aparece primeiro. */
"else"                  { return T_ELSE;   }
"if"                    { return T_IF;     }
"int"                   { return T_INT;    }
"return"                { return T_RETURN; }
"void"                  { return T_VOID;   }
"while"                 { return T_WHILE;  }

    /* ---------------- simbolos especiais ---------------- */
"+"                     { return T_MAIS;        }
"-"                     { return T_MENOS;       }
"*"                     { return T_MULT;        }
"/"                     { return T_DIV;         }
"<="                    { return T_MENORIGUAL;  }
"<"                     { return T_MENOR;       }
">="                    { return T_MAIORIGUAL;  }
">"                     { return T_MAIOR;       }
"=="                    { return T_IGUAL;       }
"!="                    { return T_DIFERENTE;   }
"="                     { return T_ATRIB;       }
";"                     { return T_PV;          }
","                     { return T_VIRGULA;     }
"("                     { return T_APAR;        }
")"                     { return T_FPAR;        }
"["                     { return T_ACOL;        }
"]"                     { return T_FCOL;        }
"{"                     { return T_ACHAVE;      }
"}"                     { return T_FCHAVE;      }

    /* ---------------- identificadores e numeros ---------------- */
{LETRA}({LETRA}|{DIGITO}|_)*   { yylval.nome = strdup(yytext); return T_ID; }
{DIGITO}+               { yylval.valor = atoi(yytext);   return T_NUM; }

    /* ---------------- erros lexicos ----------------
       Numero real (ex.: 3.14): C- so tem inteiros. */
{DIGITO}+"."{DIGITO}*   { erro_lexico(yytext, yylineno); }

    /* Palavra que nao e um ID nem um NUM validos:
         - comeca com digito e continua com letras ou '_' (ex.: 2abc, 1_x);
         - comeca com '_' (ex.: _x), pois o ID tem que comecar com letra;
         - tem letras acentuadas (ex.: media com acento).
       Como o flex escolhe o casamento MAIS LONGO, "2abc" cai aqui (tamanho 4)
       e nao na regra de NUM (que so pegaria "2"). Para um ID valido, como
       "x1", as duas regras pegam o mesmo tamanho, e no empate vale a regra
       que vem primeiro: a de ID.
       \x80-\xFF sao os bytes das letras acentuadas em UTF-8 (ex.: e com acento
       agudo ocupa 2 bytes); assim a palavra inteira aparece na mensagem. */
[a-zA-Z0-9_\x80-\xFF]+   { erro_lexico(yytext, yylineno); }

    /* ---------------- espacos em branco ----------------
       O \r aparece no fim das linhas de arquivos criados no Windows. */
[ \t\r\n]+              { /* ignora */ }

    /* ---------------- qualquer outro caractere ----------------
       Ex.: @ # $ % & | ! (o '!' sozinho, sem '=') */
.                       { erro_lexico(yytext, yylineno); }

%%

/* Funcao chamada pelo parser (Bison) sempre que ele precisa do proximo token.
   Devolve 0 no fim do arquivo. */
int yylex(void) {
    int token = proximo_token();
    if (token != 0) {
        linha_ultimo_token = yylineno;
        yylloc.first_line = yylloc.last_line = yylineno;   /* linha do token, para o parser */
    }
    return token;
}

static void erro_lexico(const char *lexema, int linha) {
    printf("ERRO LEXICO: \"%s\" - LINHA: %d\n", lexema, linha);
    exit(1);    /* o enunciado pede para interromper a compilacao */
}
