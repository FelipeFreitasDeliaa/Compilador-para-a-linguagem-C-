/* ==========================================================================
 * codigo.c  -  Gerador de codigo intermediario: AST -> quadruplas
 *
 * Como no compilador do Louden (arquivo cgen.c), o codigo e gerado
 * percorrendo a AST. Nao ha otimizacao: cada operacao gera a sua instrucao.
 * ========================================================================== */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "codigo.h"

/* ============================ quadruplas (como no quad.y) ============================ */

static Quad *quads = NULL;
static int quad_count = 0;
static int quad_capacity = 0;

static int tmp_count = 0;       /* ultimo temporario criado ($t1, $t2, ...) */
static int label_count = 0;     /* ultimo rotulo criado (_L1, _L2, ...)   */

/* Textos criados durante a geracao (temporarios, rotulos, numeros).
   Ficam guardados numa lista e sao liberados todos juntos no final. */
typedef struct Texto {
    char *s;
    struct Texto *prox;
} Texto;
static Texto *textos = NULL;

static char *novo_texto(const char *s) {
    Texto *t = (Texto *) malloc(sizeof(Texto));
    t->s = strdup(s);
    t->prox = textos;
    textos = t;
    return t->s;
}

/* Acrescenta uma quadrupla (op, arg1, arg2, res); NULL vira "-" na impressao */
static void emit(const char *op, const char *a1, const char *a2, const char *res) {
    if (quad_count + 1 > quad_capacity) {
        quad_capacity = quad_capacity ? quad_capacity * 2 : 256;
        quads = (Quad *) realloc(quads, quad_capacity * sizeof(Quad));
    }
    quads[quad_count].op   = op  ? strdup(op)  : NULL;
    quads[quad_count].arg1 = a1  ? strdup(a1)  : NULL;
    quads[quad_count].arg2 = a2  ? strdup(a2)  : NULL;
    quads[quad_count].res  = res ? strdup(res) : NULL;
    quad_count++;
}

/* Novo temporario: $t1, $t2, $t3, ... (como o "$t" do quad.y). O "$" garante
   que um temporario nunca tem o mesmo nome de uma variavel do programa,
   ja que identificadores podem ter digitos (ex.: uma variavel chamada t1). */
static char *newtemp(void) {
    char buf[32];
    snprintf(buf, sizeof(buf), "$t%d", ++tmp_count);
    return novo_texto(buf);
}

/* Novo rotulo: _L1, _L2, _L3, ... */
static char *newlabel(void) {
    char buf[32];
    snprintf(buf, sizeof(buf), "_L%d", ++label_count);
    return novo_texto(buf);
}

static const char *nome_operador(int op) {
    switch (op) {
        case T_MAIS:        return "+";
        case T_MENOS:       return "-";
        case T_MULT:        return "*";
        case T_DIV:         return "/";
        case T_MENOR:       return "<";
        case T_MENORIGUAL:  return "<=";
        case T_MAIOR:       return ">";
        case T_MAIORIGUAL:  return ">=";
        case T_IGUAL:       return "==";
        case T_DIFERENTE:   return "!=";
        default:            return "?";
    }
}

static int eh_relacional(const char *op) {
    return strcmp(op, "<") == 0 || strcmp(op, "<=") == 0 || strcmp(op, ">") == 0 ||
           strcmp(op, ">=") == 0 || strcmp(op, "==") == 0 || strcmp(op, "!=") == 0;
}

/* ============================ expressoes ============================
 * generate_quads (mesmo nome do quad.y): gera as instrucoes de uma expressao
 * e devolve o LUGAR onde o resultado ficou: o nome de uma variavel, um
 * numero ou um temporario. Devolve NULL para a chamada de uma funcao void.
 * =================================================================== */

/* Calcula o deslocamento de v[indice]: cada int ocupa 4 bytes (material
   de GCI, secao 2.6), entao o deslocamento e indice * 4. */
static char *deslocamento(No *indice);

