# Compilador para a linguagem C-

Compilador para a linguagem didática **C-**, definida no Apêndice A do livro
*Compiladores: Princípios e Práticas*, de Kenneth C. Louden.
Projeto desenvolvido para a disciplina de Compiladores da UNIFESP.

O compilador foi implementado em **C**, com **Flex** (analisador léxico) e
**Bison** (analisador sintático).

## Etapas do compilador

1. **Analisador léxico:** reconhece os tokens do C- (palavras-chave,
   identificadores, números, operadores e delimitadores), com a linha de
   cada um. Um erro léxico interrompe a compilação.
2. **Analisador sintático:** verifica a gramática do Apêndice A.2, mostra os
   erros sintáticos e se recupera para continuar a análise.
3. **Árvore sintática abstrata (AST):** montada durante a análise sintática
   e desenhada no terminal.
4. **Tabela de símbolos:** registra o nome, o tipo e o escopo de cada
   identificador, usando uma pilha de escopos.
5. **Analisador semântico:** detecta identificadores não declarados,
   declarações duplicadas, incompatibilidades de tipo e as regras de
   `main()`, `input()` e `output()`.
6. **Gerador de código intermediário:** produz código de três endereços
   (sem otimização), guardado em quádruplas.

## Estrutura dos arquivos

| Arquivo | Conteúdo |
|---|---|
| `scanner.l` | Analisador léxico (Flex) |
| `parser.y` | Analisador sintático (Bison) e construção/desenho da AST |
| `tabela.h`, `tabela.c` | Tabela de símbolos |
| `semantico.h`, `semantico.c` | Analisador semântico |
| `codigo.h`, `codigo.c` | Gerador de código intermediário |
| `main.c` | Programa principal (chama as etapas em ordem) |
| `Makefile` | Compilação do projeto |
| `exemplos de uso do material desenvolvido/` | Programas C- de teste: válidos e com erros léxicos, sintáticos e semânticos |
| `Relatório Compilador C-` | Relatório do Projeto |

## Compilação e execução

As instruções estão em Instruções de compilação e execução.md

## Integrantes

- Felipe Freitas D' Elia.
- João Pedro Navarro Okita
- João Pedro Soldera Snabaits Markues
- Lucas Gonzaga Prado
