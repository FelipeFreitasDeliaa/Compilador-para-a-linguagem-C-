/* ==========================================================================
 * tabela.c  -  Tabela de simbolos: pilha de escopos e preenchimento pela AST
 * ========================================================================== */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "tabela.h"
#include "semantico.h"

static Escopo *topo_escopo = NULL;      /* escopo atual (topo da pilha)      */

/* Todos os simbolos, na ordem em que foram declarados. E esta lista que
   e impressa no final, porque ela continua existindo depois que os
   escopos sao fechados. */
static Var *primeiro_simbolo = NULL;
static Var *ultimo_simbolo   = NULL;

/* ===================== pilha de escopos (como no seman2.y) ===================== */

void enter_scope(const char *nome) {
    Escopo *e = (Escopo *) malloc(sizeof(Escopo));
    e->nome = strdup(nome);
    e->vars = NULL;
    e->prox = topo_escopo;
    topo_escopo = e;
}

/* Diferente do seman2.y: os simbolos do escopo NAO sao liberados aqui,
   porque continuam na lista geral para a impressao da tabela completa.
   So a "caixa" do escopo sai da pilha. */
void leave_scope(void) {
    Escopo *e = topo_escopo;
    if (e == NULL) return;
    topo_escopo = e->prox;
    free(e->nome);
    free(e);
}

/* procura apenas no escopo atual (para checar redeclaracao) */
Var *find_var_current(const char *nome) {
    Var *v;
    if (topo_escopo == NULL) return NULL;
    for (v = topo_escopo->vars; v != NULL; v = v->prox)
        if (strcmp(v->nome, nome) == 0)
            return v;
    return NULL;
}

/* procura em todos os escopos, de dentro para fora */
Var *find_var(const char *nome) {
    Escopo *e;
    Var *v;
    for (e = topo_escopo; e != NULL; e = e->prox)
        for (v = e->vars; v != NULL; v = v->prox)
            if (strcmp(v->nome, nome) == 0)
                return v;
    return NULL;
}

/* declaracao: cria o simbolo no escopo atual.
   Devolve NULL se o nome ja existir neste escopo. */
Var *declare_var(const char *nome, TipoDado tipo, No *declaracao) {
    Var *v;

    if (topo_escopo == NULL)
        return NULL;

    if (find_var_current(nome) != NULL) {
        /* erro semantico: o nome ja existe neste escopo */
        erro_semantico(nome, declaracao != NULL ? declaracao->linha : 0,
                       "declaracao duplicada no mesmo escopo");
        return NULL;
    }

    v = (Var *) malloc(sizeof(Var));
    v->nome       = strdup(nome);
    v->tipo       = tipo;
    v->escopo     = strdup(topo_escopo->nome);
    v->declaracao = declaracao;

    /* entra na lista do escopo atual (como no seman2.y) */
    v->prox = topo_escopo->vars;
    topo_escopo->vars = v;

    /* e no fim da lista geral, para a impressao */
    v->prox_geral = NULL;
    if (ultimo_simbolo == NULL) primeiro_simbolo = v;
    else                        ultimo_simbolo->prox_geral = v;
    ultimo_simbolo = v;

    return v;
}

/* ===================== preenchimento percorrendo a AST ===================== */

static const char *funcao_atual = "";   /* nome da funcao sendo visitada      */
static int blocos_na_funcao = 0;        /* para numerar os blocos internos    */

static void percorre(No *no);

/* Visita a lista de nos (um no e seus irmaos) */
static void percorre_lista(No *no) {
    for (; no != NULL; no = no->irmao)
        percorre(no);
}

