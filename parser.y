%{
/* ==========================================================================
 * parser.y  -  Analisador sintatico (parser) da linguagem C-
 *
 * A gramatica abaixo e a do Apendice A.2 do Louden, regra por regra
 * (os numeros nos comentarios sao os numeros das regras do livro).
 * Unica extensao: a regra 4 tambem aceita declaracao com inicializacao
 * (int x = 10 + 1;), que o Apendice A.2 nao permite.
 *
 * Em caso de erro sintatico, o parser mostra a mensagem:
 *   ERRO SINTATICO: token inesperado "token", esperado "token" - LINHA: X
 * e tenta se recuperar para continuar procurando outros erros.
 * ========================================================================== */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* funcao e variaveis do scanner */
int yylex(void);
extern char *yytext;
extern int   yylineno;

void yyerror(const char *msg);

/* quantos erros sintaticos foram encontrados (usado pelo main.c) */
int erros_sintaticos = 0;

%}

/* --------------------------------------------------------------------------
 * ESTRUTURA DA AST
 * Fica num bloco %code requires porque o tipo No aparece no %union: o Bison
 * copia este bloco para o parser.tab.h, e assim o scanner e o main.c tambem
 * conhecem a estrutura da arvore. As funcoes estao no fim deste arquivo.
 * -------------------------------------------------------------------------- */
%code requires {
/* ==========================================================================
 * ast.h  -  Arvore Sintatica Abstrata (AST / AAS) do compilador C-
 *
 * E a mesma ideia do createOpNode/createValNode dos exemplos da aula, mas
 * ampliada para a linguagem C- inteira:
 *   - cada no tem ate 3 filhos (o if precisa de 3: condicao, entao, senao);
 *   - listas (declaracoes, comandos, parametros, argumentos) sao ligadas
 *     pelo campo "irmao": o primeiro elemento aponta para o segundo, que
 *     aponta para o terceiro, e assim por diante.
 * Essa organizacao (filhos + irmaos) e a mesma do compilador do Louden.
 *
 * Como na AST da aula, os nos auxiliares da gramatica (termo, fator,
 * parenteses, ";" etc.) NAO aparecem: so fica a estrutura essencial.
 * ========================================================================== */

#define MAX_FILHOS 3

/* Que tipo de construcao cada no representa */
typedef enum {
    /* declaracoes */
    DECL_VAR,           /* int x;   ou  int x = 10;  (filho[0]=valor inicial ou NULL) */
    DECL_VETOR,         /* int v[10];        (valor = tamanho)             */
    DECL_FUNCAO,        /* int f(...) {...}  filho[0]=parametros, [1]=corpo */
    DECL_PARAM,         /* parametro int x                                 */
    DECL_PARAM_VETOR,   /* parametro int v[]                               */

    /* comandos */
    STMT_COMPOSTO,      /* { ... }   filho[0]=declaracoes locais, [1]=comandos */
    STMT_IF,            /* filho[0]=condicao, [1]=entao, [2]=senao (ou NULL)   */
    STMT_WHILE,         /* filho[0]=condicao, [1]=corpo                        */
    STMT_RETURN,        /* filho[0]=expressao (ou NULL em "return;")           */

    /* expressoes */
    EXP_ATRIB,          /* filho[0]=variavel, [1]=valor                    */
    EXP_OP,             /* op = operador; filho[0]=esquerda, [1]=direita    */
    EXP_NUM,            /* valor = o numero                                */
    EXP_ID,             /* nome = a variavel                               */
    EXP_VETOR,          /* v[i]: nome = o vetor, filho[0]=indice           */
    EXP_CHAMADA         /* f(a, b): nome = a funcao, filho[0]=argumentos   */
} TipoNo;

/* Tipos de dados do C- */
typedef enum { TIPO_VOID, TIPO_INT } TipoDado;

typedef struct No {
    TipoNo    tipo;
    int       linha;        /* linha do codigo-fonte (para mensagens de erro) */
    char     *nome;         /* nome do identificador (variavel, funcao...)    */
    int       valor;        /* valor de um NUM, ou tamanho de um vetor        */
    int       op;           /* operador de EXP_OP (T_MAIS, T_MENOR, ...)      */
    TipoDado  tipo_dado;    /* int ou void, nas declaracoes                   */
    struct No *filho[MAX_FILHOS];
    struct No *irmao;       /* proximo elemento da lista                      */
    struct No *declaracao;  /* nos usos de um nome (EXP_ID, EXP_VETOR,
                               EXP_CHAMADA): aponta para o no da declaracao.
                               Preenchido pela tabela de simbolos e usado
                               pelo analisador semantico.                     */
} No;

/* Criacao de nos */
No *createNode(TipoNo tipo, int linha);
No *createOpNode(int op, No *esquerda, No *direita, int linha);
No *createValNode(int valor, int linha);

/* Coloca "no" no fim da lista que comeca em "lista" e devolve a lista */
No *adiciona_irmao(No *lista, No *no);

/* Imprime a arvore no terminal */
void printTree(No *raiz);

/* Libera a memoria da arvore */
void freeAST(No *raiz);
}

