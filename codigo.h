/* ==========================================================================
 * codigo.h  -  Gerador de codigo intermediario (codigo de tres enderecos)
 *
 * Mesma estrutura do quad.y da aula: cada instrucao e guardada como uma
 * QUADRUPLA (op, arg1, arg2, res), criada pela funcao emit(); os
 * temporarios sao criados por newtemp(); generate_quads() percorre a AST
 * de uma expressao e devolve o "lugar" (variavel, numero ou temporario)
 * onde fica o resultado; print_quads() imprime tudo.
 *
 * A notacao do codigo de tres enderecos e a do material de apoio de GCI
 * (com os temporarios escritos como $t1, $t2..., como no quad.y):
 *   $t1 = c * d            $t1 = (a == b)         x = $t2
 *   ifFalse $t1 goto _L1   goto _L2               _L1:
 *   param x                $t3 = call f, 2        return $t3
 *   $t4 = i * 4            $t5 = v[$t4]           v[$t4] = $t5
 *   L_gcd:   (rotulo do inicio de uma funcao)
 * ========================================================================== */
#ifndef CODIGO_H
#define CODIGO_H

#include "parser.tab.h"     /* tipo No (AST) */

/* Uma instrucao de tres enderecos (como a struct Quad do quad.y) */
typedef struct {
    char *op;
    char *arg1;
    char *arg2;
    char *res;
} Quad;

/* Gera as quadruplas do programa inteiro, percorrendo a AST */
void gera_codigo(No *arvore);

/* Imprime o codigo de tres enderecos (com a quadrupla ao lado) e libera */
void print_quads(void);
void clear_quads(void);

#endif
