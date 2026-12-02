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
 *   ID             : letra letra*     (somente letras; maiusculas != minusculas)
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
   ele pega o proximo token e, se a listagem estiver ligada, imprime o token. */
#define YY_DECL static int proximo_token(void)

int listar_tokens = 1;    /* 1 = imprime cada token lido (o main.c pode mudar) */
int total_tokens  = 0;    /* quantos tokens foram entregues ao parser */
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
{LETRA}+                { yylval.nome  = strdup(yytext); return T_ID;  }
{DIGITO}+               { yylval.valor = atoi(yytext);   return T_NUM; }

    /* ---------------- erros lexicos ----------------
       Numero real (ex.: 3.14): C- so tem inteiros. */
{DIGITO}+"."{DIGITO}*   { erro_lexico(yytext, yylineno); }

    /* Palavra que mistura letras, digitos, '_' ou letras acentuadas
       (ex.: x1, 2abc, minha_var, media com acento).
       Pelo Apendice A, ID tem so letras sem acento e NUM so digitos, entao
       isso nao e um token valido. Como o flex escolhe o casamento MAIS LONGO,
       "x1" cai aqui (tamanho 2) e nao na regra de ID (que so pegaria "x").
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

/* Converte o codigo de um token no seu nome, para a listagem de tokens */
static const char *nome_token(int token) {
    switch (token) {
        case T_ELSE:        return "T_ELSE";
        case T_IF:          return "T_IF";
        case T_INT:         return "T_INT";
        case T_RETURN:      return "T_RETURN";
        case T_VOID:        return "T_VOID";
        case T_WHILE:       return "T_WHILE";
        case T_ID:          return "T_ID";
        case T_NUM:         return "T_NUM";
        case T_MAIS:        return "T_MAIS";
        case T_MENOS:       return "T_MENOS";
        case T_MULT:        return "T_MULT";
        case T_DIV:         return "T_DIV";
        case T_MENOR:       return "T_MENOR";
        case T_MENORIGUAL:  return "T_MENORIGUAL";
        case T_MAIOR:       return "T_MAIOR";
        case T_MAIORIGUAL:  return "T_MAIORIGUAL";
        case T_IGUAL:       return "T_IGUAL";
        case T_DIFERENTE:   return "T_DIFERENTE";
        case T_ATRIB:       return "T_ATRIB";
        case T_PV:          return "T_PV";
        case T_VIRGULA:     return "T_VIRGULA";
        case T_APAR:        return "T_APAR";
        case T_FPAR:        return "T_FPAR";
        case T_ACOL:        return "T_ACOL";
        case T_FCOL:        return "T_FCOL";
        case T_ACHAVE:      return "T_ACHAVE";
        case T_FCHAVE:      return "T_FCHAVE";
        default:            return "T_DESCONHECIDO";
    }
}

/* Funcao chamada pelo parser (Bison) sempre que ele precisa do proximo token.
   Devolve 0 no fim do arquivo. */
int yylex(void) {
    int token = proximo_token();
    if (token != 0) {
        total_tokens++;
        linha_ultimo_token = yylineno;
        yylloc.first_line = yylloc.last_line = yylineno;   /* linha do token, para o parser */
        if (listar_tokens)
            printf("%-7d %-15s %s\n", yylineno, nome_token(token), yytext);
    }
    return token;
}

static void erro_lexico(const char *lexema, int linha) {
    printf("ERRO LEXICO: \"%s\" - LINHA: %d\n", lexema, linha);
    exit(1);    /* o enunciado pede para interromper a compilacao */
}
