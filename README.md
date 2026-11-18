# ibgecnefe2022toosm

## Import IBGE files to database

Check the procedure step by step on:
[`docs/import_to_db.md`](docs/import_to_db.md)

---

## For Comparisons

Places and highways were extracted from OpenStreetMap (OSM) for comparison purposes.

- **Places Extraction**
  Check the method for extracting places in:
  [`osm_data_for_comparison/places/README.md`](osm_data_for_comparison/places/README.md)

- **Roads Extraction**
  Check the method for extracting roads in:
  [`osm_data_for_comparison/highways/README.md`](osm_data_for_comparison/highways/README.md)

- **Comparison SQL**
  The actual comparisons are performed using the SQL script:
  [`src/sql/compare_cnefe200data_to_osmdata.sql`](src/sql/compare_cnefe200data_to_osmdata.sql)

---

## Formatação de dados importados para o banco de dados

`src/sql/first_format_original_data.sql`

---

## Cria um tabela de CEPs únicos e as relaciona com suas respectivas faces de logradouros

Código disponível em `src/sql/make_postal_code_map.sql`

---

## Pontos de endereços: Identificação do que contém em cada campo + Equivalência entre os tipos de complementos do IBGE com tags do OpenStreetMap + Apontamentos de dados úteis ao OSM

See [Data Dictionary](docs/data_dictionary.md)

---

## POIs Extraction

See [Data Dictionary](docs/pois_extraction.md)

---

## Normalization Dictionary

See [Normalization Dictionary](docs/normalization_dictionary.md)

---

## Pontos de endereços: Montagem de dicionários de palavras a serem substituidas, principalmente para correção de falta de acentuação

Source not contacted: https://portilexicon.icmc.usp.br/ - CC-BY 4.0 | contatar https://www.linkedin.com/in/lucasgmm/

This was the step that took most of the time. First, no lexicon or dictionary of replacements in Portuguese that is compatible with ODbL (OSM License) was found. It was opted to avoid using dictionaries of replacements from dubious sources that could claim copyright. So, the strategy here was to join small compatible sources that were being found along the time. Hundreds of thousands of words were corrected manually in this meanwhile, especially the words whose corrected versions are not just missing accents, improving the quality of the normalization dicionary.

The first set of corrections on the dictionary of replacements was built from OSM dataset itself.

Uma forma de tentar contornar isso é montar um dicionário de palavras com a própria base de dados do OSM no Brasil e outros países de língua portuguesa. Neste caso o dicionário de subtituições fica sob a licença ODbL.

Feito isso foi checada de forma manual todas as palavras com mais de 1 ocorrência, e deletada as que estavam acentuadas de forma incorreta. As palavras com apenas 1 ocorrência também foram excluídas pois (1) são muitas palavras (quase a metade da lista), a maioria erradas ou de difícil checacagem, mesmo que correta, vale mais a pena checar ao importar já no mapa.

Algumas situações podem levar a substituição por palavra acentuada de forma incorreta, porém aqui a ideia é minimizar os trabalhos de correções.

Essa tabela só corrige acentuação e não a palavra, caso tenha letras a mais ou a menos.

Later other compatible sources was found like Wikidata, that helped with corrections.

### Formação do dicionário:

-- Extração de palavras em língua portuguesa de Arquivo OSM

* Rodar extract_words_from_portuguese_countries_on_osm.py, seguindo as instruções lá presentes.
* Rodar 01_loadcsv2psql.py, ajustando para carregar o dicionário para o banco de dados.
* Usar também 01_loadcsv2psql.py para carregar as correções manuais.
* Os comandos SQL para compor os dicionários estão em src/sql/build_dictionary.sql

---

## Pontos de endereços: Criar funções e procedimentos

### Format text according to dictionary

See `functions.sql`: `public.format_text(TEXT, TEXT, TEXT);`

For massive formatting, field by field: The `parallel_text_update.py` script normalizes values in a specified field of the `public.dados_tipos_corrigidos` table using dictionary-based replacements, processing data in parallel and supporting automatic recovery if interrupted (it is resumable). To use it, run `python3 parallel_text_update.py <field_name> [reset]`, where `<field_name>` is the column to process and `reset` (optional) forces the script to restart from scratch. If the field does not exist, the script exits with an error message. Finally, `format_domiciles_field_texts_according_to_the_dictionary.sql` organizes all the corrected text in the same schema.

And, `parallel_text_update_faces.py` works similarly, but for updating parts of street names in the table `public.faces_de_logradouros`.

### Extrair complementos convertendo na tipologia adotada (Casa, Apartamento, Ala, etc)

See `functions.sql`: `public.extract_comp(TEXT, TEXT, TEXT);`

---

## Populate addresses points (addresses + POIs) and align them to block faces:

`src/sql/make_data_by_geocode_area.sql`

---

## Metodologia a ser adotada para a importação (subida de dados pro OSM)

