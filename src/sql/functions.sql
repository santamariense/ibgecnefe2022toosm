
--+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+--


-- Determine addr:place X addr:street | Thoroughfare Types

DROP FUNCTION IF EXISTS public.is_specified_logr_type(TEXT,TEXT);
CREATE OR REPLACE FUNCTION public.is_specified_logr_type(nom_tipo_seglogr TEXT, thoroughfare_type TEXT)
RETURNS BOOLEAN
LANGUAGE plpython3u
AS $$

  tipo_logradouro_street = [
                              '10A TRAVESSA', '11A TRAVESSA', '12A TRAVESSA', '13A TRAVESSA', '14A TRAVESSA', '15A TRAVESSA',
                              '16A TRAVESSA', '17A TRAVESSA', '18A TRAVESSA', '1A AVENIDA', '1A PARALELA', '1A RUA', '1A SUBIDA', 
                              '1A TRAVESSA', '1A TRAVESSA DA AVENIDA', '1A TRAVESSA DA RODOVIA', '1A TRAVESSA DA RUA', '1A VILA',
                              '1O BECO', '20A TRAVESSA', '2A AVENIDA', '2A PARALELA', '2A RUA', '2A SUBIDA', '2A TRAVESSA', 
                              '2A TRAVESSA DA AVENIDA', '2A TRAVESSA DA RODOVIA', '2A TRAVESSA DA RUA', '2O BECO', '3A AVENIDA',
                              '3A RUA', '3A TRAVESSA', '3A TRAVESSA DA AVENIDA', '3A TRAVESSA DA RUA', '3O BECO', '4A AVENIDA', 
                              '4A RUA', '4A SUBIDA', '4A TRAVESSA', '4A TRAVESSA DA AVENIDA', '4A TRAVESSA DA RUA', '4O BECO', 
                              '5A AVENIDA', '5A RUA', '5A TRAVESSA', '5A TRAVESSA DA AVENIDA', '5A TRAVESSA DA RUA', '5O BECO', 
                              '6A AVENIDA', '6A RUA', '6A TRAVESSA', '7A TRAVESSA', '8A RUA', '8A TRAVESSA', '9A TRAVESSA', 'ACESSO',
                              'ACESSO LOCAL', 'ALAMEDA', 'ANEL', 'ANEL VIARIO', 'ANTIGA ESTRADA', 'ARTERIA', 'ATALHO', 'AVENIDA', 
                              'AVENIDA CONTORNO', 'AVENIDA MARGINAL', 'AVENIDA PERIMETRAL', 'BALAO', 'BECO', 'BEIRA', 'BEIRADA', 
                              'BOULEVARD', 'BULEVAR', 'CALCADA', 'CALCADAO', 'CAMINHO', 'CANTEIRO', 'CICLOVIA', 'CIRCULAR', 
                              'CONTINUACAO', 'CONTORNO', 'CORREDOR', 'CRUZAMENTO', 'DESCIDA', 'DESVIO', 'EIXO', 'ELEVADO', 'ENTRADA', 
                              'ENTRADA PARTICULAR', 'ENTRONCAMENTO', 'ESCADA', 'ESCADAO', 'ESCADARIA', 'ESCADINHA', 'ESQUINA', 
                              'ESTACIONAMENTO', 'ESTRADA', 'ESTRADA ANTIGA', 'ESTRADA DE FERRO', 'ESTRADA DE LIGACAO', 
                              'ESTRADA DE SERVIDAO', 'ESTRADA ESTADUAL', 'ESTRADA INTERMUNICIPAL', 'ESTRADA MUNICIPAL', 
                              'ESTRADA NOVA', 'ESTRADA PARTICULAR', 'ESTRADA VELHA', 'ESTRADA VICINAL', 'EXTENSAO', 'FAIXA',
                              'FERROVIA', 'GALERIA', 'JARDINETE', 'LADEIRA', 'LARGO', 'LATERAL', 'MARGINAL', 'PARALELA', 
                              'PARTICULAR', 'PASSAGEM', 'PASSAGEM DE PEDESTRES', 'PASSARELA', 'PASSEIO', 'PRACA', 'PROJECAO',
                              'PROJETADA', 'PROLONGAMENTO', 'RAMAL', 'RAMPA', 'RETORNO', 'RODO ANEL', 'RODOVIA', 'ROTATORIA', 
                              'ROTULA', 'RUA', 'RUA DE LIGACAO', 'RUA DE PEDESTRE', 'RUA PARTICULAR', 'RUA PRINCIPAL', 
                              'RUA PROJETADA', 'RUELA', 'SAIDA', 'SERVIDAO', 'SERVIDAO DE PASSAGEM', 'SUBIDA', 'TRANSVERSAL', 
                              'TRAVESSA', 'TRAVESSAO', 'TRAVESSA PARTICULAR', 'TRAVESSIA', 'TRECHO', 'TRILHA', 'TRILHO', 
                              'TRILHOS', 'TRINCHEIRA', 'TUNEL', 'VIA', 'VIA COLETORA', 'VIA DE ACESSO', 'VIA DE PEDESTRE', 
                              'VIA DE PEDESTRES', 'VIADUTO', 'VIA EXPRESSA', 'VIA MARGINAL', 'VICINAL', 'VIELA', 'VOLTA'
                           ]
  tipo_logradouro_place  = [
                              'ACAMPAMENTO', 'ACUDE', 'ADRO', 'AEROPORTO', 'AFLUENTE', 'AGLOMERADO', 'AGROVILA', 'ALAGADO', 
                              'ALDEIA', 'ALEIA', 'ALTO', 'AREA', 'AREAL', 'AREA VERDE', 'ARRAIAL', 'ARROIO', 'ASSENTAMENTO', 
                              'ATERRO', 'AUTODROMO', 'BAIA', 'BAIRRO', 'BAIXA', 'BAIXADA', 'BAIXADAO', 'BAIXAO', 'BAIXO', 
                              'BALNEARIO', 'BARRA', 'BARRAGEM', 'BARRANCA', 'BARRANCO', 'BARREIRO', 'BARRO', 'BOCAINA', 
                              'BOQUEIRAO', 'BOSQUE', 'BREJO', 'BURACO', 'CABECEIRA', 'CACHOEIRA', 'CACHOEIRINHA', 'CAIS', 
                              'CAMPO', 'CANAL', 'CAPAO', 'CAPOEIRA', 'CENTRAL', 'CENTRO', 'CERCA', 'CERRADO', 'CERRO', 'CHACARA',
                              'CHAPADA', 'CHAPADAO', 'CHARCO', 'COHAB', 'COLINA', 'COLONIA', 'COMUNIDADE', 'CONDOMINIO', 
                              'CONDOMINIO RESIDENCIAL', 'CONJUNTO', 'CONJUNTO HABITACIONAL', 'CONJUNTO RESIDENCIAL', 'CORREGO', 
                              'COSTA', 'COXILHA', 'DIQUE', 'DISTRITO', 'DIVISA', 'DIVISAO', 'DIVISOR', 'EDIFICIO', 'ENCOSTA', 
                              'ENGENHO', 'ENSEADA', 'ENTREPOSTO', 'ESPIGAO', 'ESPLANADA', 'ESTACAO', 'ESTADIO', 'ESTANCIA', 
                              'FAVELA', 'FAZENDA', 'FEIRA', 'FINAL', 'FONTE', 'FORTALEZA', 'FORTE', 'FREGUESIA', 'FUNDOS', 'FURO',
                              'GAMELEIRA', 'GARIMPO', 'GLEBA', 'GRANJA', 'GROTA', 'HABITACIONAL', 'HARAS', 'HIPODROMO', 'HORTO',
                              'IGARAPE', 'ILHA', 'INVASAO', 'JARDIM', 'LADO', 'LAGO', 'LAGOA', 'LAGOINHA', 'LAMEIRA', 'LEITO',
                              'LIGACAO', 'LIMEIRA', 'LIMITE', 'LIMITES', 'LINHA', 'LOTE', 'LOTEAMENTO', 'LUGAREJO', 'MALOCA', 
                              'MANANCIAL', 'MANGUE', 'MARGEM', 'MARGENS', 'MARINA', 'MATA', 'MATO', 'MODULO', 'MONTE', 'MORRO', 
                              'MURO', 'NUCLEO', 'NUCLEO RURAL', 'OCA', 'OLEODUTO', 'OLHO', 'OLHOS', 'ORLA', 'OUTROS', 'PACO', 
                              'PALAFITA', 'PANTANO', 'PARADA', 'PARADOURO', 'PARQUE', 'PARQUE MUNICIPAL', 'PARQUE RESIDENCIAL', 
                              'PASSO', 'PASTO', 'PATIO', 'PAVILHAO', 'PEDRA', 'PEDRAS', 'PEDREIRA', 'PENHASCO', 'PERIMETRAL', 
                              'PERIMETRO', 'PLANALTO', 'PLATAFORMA', 'PONTA', 'PONTE', 'PONTO', 'PORTO', 'POSTO', 'POVOADO', 
                              'PRAIA', 'PROJETO', 'PROPRIEDADE', 'QUARTEIRAO', 'QUILOMBO', 'QUILOMETRO', 'QUINTA', 'QUINTAS', 
                              'RANCHO', 'RECANTO', 'REGIAO', 'REPRESA', 'RESIDENCIAL', 'RETA', 'RETIRO', 'RIACHAO', 'RIACHO', 
                              'RIBANCEIRA', 'RIBEIRAO', 'RINCAO', 'RIO', 'ROCHA', 'ROCHEDO', 'SACO', 'SANGA', 'SEDE', 'SERINGAL', 
                              'SERRA', 'SERTAO', 'SETA', 'SETOR', 'SITIO', 'SOPE', 'TAPERA', 'TERMINAL', 'TERRA', 'TERRENO', 
                              'TERRENOS', 'TREVO', 'UNIDADE', 'USINA', 'VALA', 'VALAO', 'VALE', 'VARGEM', 'VARIANTE', 'VARZEA',
                              'VEREDA', 'VERTENTE', 'VILA', 'VILAREJO', 'ZONA',
                              # Quadras
                              'BLOCO', 'EDF', 'FOLHA', 'QUADRA', 'SUPERQUADRA'
                           ]

  if thoroughfare_type == 'addr:street':
    if nom_tipo_seglogr in tipo_logradouro_street:
      return True
    else:
      return False

  if thoroughfare_type == 'addr:place':
    if nom_tipo_seglogr in tipo_logradouro_place:
      return True
    else:
      return False