/* raiz da AST, montada pelas acoes das regras (usada pelo main.c) */
%code {
No *arvore_sintatica = NULL;
}

/* Valor que cada simbolo carrega (o yylval):
     nome  - texto de um ID (preenchido pelo scanner)
     valor - numero de um NUM (preenchido pelo scanner)
     op    - qual operador foi lido (T_MAIS, T_MENOR, ...)
     tipo  - int ou void
     no    - um pedaco da AST                                            */
%union {
    char    *nome;
    int      valor;
    int      op;
    TipoDado tipo;
    No      *no;
}

/* Liga as posicoes (linhas) dos simbolos: em uma acao, @1.first_line e a
   linha do 1o simbolo da regra, @2.first_line a do 2o, e assim por diante.
   O scanner preenche a linha de cada token. */
%locations

/* Mensagens de erro personalizadas: o Bison chama a funcao
   yyreport_syntax_error (no fim deste arquivo) em cada erro sintatico. */
%define parse.error custom

/* LAC ("lookahead correction"): faz o Bison calcular corretamente a lista de
   tokens esperados no momento do erro. Sem isso, a lista pode vir incompleta. */
%define parse.lac full

/* ---------------- tokens ----------------
   O texto entre aspas e o "apelido" do token, usado nas mensagens de erro
   (ex.: esperado ";" em vez de esperado T_PV). */
%token T_ELSE   "else"
%token T_IF     "if"
%token T_INT    "int"
%token T_RETURN "return"
%token T_VOID   "void"
%token T_WHILE  "while"

%token <nome>  T_ID  "ID"
%token <valor> T_NUM "NUM"

%token T_MAIS   "+"
%token T_MENOS  "-"
%token T_MULT   "*"
%token T_DIV    "/"

%token T_MENOR      "<"
%token T_MENORIGUAL "<="
%token T_MAIOR      ">"
%token T_MAIORIGUAL ">="
%token T_IGUAL      "=="
%token T_DIFERENTE  "!="

%token T_ATRIB   "="
%token T_PV      ";"
%token T_VIRGULA ","
%token T_APAR    "("
%token T_FPAR    ")"
%token T_ACOL    "["
%token T_FCOL    "]"
%token T_ACHAVE  "{"
%token T_FCHAVE  "}"

/* ---------------- "else" pendente ----------------
   Em  if (a) if (b) x = 1; else x = 2;  o else pode pertencer a qualquer
   um dos dois if (ambiguidade classica). O Louden manda ligar o else ao if
   mais proximo. SEM_ELSE e um token ficticio, so para dar precedencia a
   regra do if sem else: como T_ELSE vem depois (maior precedencia), o
   Bison prefere ler o else (shift) a fechar o if sem else (reduce). */
%precedence SEM_ELSE
%precedence T_ELSE