static char *generate_quads(No *e) {
    char buf[32];
    char *esq, *dir, *t, *desl;
    No *arg;
    int qtd_args;

    switch (e->tipo) {

    case EXP_NUM:                       /* o proprio numero */
        snprintf(buf, sizeof(buf), "%d", e->valor);
        return novo_texto(buf);

    case EXP_ID:                        /* o proprio nome da variavel */
        return e->nome;

    case EXP_VETOR:                     /* v[i]  ->  t1 = i * 4 ; t2 = v[t1] */
        desl = deslocamento(e->filho[0]);
        t = newtemp();
        emit("[]=", e->nome, desl, t);
        return t;

    case EXP_OP:                        /* a op b  ->  t = a op b */
        esq = generate_quads(e->filho[0]);
        dir = generate_quads(e->filho[1]);
        t = newtemp();
        emit(nome_operador(e->op), esq, dir, t);
        return t;

    case EXP_ATRIB:
        if (e->filho[0]->tipo == EXP_VETOR) {   /* v[i] = expr */
            desl = deslocamento(e->filho[0]->filho[0]);
            dir = generate_quads(e->filho[1]);
            emit("=[]", dir, desl, e->filho[0]->nome);
            return dir;
        }
        dir = generate_quads(e->filho[1]);      /* x = expr */
        emit("=", dir, NULL, e->filho[0]->nome);
        return e->filho[0]->nome;

    case EXP_CHAMADA:
        /* input e output sao predefinidas: viram instrucoes proprias de
           entrada e saida (como no exemplo do enunciado: "output t2") */
        if (strcmp(e->nome, "input") == 0) {
            t = newtemp();
            emit("input", NULL, NULL, t);
            return t;
        }
        if (strcmp(e->nome, "output") == 0) {
            esq = generate_quads(e->filho[0]);
            emit("output", esq, NULL, NULL);
            return NULL;
        }

        /* demais funcoes: um "param" por argumento, depois o "call"
           (material de GCI, secoes 2.4 e 2.5) */
        qtd_args = 0;
        for (arg = e->filho[0]; arg != NULL; arg = arg->irmao) {
            esq = generate_quads(arg);
            emit("param", esq, NULL, NULL);
            qtd_args++;
        }
        snprintf(buf, sizeof(buf), "%d", qtd_args);

        if (e->declaracao != NULL && e->declaracao->tipo_dado == TIPO_VOID) {
            emit("call", e->nome, buf, NULL);   /* funcao void: sem resultado */
            return NULL;
        }
        t = newtemp();
        emit("call", e->nome, buf, t);
        return t;

    default:
        return NULL;
    }
}

static char *deslocamento(No *indice) {
    char *i = generate_quads(indice);
    char *t = newtemp();
    emit("*", i, "4", t);
    return t;
}

/* ============================ comandos ============================ */

static void gera_comando(No *no);

static void gera_lista(No *no) {
    for (; no != NULL; no = no->irmao)
        gera_comando(no);
}

static void gera_comando(No *no) {
    char *cond, *l1, *l2;

    switch (no->tipo) {

    case DECL_VAR:                      /* int x = expr;  ->  x = expr */
        if (no->filho[0] != NULL)
            emit("=", generate_quads(no->filho[0]), NULL, no->nome);
        break;                          /* int x; sem valor: nao gera codigo */

    case DECL_VETOR:                    /* int v[10]; nao gera codigo */
        break;

    case STMT_COMPOSTO:                 /* { declaracoes comandos } */
        gera_lista(no->filho[0]);       /* so as inicializacoes geram codigo */
        gera_lista(no->filho[1]);
        break;

    case STMT_IF:
        cond = generate_quads(no->filho[0]);
        l1 = newlabel();
        emit("ifFalse", cond, NULL, l1);        /* se falso, pula o "entao" */
        gera_lista(no->filho[1]);               /* entao */
        if (no->filho[2] == NULL) {
            emit("label", NULL, NULL, l1);      /* sem else */
        } else {
            l2 = newlabel();
            emit("goto", NULL, NULL, l2);       /* fim do "entao": pula o else */
            emit("label", NULL, NULL, l1);
            gera_lista(no->filho[2]);           /* senao */
            emit("label", NULL, NULL, l2);
        }
        break;

    case STMT_WHILE:
        l1 = newlabel();
        l2 = newlabel();
        emit("label", NULL, NULL, l1);          /* inicio do teste */
        cond = generate_quads(no->filho[0]);
        emit("ifFalse", cond, NULL, l2);        /* condicao falsa: sai do laco */
        gera_lista(no->filho[1]);               /* corpo */
        emit("goto", NULL, NULL, l1);           /* volta para o teste */
        emit("label", NULL, NULL, l2);
        break;

    case STMT_RETURN:
        if (no->filho[0] != NULL)
            emit("return", generate_quads(no->filho[0]), NULL, NULL);
        else
            emit("return", NULL, NULL, NULL);
        break;

    default:                            /* comando que e so uma expressao */
        generate_quads(no);
        break;
    }
}