static void percorre(No *no) {
    Var *v;
    char nome_bloco[128];
    int i;

    switch (no->tipo) {

    /* ---------- declaracoes: entram na tabela ---------- */
    case DECL_VAR:
        /* como em C, o nome ja vale a partir da propria declaracao; depois
           visitamos o valor inicial (int x = 10 + y;), se houver */
        declare_var(no->nome, no->tipo_dado, no);
        percorre_lista(no->filho[0]);
        break;

    case DECL_VETOR:
    case DECL_PARAM:
    case DECL_PARAM_VETOR:
        declare_var(no->nome, no->tipo_dado, no);
        break;

    case DECL_FUNCAO:
        /* a funcao entra no escopo de fora (global) ANTES do corpo ser
           visitado, para que chamadas recursivas a encontrem */
        declare_var(no->nome, no->tipo_dado, no);

        /* Pelo Apendice A, os parametros tem o mesmo escopo das declaracoes
           do corpo da funcao. Por isso abrimos UM escopo para os dois, e o
           bloco { } do corpo nao abre outro. */
        funcao_atual = no->nome;
        blocos_na_funcao = 0;
        enter_scope(no->nome);
        percorre_lista(no->filho[0]);                   /* parametros         */
        if (no->filho[1] != NULL) {
            percorre_lista(no->filho[1]->filho[0]);     /* declaracoes locais */
            percorre_lista(no->filho[1]->filho[1]);     /* comandos           */
        }
        leave_scope();
        funcao_atual = "";
        break;

    /* ---------- bloco interno: abre um escopo novo ---------- */
    case STMT_COMPOSTO:
        blocos_na_funcao++;
        snprintf(nome_bloco, sizeof(nome_bloco), "%s.bloco%d",
                 funcao_atual, blocos_na_funcao);
        enter_scope(nome_bloco);
        percorre_lista(no->filho[0]);       /* declaracoes do bloco */
        percorre_lista(no->filho[1]);       /* comandos do bloco    */
        leave_scope();
        break;

    /* ---------- usos de identificadores ---------- */
    case EXP_ID:
    case EXP_VETOR:
    case EXP_CHAMADA:
        v = find_var(no->nome);
        if (v == NULL) {
            /* erro semantico: o nome nao foi declarado antes deste uso */
            erro_semantico(no->nome, no->linha,
                           no->tipo == EXP_CHAMADA ? "funcao nao declarada"
                                                   : "variavel nao declarada");
        } else {
            /* liga o uso a declaracao, para o analisador semantico saber
               se o nome e variavel, vetor ou funcao, e qual o seu tipo */
            no->declaracao = v->declaracao;
        }
        for (i = 0; i < MAX_FILHOS; i++)
            percorre_lista(no->filho[i]);   /* indice ou argumentos */
        break;

    /* ---------- demais nos: so visita os filhos ---------- */
    default:
        for (i = 0; i < MAX_FILHOS; i++)
            percorre_lista(no->filho[i]);
        break;
    }
}

/* input() e output() sao predefinidas (Apendice A): entram no escopo global
   como se tivessem sido declaradas assim:
       int input(void) {...}
       void output(int x) {...}
   Criamos tambem os nos da AST dessas declaracoes, para a analise semantica
   poder conferir os parametros delas como os das outras funcoes. */
static No *decl_input = NULL;
static No *decl_output = NULL;

static void declara_predefinidas(void) {
    No *param;

    decl_input = createNode(DECL_FUNCAO, 0);
    decl_input->nome = strdup("input");
    decl_input->tipo_dado = TIPO_INT;
    declare_var("input", TIPO_INT, decl_input);

    decl_output = createNode(DECL_FUNCAO, 0);
    decl_output->nome = strdup("output");
    decl_output->tipo_dado = TIPO_VOID;
    param = createNode(DECL_PARAM, 0);
    param->nome = strdup("x");
    param->tipo_dado = TIPO_INT;
    decl_output->filho[0] = param;
    declare_var("output", TIPO_VOID, decl_output);
}

void constroi_tabela(No *arvore) {
    enter_scope("global");
    declara_predefinidas();
    percorre_lista(arvore);
    leave_scope();
}

/* ===================== impressao ===================== */

void imprime_tabela(void) {
    Var *v;
    int tam_nome = 4;               /* largura minima = tamanho do titulo */

    for (v = primeiro_simbolo; v != NULL; v = v->prox_geral)
        if ((int) strlen(v->nome) > tam_nome)
            tam_nome = (int) strlen(v->nome);

    printf("%-*s  %-4s  %s\n", tam_nome, "NOME", "TIPO", "ESCOPO");
    for (v = primeiro_simbolo; v != NULL; v = v->prox_geral)
        printf("%-*s  %-4s  %s\n", tam_nome, v->nome,
               v->tipo == TIPO_VOID ? "void" : "int", v->escopo);
}

/* ===================== liberacao ===================== */

void libera_tabela(void) {
    Var *v = primeiro_simbolo;
    while (v != NULL) {
        Var *prox = v->prox_geral;
        free(v->nome);
        free(v->escopo);
        free(v);
        v = prox;
    }
    primeiro_simbolo = ultimo_simbolo = NULL;

    freeAST(decl_input);
    freeAST(decl_output);
    decl_input = decl_output = NULL;
}