$$;






--+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+--




-- Format text according to dictionary

DROP FUNCTION IF EXISTS public.format_text(TEXT, TEXT, TEXT, INTEGER);
CREATE OR REPLACE FUNCTION public.format_text(
    input_text TEXT,
    field_name TEXT,
    dictionary_table_name TEXT DEFAULT 'dictionary.replace_from_to',
    geocode INTEGER DEFAULT NULL
)
RETURNS TEXT
LANGUAGE plpgsql
AS $$
DECLARE
    formatted_text TEXT := input_text;
    word TEXT;
    words TEXT[];
    new_words TEXT[];
    replacement TEXT;
    replaced_words TEXT[] := ARRAY[]::TEXT[];
    full_value_replacement TEXT;
    schema_name TEXT;
    table_name TEXT;
    sql TEXT;
    expr RECORD;
    replace_all_fields CONSTANT TEXT[] := ARRAY[
        'NOM_TIPO_SEGLOGR',
        'NOM_TITULO_SEGLOGR',
        'NOM_COMP_ELEM1',
        'NOM_COMP_ELEM2',
        'NOM_COMP_ELEM3',
        'NOM_COMP_ELEM4',
        'NOM_COMP_ELEM5'
    ];
BEGIN
    -- If null
    IF formatted_text IS NULL THEN
        RETURN NULL;
    END IF;
    
    -- If a number
    IF formatted_text ~ '^\d+$' THEN
        RETURN formatted_text;
    END IF;

    -- Normalize spaces
    formatted_text := regexp_replace(formatted_text, '\s+', ' ', 'g');
    formatted_text := trim(formatted_text);

    -- Split schema and table
    schema_name := split_part(dictionary_table_name, '.', 1);
    table_name := split_part(dictionary_table_name, '.', 2);

    -- Full-field replacement
    IF field_name = ANY (replace_all_fields) THEN
        IF geocode IS NULL THEN
            sql := format(
             'SELECT replace_to FROM %I.%I WHERE restrict_to_area IS NULL AND replace_from = $1 AND field_name = $2 LIMIT 1',
             schema_name, table_name
            );
        ELSE
            sql := format(
                '
                SELECT replace_to
                FROM %I.%I
                WHERE replace_from = $1
                  AND field_name = $2
                  AND (
                    restrict_to_area IS NULL OR
                    EXISTS (
                      SELECT 1
                      FROM unnest(restrict_to_area) AS area
                      WHERE %L LIKE area::text || ''%%''
                    )
                  )
                ORDER BY
                  CASE
                    WHEN EXISTS (
                      SELECT 1
                      FROM unnest(restrict_to_area) AS area
                      WHERE %L LIKE area::text || ''%%''
                    ) THEN 0
                    ELSE 1
                  END
                LIMIT 1;
                ',
                schema_name, table_name, geocode::text, geocode::text
            );
        END IF;
    
        EXECUTE sql INTO full_value_replacement USING formatted_text, field_name;
    
        IF full_value_replacement IS NOT NULL THEN
            RETURN full_value_replacement;
        ELSE
            RETURN initcap(formatted_text);
        END IF;
    END IF;

    -- Expression replacements (multi-word)
    IF geocode IS NULL THEN
        FOR expr IN
            EXECUTE format(
                'SELECT replace_from, replace_to
                 FROM %I.%I
                 WHERE word_or_expression = %L
                   AND field_name = %L
                   AND restrict_to_area IS NULL
                 ORDER BY length(replace_from) DESC',
                schema_name, table_name, 'expression', field_name
            )
        LOOP
            formatted_text := regexp_replace(
                formatted_text,
                '\m' || regexp_replace(expr.replace_from, '\s+', '\\s+', 'g') || '\M',
                expr.replace_to,
                'gi'
            );
        END LOOP;
    ELSE
        FOR expr IN
            EXECUTE format(
                'SELECT replace_from, replace_to
                 FROM %I.%I
                 WHERE word_or_expression = %L
                   AND field_name = %L
                   AND (
                       restrict_to_area IS NULL OR
                       EXISTS (
                           SELECT 1
                           FROM unnest(restrict_to_area) AS area
                           WHERE %L LIKE area::text || ''%%''
                       )
                   )
                 ORDER BY length(replace_from) DESC',
                schema_name, table_name, 'expression', field_name, geocode::text
            )
        LOOP
            formatted_text := regexp_replace(
                formatted_text,
                '\m' || regexp_replace(expr.replace_from, '\s+', '\\s+', 'g') || '\M',
                expr.replace_to,
                'gi'
            );
        END LOOP;
    END IF;

    -- Word-by-word replacement
    words := string_to_array(formatted_text, ' ');
    new_words := ARRAY[]::TEXT[];
    
    FOREACH word IN ARRAY words LOOP
        IF geocode IS NULL THEN
            sql := format(
                'SELECT replace_to
                 FROM %I.%I
                 WHERE replace_from = $1
                   AND field_name = $2
                   AND initcap(replace_from) <> replace_to
                   AND restrict_to_area IS NULL
                 LIMIT 1',
                schema_name, table_name
            );
        ELSE
            sql := format(
                'SELECT replace_to
                 FROM %I.%I
                 WHERE replace_from = $1
                   AND field_name = $2
                   AND initcap(replace_from) <> replace_to
                   AND (
                       restrict_to_area IS NULL OR
                       EXISTS (
                           SELECT 1
                           FROM unnest(restrict_to_area) AS area
                           WHERE %L LIKE area::text || ''%%''
                       )
                   )
                 ORDER BY
                   CASE
                     WHEN EXISTS (
                         SELECT 1
                         FROM unnest(restrict_to_area) AS area
                         WHERE %L LIKE area::text || ''%%''
                     ) THEN 0
                     ELSE 1
                   END
                 LIMIT 1',
                schema_name, table_name, geocode::text, geocode::text
            );
        END IF;
    
        EXECUTE sql INTO replacement USING word, field_name;
    
        IF replacement IS NOT NULL THEN
            new_words := new_words || replacement;
            replaced_words := replaced_words || replacement;
        ELSE
            new_words := new_words || word;
        END IF;
    END LOOP;
    
    formatted_text := array_to_string(new_words, ' ');

    -- Capitalize remaining words
    words := string_to_array(formatted_text, ' ');
    new_words := ARRAY[]::TEXT[];

    FOREACH word IN ARRAY words LOOP
        -- Skip already replaced
        IF word = ANY (replaced_words) THEN
            new_words := new_words || word;
            CONTINUE;
        END IF;

        -- Words with digits → UPPER
        IF word ~ '\d' THEN
            word := UPPER(word);

        -- Roman numerals → UPPER
        ELSIF word ~* '^(?=[MDCLXVI])M{0,4}(CM|CD|D?C{0,3})(XC|XL|L?X{0,3})(IX|IV|V?I{0,3})$' THEN
            word := UPPER(word);

        -- Else → Capitalize
        ELSE
            word := INITCAP(LOWER(word));
        END IF;

        new_words := new_words || word;
    END LOOP;

    formatted_text := array_to_string(new_words, ' ');

    -- Normalize spaces (Again!)
    formatted_text := regexp_replace(formatted_text, '\s+', ' ', 'g');
    formatted_text := trim(formatted_text);
    
    RETURN formatted_text;