/* ---------------- tipo do valor de cada nao-terminal ---------------- */
%type <no>   declaracao_lista declaracao var_declaracao fun_declaracao
%type <no>   params param_lista param composto_decl local_declaracoes
%type <no>   statement_lista statement expressao_decl selecao_decl
%type <no>   iteracao_decl retorno_decl expressao var simples_expressao
%type <no>   soma_expressao termo fator ativacao args arg_lista
%type <tipo> tipo_especificador
%type <op>   relacional soma mult

%start programa

%%

/* 1 */
programa
    : declaracao_lista          { arvore_sintatica = $1; }
    ;

/* 2 */
declaracao_lista
    : declaracao_lista declaracao       { $$ = adiciona_irmao($1, $2); }
    | declaracao                        { $$ = $1; }
    ;

/* 3 */
declaracao
    : var_declaracao                    { $$ = $1; }
    | fun_declaracao                    { $$ = $1; }
    | error T_PV                        { $$ = NULL; }  /* recuperacao: pula ate o ';' */
    | error T_FCHAVE                    { $$ = NULL; }  /* ...ou ate o '}' de uma funcao */
    ;

/* 4 */
var_declaracao
    : tipo_especificador T_ID T_PV
        {
            $$ = createNode(DECL_VAR, @2.first_line);
            $$->tipo_dado = $1;
            $$->nome = $2;
        }
    | tipo_especificador T_ID T_ATRIB expressao T_PV
        {
            /* extensao (nao existe no Apendice A.2): declaracao com
               inicializacao, ex.: int x = 10 + 1; */
            $$ = createNode(DECL_VAR, @2.first_line);
            $$->tipo_dado = $1;
            $$->nome = $2;
            $$->filho[0] = $4;          /* valor inicial */
        }
    | tipo_especificador T_ID T_ACOL T_NUM T_FCOL T_PV
        {
            $$ = createNode(DECL_VETOR, @2.first_line);
            $$->tipo_dado = $1;
            $$->nome = $2;
            $$->valor = $4;             /* tamanho do vetor */
        }
    ;

/* 5 */
tipo_especificador
    : T_INT                             { $$ = TIPO_INT; }
    | T_VOID                            { $$ = TIPO_VOID; }
    ;

/* 6 */
fun_declaracao
    : tipo_especificador T_ID T_APAR params T_FPAR composto_decl
        {
            $$ = createNode(DECL_FUNCAO, @2.first_line);
            $$->tipo_dado = $1;         /* tipo de retorno */
            $$->nome = $2;
            $$->filho[0] = $4;          /* lista de parametros (NULL se void) */
            $$->filho[1] = $6;          /* corpo da funcao */
        }
    ;

/* 7 */
params
    : param_lista                       { $$ = $1; }
    | T_VOID                            { $$ = NULL; }  /* sem parametros */
    ;

/* 8 */
param_lista
    : param_lista T_VIRGULA param       { $$ = adiciona_irmao($1, $3); }
    | param                             { $$ = $1; }
    ;

/* 9 */
param
    : tipo_especificador T_ID
        {
            $$ = createNode(DECL_PARAM, @2.first_line);
            $$->tipo_dado = $1;
            $$->nome = $2;
        }
    | tipo_especificador T_ID T_ACOL T_FCOL
        {
            $$ = createNode(DECL_PARAM_VETOR, @2.first_line);
            $$->tipo_dado = $1;
            $$->nome = $2;
        }
    ;

/* 10 */
composto_decl
    : T_ACHAVE local_declaracoes statement_lista T_FCHAVE
        {
            $$ = createNode(STMT_COMPOSTO, @1.first_line);
            $$->filho[0] = $2;          /* declaracoes locais */
            $$->filho[1] = $3;          /* comandos */
        }
    ;

/* 11 */
local_declaracoes
    : local_declaracoes var_declaracao  { $$ = adiciona_irmao($1, $2); }
    | %empty                            { $$ = NULL; }
    ;

/* 12 */
statement_lista
    : statement_lista statement         { $$ = adiciona_irmao($1, $2); }
    | %empty                            { $$ = NULL; }
    ;

