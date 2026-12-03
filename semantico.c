/* ==========================================================================
 * semantico.c  -  Analisador semantico: tipos e regras do C-
 *
 * Funciona como o typeCheck do Louden: percorre a AST depois que a tabela
 * de simbolos foi preenchida. Cada uso de um nome ja esta ligado a sua
 * declaracao (campo "declaracao" do no), entao aqui nao e preciso procurar
 * nada na tabela.
 * ========================================================================== */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "semantico.h"

/* ============================ lista de erros ============================
 * Os erros sao guardados numa lista e impressos no fim, ordenados pela
 * linha. Assim, os erros achados pela tabela (nao declarado, duplicado) e
 * os achados aqui (tipos) aparecem misturados na ordem do codigo.
 * ======================================================================= */

typedef struct Erro {
    char *id;
    int   linha;
    char *motivo;
    struct Erro *prox;
} Erro;

static Erro *erros = NULL;
static int   qtd_erros = 0;

void erro_semantico(const char *id, int linha, const char *motivo) {
    Erro *e, **p;

    /* nao repete o mesmo erro na mesma linha */
    for (e = erros; e != NULL; e = e->prox)
        if (e->linha == linha && strcmp(e->id, id) == 0 && strcmp(e->motivo, motivo) == 0)
            return;

    e = (Erro *) malloc(sizeof(Erro));
    e->id     = strdup(id);
    e->linha  = linha;
    e->motivo = strdup(motivo);

    /* insere mantendo a lista ordenada por linha */
    p = &erros;
    while (*p != NULL && (*p)->linha <= linha)
        p = &(*p)->prox;
    e->prox = *p;
    *p = e;
    qtd_erros++;
}

int total_erros_semanticos(void) {
    return qtd_erros;
}

void imprime_erros_semanticos(void) {
    Erro *e;
    for (e = erros; e != NULL; e = e->prox)
        printf("ERRO SEMANTICO: identificador \"%s\" - LINHA: %d (%s)\n",
               e->id, e->linha, e->motivo);
}

void libera_erros_semanticos(void) {
    while (erros != NULL) {
        Erro *prox = erros->prox;
        free(erros->id);
        free(erros->motivo);
        free(erros);
        erros = prox;
    }
    qtd_erros = 0;
}

/* ============================ tipos ============================
 * No C- os valores sao inteiros. Mas, ao verificar uma expressao, ela pode
 * ser tambem:
 *   - VOID:  a chamada de uma funcao void (nao produz valor);
 *   - VETOR: o nome de um vetor sem indice (so vale como argumento de
 *            um parametro vetor, ex.: sort(x, 0, 10));
 *   - ERRO:  a expressao ja teve um erro (para nao repetir mensagens).
 *
 * "Fechamento" das operacoes (a ideia do seman1.y): para + - * / e para
 * os relacionais < <= > >= == !=,
 *       int  OP  int   ->  int
 *   e qualquer outra combinacao e erro de tipo.
 * ============================================================== */

typedef enum { TE_INT, TE_VOID, TE_VETOR, TE_ERRO } TipoExp;

static No *funcao_atual = NULL;     /* funcao cujo corpo esta sendo visitado */

static int eh_vetor(No *decl) {
    return decl != NULL && (decl->tipo == DECL_VETOR || decl->tipo == DECL_PARAM_VETOR);
}

static TipoExp tipo_expressao(No *e);

/* Exige que a expressao "e" (de tipo t) seja um inteiro. Se for VOID ou
   VETOR, mostra o erro usando o nome que causou o problema. */
static void exige_inteiro(No *e, TipoExp t) {
    if (t == TE_VOID)
        erro_semantico(e->nome, e->linha, "funcao void usada como valor");
    else if (t == TE_VETOR)
        erro_semantico(e->nome, e->linha, "vetor usado sem indice");
}

/* Confere os argumentos de uma chamada contra os parametros da funcao */
static void verifica_argumentos(No *chamada, No *funcao) {
    No *arg   = chamada->filho[0];      /* lista de argumentos  */
    No *param = funcao->filho[0];       /* lista de parametros  */

    while (arg != NULL && param != NULL) {
        TipoExp t = tipo_expressao(arg);

        if (param->tipo == DECL_PARAM_VETOR) {
            /* parametro vetor: o argumento tem que ser o nome de um vetor */
            if (t != TE_VETOR && t != TE_ERRO)
                erro_semantico(chamada->nome, chamada->linha,
                               "argumento deveria ser um vetor");
        } else {
            exige_inteiro(arg, t);
        }
        arg = arg->irmao;
        param = param->irmao;
    }

    if (arg != NULL || param != NULL)
        erro_semantico(chamada->nome, chamada->linha, "numero de argumentos incorreto");

    /* argumentos que sobraram tambem sao verificados */
    for (; arg != NULL; arg = arg->irmao)
        exige_inteiro(arg, tipo_expressao(arg));
}