END;
$$;

/* TESTS

SELECT public.format_text('EDF', 'NOM_TIPO_SEGLOGR', 'dictionary.replace_from_to', NULL);
SELECT public.format_text('BARRACAO', 'NOM_COMP_ELEM1', 'dictionary.replace_from_to', NULL);
SELECT public.format_text('PQEAT', 'NOM_SEGLOGR', 'dictionary.replace_from_to', NULL);
SELECT public.format_text('AOS', 'NOM_SEGLOGR', 'dictionary.replace_from_to', NULL);
SELECT public.format_text('CORACAO', 'NOM_SEGLOGR', 'dictionary.replace_from_to', NULL);
SELECT public.format_text('BR 287', 'NOM_SEGLOGR', 'dictionary.replace_from_to', NULL);
SELECT public.format_text('BR 287 ATE A AVENIDA 3 DE MARCO BR-101 AOS EDF PQEAT', 'NOM_SEGLOGR', 'dictionary.replace_from_to', NULL);
SELECT public.format_text('EDF', 'NOM_TIPO_SEGLOGR', 'dictionary.replace_from_to', 5300108);
SELECT public.format_text('BARRACAO', 'NOM_COMP_ELEM1', 'dictionary.replace_from_to', 5300108);
SELECT public.format_text('PQEAT', 'NOM_SEGLOGR', 'dictionary.replace_from_to', 5300108);
SELECT public.format_text('AOS', 'NOM_SEGLOGR', 'dictionary.replace_from_to', 5300108);
SELECT public.format_text('CORACAO', 'NOM_SEGLOGR', 'dictionary.replace_from_to', 5300108);
SELECT public.format_text('BR 287', 'NOM_SEGLOGR', 'dictionary.replace_from_to', 5300108);
SELECT public.format_text('BR 287 ATE A AVENIDA 3 DE MARCO BR-101 AOS EDF PQEAT', 'NOM_SEGLOGR', 'dictionary.replace_from_to', 5300108);

*/