/* 13 */
statement
    : expressao_decl                    { $$ = $1; }
    | composto_decl                     { $$ = $1; }
    | selecao_decl                      { $$ = $1; }
    | iteracao_decl                     { $$ = $1; }
    | retorno_decl                      { $$ = $1; }
    | error T_PV                        { $$ = NULL; yyerrok; }  /* recuperacao: pula ate o ';' */
    ;

/* 14 */
expressao_decl
    : expressao T_PV                    { $$ = $1; }
    | T_PV                              { $$ = NULL; }  /* comando vazio */
    ;

/* 15 */
selecao_decl
    : T_IF T_APAR expressao T_FPAR statement   %prec SEM_ELSE
        {
            $$ = createNode(STMT_IF, @1.first_line);
            $$->filho[0] = $3;          /* condicao */
            $$->filho[1] = $5;          /* entao */
        }
    | T_IF T_APAR expressao T_FPAR statement T_ELSE statement
        {
            $$ = createNode(STMT_IF, @1.first_line);
            $$->filho[0] = $3;          /* condicao */
            $$->filho[1] = $5;          /* entao */
            $$->filho[2] = $7;          /* senao */
        }
    ;

/* 16 */
iteracao_decl
    : T_WHILE T_APAR expressao T_FPAR statement
        {
            $$ = createNode(STMT_WHILE, @1.first_line);
            $$->filho[0] = $3;          /* condicao */
            $$->filho[1] = $5;          /* corpo */
        }
    ;

/* 17 */
retorno_decl
    : T_RETURN T_PV
        {
            $$ = createNode(STMT_RETURN, @1.first_line);
        }
    | T_RETURN expressao T_PV
        {
            $$ = createNode(STMT_RETURN, @1.first_line);
            $$->filho[0] = $2;
        }
    ;

/* 18 */
expressao
    : var T_ATRIB expressao
        {
            $$ = createNode(EXP_ATRIB, @2.first_line);
            $$->filho[0] = $1;          /* quem recebe o valor */
            $$->filho[1] = $3;          /* o valor */
        }
    | simples_expressao                 { $$ = $1; }
    ;

/* 19 */
var
    : T_ID
        {
            $$ = createNode(EXP_ID, @1.first_line);
            $$->nome = $1;
        }
    | T_ID T_ACOL expressao T_FCOL
        {
            $$ = createNode(EXP_VETOR, @1.first_line);
            $$->nome = $1;
            $$->filho[0] = $3;          /* indice */
        }
    ;

/* 20 */
simples_expressao
    : soma_expressao relacional soma_expressao
                                        { $$ = createOpNode($2, $1, $3, @2.first_line); }
    | soma_expressao                    { $$ = $1; }
    ;

/* 21 */
relacional
    : T_MENORIGUAL                      { $$ = T_MENORIGUAL; }
    | T_MENOR                           { $$ = T_MENOR; }
    | T_MAIOR                           { $$ = T_MAIOR; }
    | T_MAIORIGUAL                      { $$ = T_MAIORIGUAL; }
    | T_IGUAL                           { $$ = T_IGUAL; }
    | T_DIFERENTE                       { $$ = T_DIFERENTE; }
    ;

/* 22 */
soma_expressao
    : soma_expressao soma termo         { $$ = createOpNode($2, $1, $3, @2.first_line); }
    | termo                             { $$ = $1; }
    ;

/* 23 */
soma
    : T_MAIS                            { $$ = T_MAIS; }
    | T_MENOS                           { $$ = T_MENOS; }
    ;

/* 24 */
termo
    : termo mult fator                  { $$ = createOpNode($2, $1, $3, @2.first_line); }
    | fator                             { $$ = $1; }
    ;

/* 25 */
mult
    : T_MULT                            { $$ = T_MULT; }
    | T_DIV                             { $$ = T_DIV; }
    ;

