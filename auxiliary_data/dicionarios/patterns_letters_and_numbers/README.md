
# Dicionário de Padrões Corrigidos

## Descrição

Este script em Python tem como objetivo transformar padrões com placeholders (como `@`, `#`, `$`, `%` e `*`) em descrições completas e corrigidas, utilizando os números encontrados nas palavras de entrada.

Ele processa dois arquivos CSV:

1. Um arquivo com palavras originais e seus respectivos padrões (`original_words_to_be_replaced.csv`).
2. Um arquivo contendo os padrões e suas descrições textuais (`patterns_for_replacement.csv`).

O resultado é um arquivo CSV chamado `dict_final_patterns_corrected.csv` que contém duas colunas:

- `replace_from`: palavra original.
- `replace_to`: descrição completa e corrigida da palavra.

## Como funciona

O script faz o seguinte:

1. Carrega os padrões e suas descrições do arquivo `patterns_for_replacement.csv`.
2. Lê as palavras no arquivo `original_words_to_be_replaced.csv`.
3. Para cada palavra:
   - Extrai todos os números em ordem de aparição.
   - Substitui os placeholders da descrição (`@`, `#`, `$`, `%`, `*`) por esses números, na ordem correta.
4. Gera um arquivo final `dict_final_patterns_corrected.csv` com os pares de palavra original e sua versão corrigida.

## Estrutura dos arquivos de entrada

### 1. `original_words_to_be_replaced.csv`

- Separador: vírgula `,`
- Cabeçalho: obrigatório
- Colunas:
  - **word**: palavra original que contém letras e números.
  - **original_pattern**: padrão correspondente à palavra.

**Exemplo de conteúdo:**

```
word,original_pattern
Q10L23,Q@L#
Q10L28C1,Q@L#C$
Q10L2O,Q@L#O
Q10L3,Q@L#
Q10LOTE09,Q@LOTE#
```

### 2. `patterns_for_replacement.csv`

- Separador: ponto e vírgula `;`
- Cabeçalho: não necessário
- Colunas:
  - **original_pattern**: padrão com placeholders (`@`, `#`, `$`, `%`, `*`).
  - **corrected_pattern**: descrição completa com placeholders prontos para substituição.

**Exemplo de conteúdo:**

```
Q@L#;Quadra @ Lote #
Q@L#C$;Quadra @ Lote # C $
Q@L#O;Quadra @ Lote # O
Q@LOTE#;Quadra @ Lote #
```

## Regras de substituição dos placeholders

Os placeholders são substituídos pelos números encontrados na palavra, seguindo a ordem:

| Placeholder | Descrição             |
|--------------|-----------------------|
| `@`          | Primeiro número       |
| `#`          | Segundo número        |
| `$`          | Terceiro número       |
| `%`          | Quarto número         |
| `*`          | Quinto número         |

## Saída

O arquivo de saída `dict_final_patterns_corrected.csv` contém:

- Cabeçalho: `replace_from;replace_to`
- Dados: cada linha representa a palavra original e sua descrição corrigida.

**Exemplo de saída:**

```
replace_from;replace_to
Q10L23;Quadra 10 Lote 23
Q10L28C1;Quadra 10 Lote 28 C 1
Q10L2O;Quadra 10 Lote 20 O
Q10L3;Quadra 10 Lote 3
Q10LOTE09;Quadra 10 Lote 09
```

## Observações

- Caso o padrão da palavra não seja encontrado no arquivo `patterns_for_replacement.csv`, a linha será ignorada.
- O script espera que ambos os arquivos estejam codificados em UTF-8.