--+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+--



-- Extract complements (Address line 2)


DROP FUNCTION IF EXISTS public.extract_comp(TEXT, TEXT);
CREATE OR REPLACE FUNCTION public.extract_comp(target TEXT, complemento TEXT)
RETURNS TEXT AS $$
DECLARE
    comps TEXT[] := ARRAY[
        'Ala','Alameda Interna','Andar','Anexo','Apartamento','Armazém','Avenida Interna','Banca','Barraca',
        'Barracão','Bloco','Box','Cabine','Cais','Casa','Chácara','Chalé','Cobertura','Cômodo','Condomínio',
        'Conjunto','Dependência','Depósito','Edifício','Entrada','Estância','Fazenda','Frente','Folha','Fundos',
        'Galeria','Garagem','Gleba','Granja','Grupo','Guichê','Habitação','Hangar','Lado','Laje','Loja',
        'Lote','Mansão','Módulo','Número','Outros','Palafita','Pavilhão','Pavimento','Peça','Porão','Porta',
        'Portão','Portaria','Prédio','Quadra','Quarto','Quilômetro','Quinta','Quitinete','Residencial',
        'Rua Interna','Sala','Salão','Sede','Sítio','Sobrado','Sobreloja','Subsolo','Suíte', 'Superquadra', 'Térreo',
        'Torre','Travessa Interna','Unidade','Vila'
    ];
    words TEXT[];
    i INT;
    result_parts TEXT[];
    current_part TEXT := '';
    capturing BOOLEAN := FALSE;
    comp_lc TEXT := LOWER(target);
    word_lc TEXT;