Cria-se um website com ferramentas que ajudam no processo de ajuste e inserção no OSM, mantendo a qualidade dos dados. O mapeador seleciona a área que quer importar e no JOSM vai carregar uma camada com os dados a serem importados, e uma com os dados do OSM, então por meio do plugin conflação, vai se adicionando os dados que estão prontos para importar para a camada principal. Quando tudo já estiver pronto, faz-se a subida dos dados pro OSM.

Nesse processo será preciso ajustar para que os nomes das ruas como estão no OSM, estão batendo com os nomes que estão nos endereços a serem importados. Para isso também existe uma estilo de pintura no JOSM que facilita a identificação por meio de cores das que estão ou não batendo. Em algumas cidades será aconselhável manter os nomes como estão no OSM, já em outras, será melhor ajustar conforme o IBGE.

---

# UPDATE Routines

The following order has to be followed so that the final result contemplate all the base updates in the final result.

## Step 1. Update dictionary table `dictionary.replace_from_to` on the database

Rebuild `/src/sql/build_dictionary.sql` fully when expressions need to be added adjusted, or when necessary. For regular words correction update, make UPDATE statements for that. There are samples os statements in `/dicionarios/update_and_insert_statement_pattern_samples.ods`.

## Step 2. It is time to apply the dictionary into the CNEFE domiciles dataset.

Run `/srq/py/parallel_text_update.py` over each field in the dataset. It takes from a few minutes up to 11 hours (NOM_SEG_LOGR) and even 24h (DSC_ESTABELECIMENTO) to run depending on the target field.

Run each command at a time:

```bash
python3 parallel_text_update.py DSC_LOCALIDADE reset
python3 parallel_text_update.py NOM_TIPO_SEGLOGR reset
python3 parallel_text_update.py NOM_TITULO_SEGLOGR reset
python3 parallel_text_update.py NOM_SEGLOGR reset
python3 parallel_text_update.py DSC_MODIFICADOR reset
python3 parallel_text_update.py NOM_COMP_ELEM1 reset
python3 parallel_text_update.py VAL_COMP_ELEM1 reset
python3 parallel_text_update.py NOM_COMP_ELEM2 reset
python3 parallel_text_update.py VAL_COMP_ELEM2 reset
python3 parallel_text_update.py NOM_COMP_ELEM3 reset
python3 parallel_text_update.py VAL_COMP_ELEM3 reset
python3 parallel_text_update.py NOM_COMP_ELEM4 reset
python3 parallel_text_update.py VAL_COMP_ELEM4 reset
python3 parallel_text_update.py NOM_COMP_ELEM5 reset
python3 parallel_text_update.py VAL_COMP_ELEM5 reset
python3 parallel_text_update.py DSC_ESTABELECIMENTO reset
python3 parallel_text_update.py DSC_LOCALIDADE 5300108 reset
python3 parallel_text_update.py NOM_TIPO_SEGLOGR 5300108 reset
python3 parallel_text_update.py NOM_TITULO_SEGLOGR 5300108 reset
python3 parallel_text_update.py NOM_SEG_LOGR 5300108 reset
python3 parallel_text_update.py DSC_MODIFICADOR 5300108 reset
python3 parallel_text_update.py NOM_COMP_ELEM1 5300108 reset
python3 parallel_text_update.py VAL_COMP_ELEM1 5300108 reset
python3 parallel_text_update.py NOM_COMP_ELEM2 5300108 reset
python3 parallel_text_update.py VAL_COMP_ELEM2 5300108 reset
python3 parallel_text_update.py NOM_COMP_ELEM3 5300108 reset
python3 parallel_text_update.py VAL_COMP_ELEM3 5300108 reset
python3 parallel_text_update.py NOM_COMP_ELEM4 5300108 reset
python3 parallel_text_update.py VAL_COMP_ELEM4 5300108 reset
python3 parallel_text_update.py NOM_COMP_ELEM5 5300108 reset
python3 parallel_text_update.py VAL_COMP_ELEM5 5300108 reset
python3 parallel_text_update.py DSC_ESTABELECIMENTO 5300108 reset
```

The next step is to run the following sql queries. It is suggested to run them part by part and not all files at once.

* `/src/sql/format_domiciles_field_texts_according_to_the_dictionary_5300108.sql`
* `/src/sql/format_domiciles_field_texts_according_to_the_dictionary.sql`

It is time to detect POIs and populate them with POIs identifiers like amenity, craft, office, shop, etc. Run every query step by step.

* `/src/sql/handling_DSC_ESTABELECIMENTO.sql`

NOw, it is time to clean POIs table for its final form:

* `/src/py/cleaning_after_populating_pois_table_fields.sql`


# Disclosure

The plans and procedures described in this documentation may change throughout the project as the work progresses. Some documentation may therefore differ from, or no longer fully reflect, the details of the final implementation and results.


## Adjustment Variables and Parameters

To check the community decision items, adjustment variables, and decision parameters for data import and standardization, refer to the detailed document:- [`docs/variables.md`](docs/variables.md)


