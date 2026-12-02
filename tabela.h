/* ==========================================================================
 * tabela.h  -  Tabela de simbolos do compilador C-
 *
 * Mesma estrutura do seman2.y da aula: uma PILHA DE ESCOPOS, em que cada
 * escopo tem a sua lista encadeada de simbolos (Var). Os nomes das funcoes
 * tambem sao os do seman2.y: enter_scope, leave_scope, find_var_current,
 * find_var e declare_var.
 *
 * Diferencas em relacao ao seman2.y:
 *   - cada simbolo guarda nome, tipo e escopo (o minimo do enunciado);
 *   - ao sair de um escopo, os simbolos NAO sao apagados, porque o
 *     enunciado pede a tabela completa no final da compilacao;
 *   - a tabela e preenchida percorrendo a AST (funcao constroi_tabela).
 * ========================================================================== */
#ifndef TABELA_H
#define TABELA_H

#include "parser.tab.h"     /* tipo No (AST) e TipoDado (int/void) */

/* Um simbolo da tabela (como a struct Var do seman2.y).
   Guarda o minimo pedido no enunciado: nome, tipo e escopo. */
typedef struct Var {
    char      *nome;            /* nome do identificador                      */
    TipoDado   tipo;            /* int ou void (nas funcoes: tipo de retorno) */
    char      *escopo;          /* "global", nome da funcao, ou bloco interno */
    No        *declaracao;      /* no da AST onde o nome foi declarado (nao e
                                   impresso; a analise semantica usa para saber
                                   se e funcao, vetor etc.)                   */
    struct Var *prox;           /* proximo simbolo do MESMO escopo            */
    struct Var *prox_geral;     /* proximo na tabela completa (para imprimir) */
} Var;

/* Um escopo da pilha (como a struct Escopo do seman2.y) */
typedef struct Escopo {
    char *nome;
    Var  *vars;                 /* simbolos declarados neste escopo */
    struct Escopo *prox;        /* escopo de fora (o de baixo na pilha) */
} Escopo;

/* Operacoes da pilha de escopos (mesmos nomes do seman2.y) */
void enter_scope(const char *nome);
void leave_scope(void);
Var *find_var_current(const char *nome);   /* so no escopo atual   */
Var *find_var(const char *nome);           /* em todos, de dentro para fora */
Var *declare_var(const char *nome, TipoDado tipo, No *declaracao);

/* Preenche a tabela percorrendo a AST, imprime e libera */
void constroi_tabela(No *arvore);
void imprime_tabela(void);
void libera_tabela(void);

#endif