BEGIN
    IF complemento IS NULL THEN
        RETURN NULL;
    END IF;

    words := regexp_split_to_array(complemento, '\s+');

    FOR i IN 1..array_length(words, 1) LOOP
        word_lc := INITCAP(words[i]);

        IF capturing THEN
            -- Stop if a new complement name is found
            IF word_lc = ANY(comps) THEN
                result_parts := result_parts || current_part;
                current_part := '';
                capturing := FALSE;
                -- If the current word is also a match, restart capture
                IF LOWER(word_lc) = comp_lc THEN
                    current_part := word_lc;
                    capturing := TRUE;
                END IF;
            ELSE
                current_part := current_part || ' ' || word_lc;
            END IF;

        ELSIF LOWER(word_lc) = comp_lc THEN
            -- Start capturing
            current_part := word_lc;
            capturing := TRUE;
        END IF;
    END LOOP;

    -- Append the last match if still capturing
    IF capturing AND current_part <> '' THEN
        result_parts := result_parts || current_part;
    END IF;

    RETURN array_to_string(result_parts, ';');
END;
$$ LANGUAGE plpgsql;


-- Extract complements (Address line 2) :: Massive extraction with JSONb


DROP FUNCTION IF EXISTS public.extract_all_comps;
CREATE OR REPLACE FUNCTION public.extract_all_comps(complemento TEXT)
RETURNS JSONB AS $$
DECLARE
    comps TEXT[] := ARRAY[
        'Ala','Alameda Interna','Andar','Anexo','Apartamento','Armazém','Avenida Interna','Banca','Barraca',
        'Barracão','Bloco','Box','Cabine','Cais','Casa','Chácara','Chalé','Cobertura','Cômodo','Condomínio',
        'Conjunto','Dependência','Depósito','Edifício','Entrada','Estância','Fazenda','Frente','Folha','Fundos',
        'Galeria','Garagem','Gleba','Granja','Grupo','Guichê','Habitação','Hangar','Lado','Laje','Loja',
        'Lote','Mansão','Módulo','Número','Outros','Palafita','Pavilhão','Pavimento','Peça','Porão','Porta',
        'Portão','Portaria','Prédio','Quadra','Quarto','Quilômetro','Quinta','Quitinete','Residencial',
        'Rua Interna','Sala','Salão','Sede','Sítio','Sobrado','Sobreloja','Subsolo','Suíte','Superquadra','Térreo',
        'Torre','Travessa Interna','Unidade','Vila'
    ];

    comps_lc TEXT[] := ARRAY(
        SELECT LOWER(x) FROM unnest(comps) x
    );

    words TEXT[];
    result JSONB := '{}'::JSONB;

    current_key TEXT := NULL;
    current_val TEXT := '';

    i INT;
    word TEXT;
    word_clean TEXT;