/* 26 */
fator
    : T_APAR expressao T_FPAR           { $$ = $2; }  /* parenteses nao viram no */
    | var                               { $$ = $1; }
    | ativacao                          { $$ = $1; }
    | T_NUM                             { $$ = createValNode($1, @1.first_line); }
    ;

/* 27 */
ativacao
    : T_ID T_APAR args T_FPAR
        {
            $$ = createNode(EXP_CHAMADA, @1.first_line);
            $$->nome = $1;
            $$->filho[0] = $3;          /* lista de argumentos */
        }
    ;

/* 28 */
args
    : arg_lista                         { $$ = $1; }
    | %empty                            { $$ = NULL; }
    ;

/* 29 */
arg_lista
    : arg_lista T_VIRGULA expressao     { $$ = adiciona_irmao($1, $3); }
    | expressao                         { $$ = $1; }
    ;

%%

/* --------------------------------------------------------------------------
 * Mensagem de erro sintatico no formato pedido no enunciado:
 *   ERRO SINTATICO: token inesperado "token", esperado "token" - LINHA: X
 *
 * O Bison informa TODOS os tokens que seriam aceitos naquele ponto. Depois
 * de uma expressao, isso inclui todos os operadores (+ - * / < <= ...), e a
 * lista fica enorme. Por isso: se entre os esperados houver um delimitador
 * de fechamento ( ; ) ] } , ), so os delimitadores sao mostrados, que sao
 * o que normalmente falta. Senao, a lista inteira e mostrada.
 *
 * Quando "}" e esperado, o ";" que aparece junto nao fecha nada: e so o
 * comando vazio (regra 13: expressao-decl -> ;) que poderia comecar ali.
 * Nesse caso o ";" nao e mostrado, e a mensagem fica so com o "}".
 * -------------------------------------------------------------------------- */
static int eh_fechamento(yysymbol_kind_t s) {
    return s == YYSYMBOL_T_PV   || s == YYSYMBOL_T_FPAR    ||
           s == YYSYMBOL_T_FCOL || s == YYSYMBOL_T_FCHAVE  ||
           s == YYSYMBOL_T_VIRGULA;
}

extern int linha_ultimo_token;   /* do scanner */

static int yyreport_syntax_error(const yypcontext_t *ctx) {
    yysymbol_kind_t esperados[YYNTOKENS];
    int qtd = yypcontext_expected_tokens(ctx, esperados, YYNTOKENS);
    int so_fechamento = 0;
    int espera_fchave = 0;
    int impressos = 0;
    int linha = yylineno;
    int i;

    for (i = 0; i < qtd; i++) {
        if (eh_fechamento(esperados[i]))
            so_fechamento = 1;
        if (esperados[i] == YYSYMBOL_T_FCHAVE)
            espera_fchave = 1;
    }

    printf("ERRO SINTATICO: token inesperado ");
    if (yypcontext_token(ctx) == YYSYMBOL_YYEOF) {
        printf("\"fim do arquivo\"");
        linha = linha_ultimo_token;     /* a linha do ultimo token lido */
    } else {
        printf("\"%s\"", yytext);      /* o lexema que causou o erro */
    }

    for (i = 0; i < qtd; i++) {
        if (so_fechamento && !eh_fechamento(esperados[i]))
            continue;
        if (espera_fchave && esperados[i] == YYSYMBOL_T_PV)
            continue;   /* ";" aqui seria so o comando vazio */
        printf(impressos == 0 ? ", esperado " : " ou ");
        if (esperados[i] == YYSYMBOL_YYEOF)
            printf("\"fim do arquivo\"");
        else
            printf("\"%s\"", yysymbol_name(esperados[i]));
        impressos++;
    }
    printf(" - LINHA: %d\n", linha);

    erros_sintaticos++;
    return 0;
}

/* Usada pelo Bison para outros erros (ex.: falta de memoria) */
void yyerror(const char *msg) {
    printf("ERRO: %s - LINHA: %d\n", msg, yylineno);
}


