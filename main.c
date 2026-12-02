/* ==========================================================================
 * main.c  -  Programa principal do compilador C-
 *
 * ETAPA 4: chama o parser (que chama o scanner a cada token e monta a AST);
 * se nao houver erros sintaticos, preenche a tabela de simbolos percorrendo
 * a AST e imprime, nesta ordem (a do enunciado): a tabela e a AST.
 * Por enquanto a listagem de tokens continua ligada.
 * Nas proximas etapas este arquivo vai chamar o analisador semantico e o
 * gerador de codigo intermediario.
 *
 * Uso:  cminus arquivo.cm
 * ========================================================================== */
#include <stdio.h>
#include <stdlib.h>
#include "parser.tab.h"   /* tipo No e funcoes da AST (definidos no parser.y) */
#include "tabela.h"       /* tabela de simbolos */

/* do scanner (lex.yy.c) */
extern FILE *yyin;
extern int   listar_tokens;
extern int   total_tokens;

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

    if (listar_tokens) {
        printf("%-7s %-15s %s\n", "LINHA", "TOKEN", "LEXEMA");
        printf("------- --------------- ----------\n");
    }

    /* Analise sintatica. O parser pede os tokens ao scanner um a um.
       (Um erro lexico encerra o programa ali mesmo, dentro do scanner.) */
    yyparse();

    if (listar_tokens)
        printf("\nTotal de tokens: %d\n", total_tokens);

    if (erros_sintaticos > 0) {
        /* com erro de sintaxe a arvore fica incompleta, entao nao e impressa */
        printf("\nAnalise sintatica concluida com %d erro(s).\n", erros_sintaticos);
        fclose(yyin);
        return 1;
    }

    printf("\nAnalise sintatica concluida: nenhum erro encontrado.\n");

    /* Tabela de simbolos: preenchida percorrendo a AST */
    constroi_tabela(arvore_sintatica);

    printf("\n===== TABELA DE SIMBOLOS =====\n\n");
    imprime_tabela();

    printf("\n===== ARVORE SINTATICA ABSTRATA (AST) =====\n\n");
    printTree(arvore_sintatica);

    libera_tabela();
    freeAST(arvore_sintatica);
    fclose(yyin);
    return 0;
}