/* Devolve o tipo da expressao e mostra os erros que encontrar nela */
static TipoExp tipo_expressao(No *e) {
    No *decl = e->declaracao;
    TipoExp esq, dir;

    switch (e->tipo) {

    case EXP_NUM:
        return TE_INT;

    case EXP_ID:                        /* x */
        if (decl == NULL) return TE_ERRO;               /* nao declarado */
        if (decl->tipo == DECL_FUNCAO) {
            erro_semantico(e->nome, e->linha, "funcao usada como variavel");
            return TE_ERRO;
        }
        return eh_vetor(decl) ? TE_VETOR : TE_INT;

    case EXP_VETOR:                     /* v[i] */
        exige_inteiro(e->filho[0], tipo_expressao(e->filho[0]));    /* indice */
        if (decl == NULL) return TE_ERRO;
        if (!eh_vetor(decl)) {
            erro_semantico(e->nome, e->linha, "nao e um vetor, mas foi usado com indice");
            return TE_ERRO;
        }
        return TE_INT;

    case EXP_CHAMADA:                   /* f(a, b) */
        if (decl == NULL) {
            No *a;                      /* verifica os argumentos mesmo assim */
            for (a = e->filho[0]; a != NULL; a = a->irmao)
                tipo_expressao(a);
            return TE_ERRO;
        }
        if (decl->tipo != DECL_FUNCAO) {
            erro_semantico(e->nome, e->linha, "nao e uma funcao, mas foi chamado");
            return TE_ERRO;
        }
        verifica_argumentos(e, decl);
        return decl->tipo_dado == TIPO_VOID ? TE_VOID : TE_INT;

    case EXP_OP:                        /* a + b, a < b, ... (fechamento) */
        esq = tipo_expressao(e->filho[0]);
        dir = tipo_expressao(e->filho[1]);
        exige_inteiro(e->filho[0], esq);
        exige_inteiro(e->filho[1], dir);
        return TE_INT;

    case EXP_ATRIB:                     /* var = expressao */
        esq = tipo_expressao(e->filho[0]);
        if (esq == TE_VETOR)
            erro_semantico(e->filho[0]->nome, e->filho[0]->linha,
                           "vetor nao pode receber atribuicao sem indice");
        dir = tipo_expressao(e->filho[1]);
        exige_inteiro(e->filho[1], dir);
        return TE_INT;

    default:
        return TE_ERRO;
    }
}

/* ============================ comandos e declaracoes ============================ */

static void verifica(No *no);

static void verifica_lista(No *no) {
    for (; no != NULL; no = no->irmao)
        verifica(no);
}

static void verifica(No *no) {
    switch (no->tipo) {

    /* variaveis e parametros nao podem ser void (A.2, regra 4) */
    case DECL_VAR:
    case DECL_VETOR:
    case DECL_PARAM:
    case DECL_PARAM_VETOR:
        if (no->tipo_dado == TIPO_VOID)
            erro_semantico(no->nome, no->linha, "variavel nao pode ser do tipo void");
        /* int x = expressao;  o valor inicial tem que ser inteiro,
           como no lado direito de uma atribuicao */
        if (no->tipo == DECL_VAR && no->filho[0] != NULL)
            exige_inteiro(no->filho[0], tipo_expressao(no->filho[0]));
        break;

    case DECL_FUNCAO:
        funcao_atual = no;
        verifica_lista(no->filho[0]);       /* parametros */
        verifica_lista(no->filho[1]);       /* corpo      */
        funcao_atual = NULL;
        break;

    case STMT_COMPOSTO:
        verifica_lista(no->filho[0]);       /* declaracoes locais */
        verifica_lista(no->filho[1]);       /* comandos           */
        break;

    case STMT_IF:
    case STMT_WHILE:
        /* a condicao tem que ser um valor inteiro */
        exige_inteiro(no->filho[0], tipo_expressao(no->filho[0]));
        verifica_lista(no->filho[1]);
        verifica_lista(no->filho[2]);
        break;

    case STMT_RETURN:
        /* A.2, regra 17: funcao void nao retorna valor; funcao int retorna */
        if (no->filho[0] != NULL) {
            TipoExp t = tipo_expressao(no->filho[0]);
            if (funcao_atual != NULL && funcao_atual->tipo_dado == TIPO_VOID)
                erro_semantico(funcao_atual->nome, no->linha,
                               "funcao void nao pode retornar valor");
            else
                exige_inteiro(no->filho[0], t);
        } else if (funcao_atual != NULL && funcao_atual->tipo_dado == TIPO_INT) {
            erro_semantico(funcao_atual->nome, no->linha,
                           "funcao int deve retornar um valor");
        }
        break;

    default:
        /* comando que e so uma expressao: x = 1; f(x); ... */
        tipo_expressao(no);
        break;
    }
}

/* A.2: a ultima declaracao do programa deve ser  void main(void) */
static void verifica_main(No *arvore) {
    No *p, *ultima = NULL, *main_decl = NULL;

    for (p = arvore; p != NULL; p = p->irmao) {
        ultima = p;
        if (strcmp(p->nome, "main") == 0 && main_decl == NULL)
            main_decl = p;
    }
    if (ultima == NULL) return;

    if (main_decl == NULL) {
        erro_semantico("main", ultima->linha, "o programa nao tem a funcao main");
        return;
    }
    if (main_decl != ultima)
        erro_semantico("main", main_decl->linha, "main deve ser a ultima declaracao do programa");
    if (main_decl->tipo != DECL_FUNCAO || main_decl->tipo_dado != TIPO_VOID ||
        main_decl->filho[0] != NULL)
        erro_semantico("main", main_decl->linha, "main deve ser declarada como void main(void)");
}

void analisa_semantica(No *arvore) {
    verifica_lista(arvore);
    verifica_main(arvore);
}