/* ==========================================================================
 * FUNCOES DA AST: criacao dos nos (como o createOpNode/createValNode da
 * aula), desenho no estilo do printTree do TM.y e liberacao da memoria.
 * ========================================================================== */

/* ---------------------------- criacao ---------------------------- */

No *createNode(TipoNo tipo, int linha) {
    No *no = (No *) malloc(sizeof(No));
    int i;
    if (no == NULL) {
        printf("ERRO: memoria insuficiente\n");
        exit(1);
    }
    no->tipo = tipo;
    no->linha = linha;
    no->nome = NULL;
    no->valor = 0;
    no->op = 0;
    no->tipo_dado = TIPO_INT;
    for (i = 0; i < MAX_FILHOS; i++)
        no->filho[i] = NULL;
    no->irmao = NULL;
    no->declaracao = NULL;
    return no;
}

/* Mesmo nome e mesma ideia do createOpNode da aula (aqui tambem guarda a linha) */
No *createOpNode(int op, No *esquerda, No *direita, int linha) {
    No *no = createNode(EXP_OP, linha);
    no->op = op;
    no->filho[0] = esquerda;
    no->filho[1] = direita;
    return no;
}

/* Mesmo nome e mesma ideia do createValNode da aula (aqui tambem guarda a linha) */
No *createValNode(int valor, int linha) {
    No *no = createNode(EXP_NUM, linha);
    no->valor = valor;
    return no;
}

No *adiciona_irmao(No *lista, No *no) {
    No *p;
    if (lista == NULL)
        return no;
    p = lista;
    while (p->irmao != NULL)
        p = p->irmao;
    p->irmao = no;
    return lista;
}

/* ---------------------------- impressao ----------------------------
 * Desenho da arvore no mesmo estilo do printTree do TM.y da aula: a raiz
 * em cima, os filhos embaixo, ligados por '/' (filho a esquerda), '|'
 * (filho logo abaixo) e '\' (filho a direita). Cada nivel da arvore ocupa
 * duas linhas do desenho: uma para os rotulos e outra para as ligacoes.
 *
 * O desenho e feito numa matriz de caracteres (o "canvas", como no TM.y).
 * A diferenca e que aqui o tamanho do canvas e calculado a partir da
 * arvore, em vez de ser fixo em 80 colunas x 20 linhas, porque a arvore
 * de uma funcao inteira e bem mais larga que a de uma expressao.
 *
 * Funciona em 3 passos:
 *   1. monta_desenho: copia a AST para uma arvore auxiliar, guardando o
 *      rotulo de cada no e a lista de filhos (filhos + irmaos, em ordem);
 *   2. calcula_largura / posiciona: decide em que coluna fica cada no
 *      (cada subarvore ganha uma faixa de colunas so dela, e o pai fica
 *      centralizado sobre os filhos);
 *   3. fillBuffer (como no TM.y): escreve rotulos e ligacoes no canvas,
 *      e printTree imprime o canvas.
 * ------------------------------------------------------------------- */

#define ESPACO 2            /* colunas em branco entre subarvores vizinhas */

typedef struct Desenho {
    char rotulo[64];
    int  tamanho;           /* strlen(rotulo)                             */
    int  largura;           /* colunas ocupadas pela subarvore inteira    */
    int  x;                 /* coluna do centro do rotulo (o rotulo comeca
                               em x - (tamanho-1)/2)                      */
    int  qtd_filhos;
    struct Desenho **filhos;
} Desenho;