/* ============================ programa ============================ */

void gera_codigo(No *arvore) {
    No *p;
    char rotulo[128];

    /* variaveis globais com valor inicial (int g = 5;): as atribuicoes
       ficam no inicio, antes da primeira funcao */
    for (p = arvore; p != NULL; p = p->irmao)
        if (p->tipo == DECL_VAR)
            gera_comando(p);

    for (p = arvore; p != NULL; p = p->irmao) {
        if (p->tipo != DECL_FUNCAO)
            continue;                   /* as globais ja foram tratadas acima */

        /* rotulo de inicio da funcao (material de GCI, secao 2.4: L_f) */
        snprintf(rotulo, sizeof(rotulo), "L_%s", p->nome);
        emit("label", NULL, NULL, rotulo);

        if (p->filho[1] != NULL) {
            gera_lista(p->filho[1]->filho[0]);  /* inicializacoes (int x = 10;) */
            gera_lista(p->filho[1]->filho[1]);  /* comandos do corpo */
        }

        /* uma funcao void sem return no final ganha um "return" */
        if (p->tipo_dado == TIPO_VOID &&
            (quad_count == 0 || strcmp(quads[quad_count - 1].op, "return") != 0))
            emit("return", NULL, NULL, NULL);
    }
}

/* ============================ impressao ============================ */

/* Escreve a instrucao no formato de tres enderecos */
static void escreve_tac(Quad *q, char *s, int tam) {
    const char *op = q->op;
    if (strcmp(op, "label") == 0)
        snprintf(s, tam, "%s:", q->res);
    else if (strcmp(op, "goto") == 0)
        snprintf(s, tam, "  goto %s", q->res);
    else if (strcmp(op, "ifFalse") == 0)
        snprintf(s, tam, "  ifFalse %s goto %s", q->arg1, q->res);
    else if (strcmp(op, "=") == 0)
        snprintf(s, tam, "  %s = %s", q->res, q->arg1);
    else if (strcmp(op, "[]=") == 0)
        snprintf(s, tam, "  %s = %s[%s]", q->res, q->arg1, q->arg2);
    else if (strcmp(op, "=[]") == 0)
        snprintf(s, tam, "  %s[%s] = %s", q->res, q->arg2, q->arg1);
    else if (strcmp(op, "param") == 0)
        snprintf(s, tam, "  param %s", q->arg1);
    else if (strcmp(op, "call") == 0) {
        if (q->res != NULL) snprintf(s, tam, "  %s = call %s, %s", q->res, q->arg1, q->arg2);
        else                snprintf(s, tam, "  call %s, %s", q->arg1, q->arg2);
    }
    else if (strcmp(op, "return") == 0) {
        if (q->arg1 != NULL) snprintf(s, tam, "  return %s", q->arg1);
        else                 snprintf(s, tam, "  return");
    }
    else if (strcmp(op, "input") == 0)
        snprintf(s, tam, "  %s = input", q->res);
    else if (strcmp(op, "output") == 0)
        snprintf(s, tam, "  output %s", q->arg1);
    else if (eh_relacional(op))
        snprintf(s, tam, "  %s = (%s %s %s)", q->res, q->arg1, op, q->arg2);
    else
        snprintf(s, tam, "  %s = %s %s %s", q->res, q->arg1, op, q->arg2);
}

void print_quads(void) {
    char tac[256];
    int i;

    printf("%4s  %-30s  %s\n", "N", "CODIGO DE 3 ENDERECOS", "QUADRUPLA");
    for (i = 0; i < quad_count; i++) {
        Quad *q = &quads[i];
        escreve_tac(q, tac, sizeof(tac));
        printf("%4d  %-30s  (%s, %s, %s, %s)\n", i, tac,
               q->op,
               q->arg1 ? q->arg1 : "-",
               q->arg2 ? q->arg2 : "-",
               q->res  ? q->res  : "-");
    }
}

void clear_quads(void) {
    int i;
    for (i = 0; i < quad_count; i++) {
        free(quads[i].op);
        free(quads[i].arg1);
        free(quads[i].arg2);
        free(quads[i].res);
    }
    free(quads);
    quads = NULL;
    quad_count = quad_capacity = 0;
    tmp_count = label_count = 0;

    while (textos != NULL) {
        Texto *prox = textos->prox;
        free(textos->s);
        free(textos);
        textos = prox;
    }
}