BEGIN
    IF complemento IS NULL THEN
        RETURN NULL;
    END IF;

    words := regexp_split_to_array(complemento, '\s+');

    FOR i IN 1..array_length(words, 1) LOOP
        word := words[i];

        -- normalize ONLY for comparison
        word_clean := LOWER(regexp_replace(word, '[^a-zA-ZÀ-ÿ]', '', 'g'));

        IF word_clean = ANY(comps_lc) THEN

            -- close previous capture
            IF current_key IS NOT NULL THEN
                result := result || jsonb_build_object(current_key, trim(current_val));
            END IF;

            -- recover original-cased key
            current_key := comps[array_position(comps_lc, word_clean)];

            -- start value with ORIGINAL word (no INITCAP!)
            current_val := word;

        ELSIF current_key IS NOT NULL THEN
            -- append original word preserving casing
            current_val := current_val || ' ' || word;
        END IF;
    END LOOP;

    -- finalize last capture
    IF current_key IS NOT NULL THEN
        result := result || jsonb_build_object(current_key, trim(current_val));
    END IF;

    RETURN result;
END;
$$ LANGUAGE plpgsql IMMUTABLE;


--+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+--



-- Format multiple values into intervals style





DROP FUNCTION IF EXISTS public.format_into_intervals(TEXT[]);
CREATE OR REPLACE FUNCTION public.format_into_intervals(input_array TEXT[])
RETURNS TEXT
LANGUAGE plpython3u
AS $$
import re