static const char *nome_tipo(TipoDado t) {
    return t == TIPO_VOID ? "void" : "int";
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

/* Texto que representa cada tipo de no no desenho */
static void monta_rotulo(No *no, char *r, int tam) {
    switch (no->tipo) {
        case DECL_VAR:         /* com inicializacao: "int x =" e o valor fica embaixo */
                               snprintf(r, tam, "%s %s%s", nome_tipo(no->tipo_dado), no->nome,
                                        no->filho[0] != NULL ? " =" : ""); break;
        case DECL_VETOR:       snprintf(r, tam, "%s %s[%d]", nome_tipo(no->tipo_dado), no->nome, no->valor); break;
        case DECL_FUNCAO:      snprintf(r, tam, "%s %s()", nome_tipo(no->tipo_dado), no->nome); break;
        case DECL_PARAM:       snprintf(r, tam, "%s %s", nome_tipo(no->tipo_dado), no->nome); break;
        case DECL_PARAM_VETOR: snprintf(r, tam, "%s %s[]", nome_tipo(no->tipo_dado), no->nome); break;
        case STMT_COMPOSTO:    snprintf(r, tam, "{ }");    break;
        case STMT_IF:          snprintf(r, tam, "if");     break;
        case STMT_WHILE:       snprintf(r, tam, "while");  break;
        case STMT_RETURN:      snprintf(r, tam, "return"); break;
        case EXP_ATRIB:        snprintf(r, tam, "=");      break;
        case EXP_OP:           snprintf(r, tam, "(%s)", nome_operador(no->op)); break;
        case EXP_NUM:          snprintf(r, tam, "%d", no->valor); break;
        case EXP_ID:           snprintf(r, tam, "%s", no->nome);  break;
        case EXP_VETOR:        snprintf(r, tam, "%s[]", no->nome); break;
        case EXP_CHAMADA:      snprintf(r, tam, "%s()", no->nome); break;
    }
}

/* Passo 1: copia a AST para a arvore auxiliar do desenho */
static Desenho *monta_desenho(No *no) {
    Desenho *d = (Desenho *) malloc(sizeof(Desenho));
    No *p;
    int i, k = 0;

    monta_rotulo(no, d->rotulo, sizeof(d->rotulo));
    d->tamanho = (int) strlen(d->rotulo);

    /* conta os filhos (cada filho pode ser uma lista de irmaos) */
    d->qtd_filhos = 0;
    for (i = 0; i < MAX_FILHOS; i++)
        for (p = no->filho[i]; p != NULL; p = p->irmao)
            d->qtd_filhos++;

    d->filhos = (Desenho **) malloc((d->qtd_filhos + 1) * sizeof(Desenho *));
    for (i = 0; i < MAX_FILHOS; i++)
        for (p = no->filho[i]; p != NULL; p = p->irmao)
            d->filhos[k++] = monta_desenho(p);
    return d;
}

/* Passo 2a: largura de cada subarvore (o maior entre o rotulo e os filhos) */
static void calcula_largura(Desenho *d) {
    int i, soma = 0;
    for (i = 0; i < d->qtd_filhos; i++) {
        calcula_largura(d->filhos[i]);
        soma += d->filhos[i]->largura;
    }
    if (d->qtd_filhos > 1)
        soma += ESPACO * (d->qtd_filhos - 1);
    d->largura = soma > d->tamanho ? soma : d->tamanho;
}

/* Passo 2b: coluna de cada no. A subarvore de d ocupa as colunas
   [esquerda, esquerda + largura); os filhos sao postos lado a lado e o
   pai fica centralizado entre o primeiro e o ultimo filho. */
static void posiciona(Desenho *d, int esquerda) {
    int i, soma = 0, inicio;

    if (d->qtd_filhos == 0) {
        d->x = esquerda + (d->largura - 1) / 2;
        return;
    }
    for (i = 0; i < d->qtd_filhos; i++)
        soma += d->filhos[i]->largura;
    soma += ESPACO * (d->qtd_filhos - 1);

    inicio = esquerda + (d->largura - soma) / 2;
    for (i = 0; i < d->qtd_filhos; i++) {
        posiciona(d->filhos[i], inicio);
        inicio += d->filhos[i]->largura + ESPACO;
    }
    d->x = (d->filhos[0]->x + d->filhos[d->qtd_filhos - 1]->x) / 2;

    /* garante que o rotulo do pai cabe dentro da sua faixa */
    if (d->x - (d->tamanho - 1) / 2 < esquerda)
        d->x = esquerda + (d->tamanho - 1) / 2;
    if (d->x - (d->tamanho - 1) / 2 + d->tamanho > esquerda + d->largura)
        d->x = esquerda + d->largura - d->tamanho + (d->tamanho - 1) / 2;
}

/* Altura da arvore (como o getHeight do TM.y) */
static int getHeight(Desenho *d) {
    int i, maior = 0;
    for (i = 0; i < d->qtd_filhos; i++) {
        int a = getHeight(d->filhos[i]);
        if (a > maior) maior = a;
    }
    return maior + 1;
}

/* Passo 3: escreve o no, as ligacoes e os filhos no canvas */
static void fillBuffer(Desenho *d, char **canvas, int nivel) {
    int linha = nivel * 2;
    int ini = d->x - (d->tamanho - 1) / 2; /* primeira coluna do rotulo */
    int fim = ini + d->tamanho - 1;       /* ultima coluna do rotulo   */
    int i, c;

    memcpy(&canvas[linha][ini], d->rotulo, d->tamanho);

    for (i = 0; i < d->qtd_filhos; i++) {
        Desenho *f = d->filhos[i];
        char ligacao;
        int do_meio = (i > 0 && i < d->qtd_filhos - 1);

        if (d->qtd_filhos == 1 || (do_meio && f->x >= ini && f->x <= fim))
            ligacao = '|';                      /* filho logo abaixo do pai */
        else if (f->x < d->x)
            ligacao = '/';                      /* filho a esquerda do pai  */
        else
            ligacao = '\\';                     /* filho a direita do pai   */
        canvas[linha + 1][f->x] = ligacao;

        /* "____" ao lado do rotulo, ate a ligacao do filho mais distante */
        if (i == 0)
            for (c = f->x + 1; c < ini; c++)
                canvas[linha][c] = '_';
        if (i == d->qtd_filhos - 1)
            for (c = fim + 1; c < f->x; c++)
                canvas[linha][c] = '_';

        fillBuffer(f, canvas, nivel + 1);
    }
}

static void libera_desenho(Desenho *d) {
    int i;
    for (i = 0; i < d->qtd_filhos; i++)
        libera_desenho(d->filhos[i]);
    free(d->filhos);
    free(d);
}

/* Desenha a arvore de uma declaracao (uma funcao ou uma variavel global) */
static void printDeclaracao(No *no) {
    Desenho *d = monta_desenho(no);
    int linhas, colunas, i, j;
    char **canvas;

    calcula_largura(d);
    posiciona(d, 0);
    linhas  = getHeight(d) * 2 - 1;
    colunas = d->largura;

    canvas = (char **) malloc(linhas * sizeof(char *));
    for (i = 0; i < linhas; i++) {
        canvas[i] = (char *) malloc(colunas + 1);
        memset(canvas[i], ' ', colunas);
        canvas[i][colunas] = '\0';
    }

    fillBuffer(d, canvas, 0);

    for (i = 0; i < linhas; i++) {
        j = colunas - 1;                      /* tira os espacos do fim */
        while (j >= 0 && canvas[i][j] == ' ') j--;
        canvas[i][j + 1] = '\0';
        printf("%s\n", canvas[i]);
        free(canvas[i]);
    }
    free(canvas);
    libera_desenho(d);
}

/* Cada declaracao do programa (funcoes e variaveis globais) e desenhada
   separadamente, na ordem do codigo, para o desenho nao ficar largo demais. */
void printTree(No *raiz) {
    No *p;
    int n = 1;
    for (p = raiz; p != NULL; p = p->irmao) {
        printf("--- Declaracao %d (linha %d) ---\n\n", n++, p->linha);
        printDeclaracao(p);
        printf("\n");
    }
}

/* ---------------------------- liberacao ---------------------------- */

void freeAST(No *raiz) {
    while (raiz != NULL) {
        No *proximo = raiz->irmao;
        int i;
        for (i = 0; i < MAX_FILHOS; i++)
            freeAST(raiz->filho[i]);
        free(raiz->nome);
        free(raiz);
        raiz = proximo;
    }
}
