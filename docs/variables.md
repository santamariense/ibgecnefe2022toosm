# Variáveis de Ajustes e Parâmetros de Decisão para Importação de Endereços (IBGE / OpenStreetMap)

Este documento formata os itens de decisão comunitária e as variáveis de ajustes notados para o processo de importação e padronização de dados espaciais e cadastrais.

---

## 40. A ser decidido pela comunidade

### 1. Deslocamento e Alinhamento
* **Variável:** `offset_alinhamento_faces`
* **Descrição:** Offset contendo a distância do alinhamento original das faces para dentro da quadra.
* **Opções:** `0` a `x` metros.
* **Critério de Aceitação:** Definir limite máximo de deslocamento para evitar saltos indevidos em feições urbanas.

### 2. Tratamento de Ruas Sem Identificação
* **Variável:** `tratamento_ruas_sem_nome`
* **Descrição:** Numeração em ruas com nomes como "Sem Nome", "Sem Denominação", "S/N".
* **Opções:**
  * **Importar normalmente:** Ficando para serem corrigidas quando se conhecer o nome ou quando a rua receber nome (relativamente fácil de detectar).
  * **Não importar:** Ficando como possibilidade de revisão para os próximos anos ou mesmo para o próximo censo.

### 3. Conflitos entre `addr:street` e `addr:place`
* **Variável:** `resolucao_conflito_street_place`
* **Descrição:** Compatibilização entre `addr:street` e `addr:place`.
* **Procedimento:** Apresentam-se as opções prontas (tabela preenchida pela comunidade). Havendo discordância, vota-se cada discordância em separado.

### 4. Extração de Sub-complementos
* **Variável:** `extracao_sub_complementos`
* **Descrição:** Como cada complemento deve ser minerado para extração de complementos dentro de complementos.

### 5. Quilometragens e Marcos Rodoviários
* **Variável:** `extracao_addr_milestone`
* **Descrição:** Qual o procedimento a ser adotado para extração da tag `addr:milestone` (o "KM" existente em alguns endereços atrelados a rodovias).

### 6. Intervalo de Numeração Predial
* **Variável:** `intervalo_housenumber_aceito`
* **Descrição:** Qual intervalo de numeração será aceito para ser `addr:housenumber`.

### 7. Dicionário de Correção Ortográfica e Acentuação
* **Variável:** `dicionario_correcao_ortografica`
* **Descrição:** Quais palavras do "dicionário" serão usadas para fazer a acentuação, ou mesmo correção de palavras, quer seja em nomes de ruas ou em outros campos.
* **Nota de Licenciamento:** É preciso atentar para não contaminar os dados com uso de dicionário que venha a causar qualquer problema de incompatibilidade com a Open Database License (ODbL) usada pelo OSM.

### 8. Pontos de Interesse (POI)
* **Variável:** `importacao_pontos_interesse`
* **Descrição:** Quais pontos de interesse serão importados? Todos? Se não todos, quais?
* **Procedimento:** Havendo divergências de tags, realizar votação.

### 9. Validação Cruzada com Censo 2010
* **Variável:** `cruzamento_censo_2010`
* **Descrição:** Possibilidade de confirmar alguns dados usando dados do Censo de 2010.
* **Questão:** Como faríamos para diferenciar, por exemplo, um número de porta (ou CEP) que consta no CNEFE 2022, mas não no de 2010? Usaríamos a tag `source` para isso?

### 10. Múltiplos Blocos por Endereço
* **Variável:** `tratamento_multiplos_blocos`
* **Descrição:** Um endereço pode conter vários blocos. Vamos importar cada um deles de forma separada? Qual o procedimento a ser adotado para separar um do outro?

### 11. Nome do Prédio / Edifícios
* **Variável:** `nome_predio_tag`
* **Sub-variáveis:**
  * **Extração:** Como deve ser extraído? De qual campo? Quais os prefixos de nomes que podem ser considerados? (Ex: Edifício, Prédio).
  * **Chave OSM:** Qual a chave da tag a ser usada? (`addr:housename=*`? `building=* + name=*`? `building:name=*`?)

### 12. Identificador Único do Domicílio
* **Variável:** `ibge_cod_unico`
* **Descrição:** `COD_UNICO` contém número identificador de domicílio. O código é permanente? Se sim, vale a pena importar? Com qual tag? (`IBGE:COD_UNICO`?)

### 13. Nome de Estabelecimentos Comerciais
* **Variável:** `nome_estabelecimento`
* **Descrição:** O que vai na tag `name` quando se trata do nome do estabelecimento?
* **Opção Proposta:** O valor vai para `description`. Se tiver menos de 10 ocorrências, vai para `name`.

### 14. Valores para `addr:flats`
* **Variável:** `valores_addr_flats`
* **Descrição:** Quais valores vão para o `addr:flats`? (Ex: Apartamento, Quitinete, Sala...).

### 15. Endereços em Rodovias (`ref=*` vs `name=*`)
* **Variável:** `compatibilizacao_rodovias`
* **Descrição:** O que fazer com `addr:street` que não se interligam com o `name=*` da rua, mas sim com o `ref=*`? Exemplo: endereço na Rodovia BR-123. No OSM não costumamos repetir o `ref=*` no nome da rua. Para compatibilizar, vamos passar a repetir? Ou será que neste caso a compatibilização se dá pelo `ref`?

