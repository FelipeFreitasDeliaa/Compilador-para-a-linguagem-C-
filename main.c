/* ==========================================================================
 * main.c  -  Programa principal do compilador C-
 *
 * Ordem da compilacao:
 *   1. o parser le o programa, pedindo os tokens ao scanner um a um, e
 *      monta a AST (um erro lexico interrompe tudo ali mesmo);
 *   2. se nao houver erros sintaticos, a tabela de simbolos e preenchida
 *      percorrendo a AST e a analise semantica e feita;
 *   3. sao impressos os erros semanticos (se houver), a tabela de simbolos
 *      e a AST;
 *   4. se nao houver erros semanticos, o codigo intermediario e gerado e
 *      impresso.
 *
 * Uso:  cminus arquivo.cm
 * ========================================================================== */
#include <stdio.h>
#include <stdlib.h>
#include "parser.tab.h"   /* tipo No e funcoes da AST (definidos no parser.y) */
#include "tabela.h"       /* tabela de simbolos */
#include "semantico.h"    /* analisador semantico */
#include "codigo.h"       /* gerador de codigo intermediario */

/* do scanner (lex.yy.c) */
extern FILE *yyin;

/* do parser (parser.tab.c) */
int yyparse(void);
extern int erros_sintaticos;
extern No *arvore_sintatica;

/* Alguns editores do Windows salvam arquivos UTF-8 com 3 bytes invisiveis
   no inicio (o "BOM"). Se o arquivo tiver o BOM, ele e pulado; senao, a
   leitura volta para o comeco do arquivo. */
static void pula_bom(FILE *arquivo) {
    unsigned char bom[3];
    if (fread(bom, 1, 3, arquivo) != 3 ||
        bom[0] != 0xEF || bom[1] != 0xBB || bom[2] != 0xBF) {
        rewind(arquivo);
    }
}

int main(int argc, char **argv) {
    int erros_semanticos;

    if (argc < 2) {
        fprintf(stderr, "Uso: %s arquivo.cm\n", argv[0]);
        return 1;
    }

    yyin = fopen(argv[1], "r");
    if (yyin == NULL) {
        perror(argv[1]);
        return 1;
    }
    pula_bom(yyin);

    /* Analise sintatica. O parser pede os tokens ao scanner um a um.
       (Um erro lexico encerra o programa ali mesmo, dentro do scanner.) */
    yyparse();

    if (erros_sintaticos > 0) {
        /* com erro de sintaxe a arvore fica incompleta, entao nao e impressa */
        fclose(yyin);
        return 1;
    }

    /* Tabela de simbolos: preenchida percorrendo a AST. Aqui ja aparecem
       os erros de nome nao declarado e de declaracao duplicada. */
    constroi_tabela(arvore_sintatica);

    /* Analise semantica: tipos, chamadas, return e regras do main */
    analisa_semantica(arvore_sintatica);

    erros_semanticos = total_erros_semanticos();
    if (erros_semanticos > 0) {
        imprime_erros_semanticos();
        printf("\n");
    }

    /* Com ou sem erros semanticos, a tabela e a AST estao completas,
       entao sao impressas (opcao B). */
    printf("===== TABELA DE SIMBOLOS =====\n\n");
    imprime_tabela();

    printf("\n===== ARVORE SINTATICA ABSTRATA (AST) =====\n\n");
    printTree(arvore_sintatica);

    /* Com erros semanticos o programa e invalido: o codigo intermediario
       so e gerado quando nao ha erros. */
    if (erros_semanticos == 0) {
        gera_codigo(arvore_sintatica);
        printf("\n===== CODIGO INTERMEDIARIO (3 ENDERECOS) =====\n\n");
        print_quads();
        clear_quads();
    }

    libera_erros_semanticos();
    libera_tabela();
    freeAST(arvore_sintatica);
    fclose(yyin);
    return erros_semanticos == 0 ? 0 : 1;
}
