/* ==========================================================================
 * semantico.h  -  Analisador semantico do compilador C-
 *
 * Verificacoes (enunciado + Apendice A.2 do Louden):
 *   - identificador nao declarado              (detectado pela tabela.c)
 *   - declaracao duplicada no mesmo escopo     (detectado pela tabela.c)
 *   - incompatibilidade de tipos em expressoes e atribuicoes
 *   - chamadas de funcao (numero e tipo dos argumentos)
 *   - regras de main(), input() e output()
 *
 * Mensagem de erro (formato do enunciado, com o motivo entre parenteses):
 *   ERRO SEMANTICO: identificador "id" - LINHA: X (motivo)
 * ========================================================================== */
#ifndef SEMANTICO_H
#define SEMANTICO_H

#include "parser.tab.h"     /* tipo No (AST) */

/* Registra um erro semantico (os erros sao impressos depois, em ordem de linha) */
void erro_semantico(const char *id, int linha, const char *motivo);

/* Verifica tipos e regras percorrendo a AST.
   Deve ser chamada DEPOIS de constroi_tabela(), que liga cada uso de um
   nome a sua declaracao. */
void analisa_semantica(No *arvore);

/* Quantidade de erros encontrados, impressao e liberacao */
int  total_erros_semanticos(void);
void imprime_erros_semanticos(void);
void libera_erros_semanticos(void);

#endif