def normalize_and_split(val):
    val = val.strip().upper()

    # Split on spaces and sanitize each part
    parts = re.findall(r'\d+[A-Z]?|[A-Z]', val)  # Match numbers, optionally with suffix

    normalized_parts = []
    for part in parts:
        m = re.match(r'^0*(\d+)([A-Z]?)$', part)
        if m:
            normalized_parts.append(f"{int(m.group(1))}{m.group(2)}")
    return normalized_parts

def natural_key(val):
    m = re.match(r'^(\d+)([A-Z]?)$', val)
    if m:
        return (int(m.group(1)), m.group(2))
    return (float('inf'), val)

def is_consecutive(prev, curr):
    prev_key = natural_key(prev)
    curr_key = natural_key(curr)

    if prev_key[1] == '' and curr_key[1] == '':
        return curr_key[0] == prev_key[0] + 1
    elif prev_key[0] == curr_key[0]:
        if len(prev_key[1]) == 1 and len(curr_key[1]) == 1:
            return ord(curr_key[1]) == ord(prev_key[1]) + 1
    return False

def build_ranges(sorted_vals):
    if not sorted_vals:
        return None
    ranges = []
    start = sorted_vals[0]
    prev = start

    for current in sorted_vals[1:]:
        if is_consecutive(prev, current):
            prev = current
        else:
            ranges.append(f"{start}-{prev}" if start != prev else start)
            start = current
            prev = current

    ranges.append(f"{start}-{prev}" if start != prev else start)
    return ';'.join(ranges)

# Main
if input_array is None:
    return None

# Normalize and flatten
flat = []
for val in input_array:
    if val:
        flat.extend(normalize_and_split(val))

# Remove duplicates and sort
normalized = sorted(set(flat), key=natural_key)

if not normalized:
    return None

return build_ranges(normalized)
$$;



-- TESTS
/*
SELECT format_into_intervals(ARRAY['1', '2', '04', '006', '006C','A', 'C', 'B', 'D', 'F', 'G', 'H', '2', '3', '5', '6A', '6B', '1A', '00007', '10']);
SELECT format_into_intervals(ARRAY['10 11', '12', '13 15 7C 14', '15', '16', '16 B', '4', '5', '6', '6B', '7', '8', '9']);
SELECT format_into_intervals(ARRAY['Apartamento 1','Sala 2','Kitnet 2C','Apartamento 3','Apartamento 4','Apartamento 5','Apartamento 6','Apartamento 7']);
*/





--+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+--



-- Functions that build a select to unite tables with different fields



CREATE OR REPLACE FUNCTION build_union_all_sql(tables text[])
RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
    col RECORD;
    tbl text;
    select_list text;
    sql_parts text[] := '{}';
    final_sql text;
BEGIN
    -- Collect all distinct columns with a stable order
    CREATE TEMP TABLE tmp_columns AS
    SELECT DISTINCT
        column_name,
        data_type,
        udt_name
    FROM information_schema.columns
    WHERE (table_schema || '.' || table_name) = ANY (tables)
    ORDER BY column_name;

    -- Build SELECT for each table
    FOREACH tbl IN ARRAY tables LOOP
        select_list := '';

        FOR col IN
            SELECT * FROM tmp_columns
        LOOP
            IF EXISTS (
                SELECT 1
                FROM information_schema.columns c
                WHERE (c.table_schema || '.' || c.table_name) = tbl
                  AND c.column_name = col.column_name
            ) THEN
                select_list := select_list
                    || format('%I, ', col.column_name);
            ELSE
                select_list := select_list
                    || format(
                        'NULL::%s AS %I, ',
                        col.udt_name,
                        col.column_name
                    );
            END IF;
        END LOOP;

        -- Remove trailing comma
        select_list := left(select_list, length(select_list) - 2);

        sql_parts := array_append(
            sql_parts,
            format('SELECT %s FROM %s', select_list, tbl)
        );
    END LOOP;

    final_sql := array_to_string(sql_parts, E'\nUNION ALL\n');

    DROP TABLE tmp_columns;

    RETURN final_sql;
END;
$$;






--+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+--