### 16. Tratamento de Zerais à Esquerda
* **Variável:** `remover_zeros_esquerda`
* **Descrição:** Números com zeros à esquerda devem ser removidos?

### 17. Distância Máxima de Deslocamento de Pontos
* **Variável:** `limite_deslocamento_metros`
* **Descrição:** Sugestão de não mover um ponto se a distância a ser deslocada for maior que `X` metros.

### 18. Letras Modificadoras de Numeração
* **Variável:** `destino_letra_modificadora`
* **Descrição:** Letra modificadora deve ir junto com `addr:housenumber` ou deve ir em tag própria como `addr:unit` ou `addr:door`?

### 19. Uso de Tag de Alinhamento (FIXME)
* **Variável:** `uso_tag_fixme_alinhamento`
* **Descrição:** É necessária a tag `fixme` que trata sobre pontos a serem alinhados?

### 20. Etiqueta Proxy de Controle
* **Variável:** `etiqueta_proxy_fixmeibge`
* **Descrição:** Uso de etiqueta proxy do tipo `fixmeIBGE`.

### 21. Escopo de `addr:housenumber`
* **Variável:** `conteudo_addr_housenumber`
* **Sub-questões:**
  * O que deve ir em `addr:housenumber=*`?
  * O que pode ir junto do número em `addr:housenumber`? Tudo? A-Z apenas?

### 22. Órgão Emissor da Numeração
* **Variável:** `orgao_emissor_numeracao`
* **Opções de Tratamento:**
  1. Colocar em uma nota: "Número FNS", "Número SUCAM", etc.
  2. Tratar como o que de fato é: modificador do endereço e colocar em `addr:housenumber`.
  3. Colocar em `addr:unit`.
  4. Ignorar.

---

## Outros Parâmetros e Variáveis de Ajuste

### Chaves e Atributos Gerais
* `IBGE:COD_UNICO_ENDERECO`
* `addr:city`

### Operadores de Numeração (`addr:housenumber:operator`)
Valores extraídos de `DSC_MODIFICADOR` para determinar o operador da numeração de porta:

> ['SUCAM', 'SMS', 'FUNASA', 'SUS', 'COELBA', 'IBGE', 'ENERGISA', 'RGE', 'COSERN', 'CELG', 'CELPE', 'EDAM', 'ENERGIA', 'EMBASA', 'CELTINS', 'CHESP', 'COMPESA', 'SAAE', 'CEPISA', 'EQUATORIAL', 'SMSA', 'ENEL', 'CRELUZ', 'CEMAT', 'INCRA', 'CEEE', 'ENERGIS', 'A COELBA', 'COPEL', 'SESAI', 'RGE SUL', 'CAGECE', 'CELPA', 'COELCE', 'SULGIPE', 'B COELBA', 'SUCAN', 'CELESC', 'SEMSA', 'PEVA', 'CEAL', 'CEMIG', 'CEAM', 'DMAE', 'CAERN', 'SMSM', 'SEMS', 'CERFOX', 'ELETROPAULO', 'AES SUL', 'ENEGISA', 'RGESUL', 'ELETROBRAS', 'EQUATORIAL ENERGIA', 'CEE', 'PMSS', 'AESSUL', 'CONTADOR', 'CERTEL', 'CAIXA DE ENERGIA', 'COELBA A', 'SAESI', 'CELP', 'NEOENERGIA', 'SMSC', 'CAIXA DE LUZ', 'ELETROB', 'SAELPA', 'ELEKTRO', 'PADRAO ENERGISA', 'RELOGIO DE ENERGIA', 'POSTE COELBA', 'CEMAR', 'COPEL MED', 'COELBA MOD A', 'SESAB', 'CORREIO', 'CORREIOS', 'BPMRURAL', 'RELOGIO DE LUZ', 'A COELB', 'ACOELBA', 'POSTE DA COELBA', 'COPASA', 'MEDIDOR DE ENERGIA', 'PADRAO ENERGIA', 'CAGEPA', 'CERTHIL', 'MEDIDOR', 'PADRAO COELBA', 'ENDEMIAS', 'CAEMA', 'MEDIDOR DO RELOGIO', 'PADRAO DE LUZ', 'CORSAN', 'SISAR', 'COSERN', 'POSTE DE ENERGIA', 'SANASA', 'AMAZONAS ENERGIA', 'AESUL', 'COPEL MEDIDOR', 'PATRULHA RURAL', 'CT ENERGISA', 'BCOELBA', 'CENF', 'DAESC', 'ENERGISA PB', 'SESACRE', 'COPREL', 'CAIXA CORREIO', 'CX CORREIO']

### Numeração Alternativa (`addr:alt_housenumber`)
* **Derivação:** Derivado de `DSC_MODIFICADOR` (Exemplo: "COELBA 45").

### Exclusão de Áreas Complexas
* **Variável:** `ignorar_areas`
* **Descrição:** Devido à complexidade de tentar estimar áreas, estas podem ficar para projetos paralelos.
* **Ação:** Ignorar tags como `landuse=*`, `building=*`, etc.
