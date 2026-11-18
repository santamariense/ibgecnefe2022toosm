# IBGE CNEFE — Preparação e Carga dos Dados no PostgreSQL

This project is built and intended to run on Linux Debian.

## 1. Download dos datasets

### 1a. Pontos de endereços — CNEFE 2022

    wget --no-passive-ftp -r --no-parent https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2022/Arquivos_CNEFE/UF/

### 1b. Faces de logradouros — Censo 2022

    wget --no-passive-ftp -r --no-parent https://geoftp.ibge.gov.br/recortes_para_fins_estatisticos/malha_de_setores_censitarios/censo_2022/base_de_faces_de_logradouros_versao_2022_censo_demografico/shp/

### 1c. Pontos de endereços — CNEFE 2010

    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/AC/12.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/AL/27.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/AP/16.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/AM/13.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/BA/29.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/CE/23.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/DF/53.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/ES/32.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/GO/52.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/MA/21.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/MT/51.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/MS/50.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/MG/31.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/PA/15.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/PB/25.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/PR/41.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/PE/26.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/PI/22.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/RJ/33.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/RN/24.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/RS/43.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/RO/11.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/RR/14.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/SC/42.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/SP/35.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/SE/28.zip
    wget -c https://ftp.ibge.gov.br/Cadastro_Nacional_de_Enderecos_para_Fins_Estatisticos/Censo_Demografico_2010/TO/17.zip

### 1d. Faces de 2010

À exceção de pequenas diferenças, os identificadores das faces permanecem os mesmos ao longo dos anos, com melhorias de qualidade.

Por isso, será utilizada a base de faces de 2022.

A base de faces de 2010 pode ser útil, porém, para detectar nomes de logradouros que foram alterados entre 2010 e 2022.


## 2. Relação entre a ordem das faces e os pontos de endereço

O recenseamento é realizado quadra por quadra, no sentido horário, começando pela face 001 e seguindo até a n-ésima face.

Isso implica que, com as faces alinhadas, ainda é possível estimar a posição dos pontos de endereço de 2010 no mapa.

Também é possível utilizar essa relação para estimar:

- mudanças nos nomes das ruas;
- numerações que passaram a existir;
- numerações que deixaram de existir;
- CEPs que foram alterados;
- CEPs que permaneceram iguais;
- outras alterações nos endereços entre 2010 e 2022.


## 3. Descompactar todos os arquivos

Executar este passo dentro da pasta que contém os arquivos `.zip` baixados.

O procedimento deve ser feito para:

- pontos de endereços de 2010;
- pontos de endereços de 2022;
- faces.

Se os arquivos estiverem em pastas separadas, criar uma pasta para cada tipo de dado:

- uma pasta para os pontos de endereço;
- uma pasta para as faces.

Depois, reunir cada tipo de arquivo na respectiva pasta.

Com os `.zip` dentro da pasta atual:

    for file in *.zip; do unzip "$file" -d ./; done


## 4. Unir todos os arquivos em um único arquivo

### 4a. Pontos de endereços — 2022

Unir todos os CSVs em um único arquivo:

    cat *.csv > dadoscrus.csv

### 4b. Pontos de endereços — 2010

Unir todos os TXT em um único arquivo:

    cat *.txt > dadoscrus2010.txt


## 5. Validar os pontos de endereços de 2022

Testar se existe alguma linha contendo vírgula.

Resultado esperado: nenhuma linha.

    sed -n '/,/p' dadoscrus.csv

Como não existem vírgulas, o arquivo pode ser convertido de `;` para `,`.


## 6. Converter `;` para `,` — CNEFE 2022

Substituir todos os `;` por `,`:

    sed 's/;/,/g' dadoscrus.csv > temp.csv && mv temp.csv dadoscrus.csv


## 7. Validar a quantidade de colunas — CNEFE 2022

O arquivo deve possuir 34 campos, portanto, 33 separadores `,` por linha.

Executar:

    awk -F',' 'NF-1 != 33' dadoscrus.csv

Resultado esperado: nenhuma saída.

Isso confirma que não existem linhas com quantidade diferente de 33 separadores.


## 8. Preparar os pontos de endereços de 2010

Os dados de endereço de 2010 possuem vírgulas dentro dos campos.

Como o script de importação utiliza a vírgula como delimitador, é necessário substituir temporariamente as vírgulas internas por um caractere coringa.

### 8a. Testar a existência de vírgulas

Resultado esperado: positivo.

    sed -n '/,/p' dadoscrus2010.txt

### 8b. Testar se o caractere coringa já existe

Resultado esperado: negativo.

    sed -n '/>/p' dadoscrus2010.txt

### 8c. Substituir `,` por `?`

Usar `?` como caractere coringa temporário:

    sed -i 's/,/?/g' dadoscrus2010.txt

A correção/restauração do caractere original deverá ser feita posteriormente no banco de dados.


## 9. Carregar os dados no PostgreSQL

### 9a. Carregar pontos de endereços

Antes de executar os scripts, configurar os parâmetros necessários conforme as instruções existentes dentro de cada script.

#### CNEFE 2022

    python3 01_loadcsv2psql.py

#### CNEFE 2010

    python3 01_loadtxt2psql.py


### 9b. Carregar faces

Primeiro, colocar todos os arquivos de faces dos municípios dentro de uma mesma pasta.

Para localizar os arquivos e gerar os comandos de movimentação:

    find /caminho/para/faces/pasta_estados -type f -exec echo mv -t /caminho/para/faces_por_municipios {} +

Depois, executar o script de importação dos SHPs:

    python3 02_loadshp2psql.py


## 10. Importar municípios do IBGE

Importar do IBGE os dados dos municípios, incluindo:

- nome;
- geometria;
- área;
- geocódigo.

Os imports estão definidos no arquivo:

    src/sql/ibge_imports.sql


## Fluxo resumido

    1. Baixar CNEFE 2022
       ├── Pontos de endereços
       └── Faces de logradouros

    2. Baixar CNEFE 2010
       └── Pontos de endereços

    3. Descompactar os arquivos

    4. Consolidar os arquivos
       ├── 2022 → dadoscrus.csv
       └── 2010 → dadoscrus2010.txt

    5. Preparar CNEFE 2022
       ├── validar vírgulas
       ├── substituir ; por ,
       └── validar 33 separadores por linha

    6. Preparar CNEFE 2010
       └── substituir , por ? temporariamente

    7. Importar no PostgreSQL
       ├── 2022 → 01_loadcsv2psql.py
       ├── 2010 → 01_loadtxt2psql.py
       └── faces → 02_loadshp2psql.py

    8. Importar dados de municípios
       └── src/sql/ibge_imports.sql

