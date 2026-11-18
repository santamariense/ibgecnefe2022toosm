/*

This code was developed to be used on a tool where the users selected a word from a set of word that was the corrected version of a word from CNEFE.
Consider this code just as an auxiliary tool to correct words in the dictionary.

*/


DROP FUNCTION IF EXISTS dictionary.suggest_missing_replacements(
    integer, integer, numeric, text, bigint, bigint
);

CREATE OR REPLACE FUNCTION dictionary.suggest_missing_replacements(
    number_of_rows INT DEFAULT 10,
    replace_from_word_length INT DEFAULT NULL,
    min_similarity NUMERIC DEFAULT 0.5,
    field_name_param TEXT DEFAULT NULL,
    min_occurrences_missing BIGINT DEFAULT NULL,
    min_occurrences_source BIGINT DEFAULT NULL
)
RETURNS TABLE (
    replace_from_var TEXT,
    suggested_replace_to TEXT[],   -- array of top suggestions
    score NUMERIC[],               -- array of similarity scores
    occurrences_on_cnefe_var BIGINT,
    sample_var TEXT
) AS $$
DECLARE
    src RECORD;
    candidate RECORD;
    arr TEXT[];
    sc NUMERIC[];
    plural_candidate TEXT;
    remaining TEXT;
    remaining_match TEXT;
    init_cap_candidate TEXT;
    new_word text;
    w text;
BEGIN
    -- Loop through missing words, most frequent first
    FOR src IN
        SELECT replace_from, occurrences_on_cnefe, sample
        FROM dictionary.replace_from_to
        WHERE replace_to IS NULL
          AND (replace_from_word_length IS NULL OR length(replace_from) = replace_from_word_length)
          AND (field_name_param IS NULL OR field_name = field_name_param)
          AND (min_occurrences_missing IS NULL OR occurrences_on_cnefe >= min_occurrences_missing)
          AND replace_from ~ '^[[:alpha:]]+$'
          AND length(replace_from) > 3
        ORDER BY occurrences_on_cnefe DESC
        LIMIT number_of_rows
    LOOP
        arr := ARRAY[]::TEXT[];
        sc := ARRAY[]::NUMERIC[];

        -- Get up to 5 candidate matches
        FOR candidate IN
            SELECT DISTINCT replace_to,
                            similarity(unaccent(upper(src.replace_from)),
                            unaccent(upper(replace_to))) AS sim_score--, occurrences_on_cnefe
            FROM dictionary.replace_from_to
            WHERE replace_to IS NOT NULL
              AND "source" = 'santamariense'
              AND replace_from !~ '\d' -- ignore value if it contains numbers
              AND (field_name_param IS NULL OR field_name = field_name_param)
              AND (min_occurrences_source IS NULL OR occurrences_on_cnefe >= min_occurrences_source)
            ORDER BY sim_score DESC
            LIMIT 5
        LOOP
            -- Only include candidates above threshold
            IF candidate.sim_score >= min_similarity THEN
                arr := arr || candidate.replace_to;
                sc := sc || candidate.sim_score;

                -- Check plural: add if similarity = 1.0 with the missing word
                plural_candidate := candidate.replace_to || 's';
                IF similarity(unaccent(upper(src.replace_from)), unaccent(upper(plural_candidate))) = 1.0
                   AND NOT plural_candidate = ANY(arr)
                THEN
                    arr := arr || plural_candidate;
                    sc := sc || 1.0;
                END IF;

                -- Two-step split: check if remaining part of the word is a dictionary word
                IF upper(src.replace_from) LIKE upper(candidate.replace_to) || '%' THEN
                    remaining := substring(src.replace_from from length(candidate.replace_to)+1);
                    IF remaining <> '' THEN
                        SELECT replace_to
                        INTO remaining_match
                        FROM dictionary.replace_from_to
                        WHERE replace_to IS NOT NULL
                          AND upper(replace_to) = upper(remaining)
                        LIMIT 1;

                        IF remaining_match IS NOT NULL AND NOT (candidate.replace_to || ' ' || remaining_match) = ANY(arr) THEN
                            arr := arr || (candidate.replace_to || ' ' || remaining_match);
                            sc := sc || 1.0;
                        END IF;
                    END IF;
                END IF;

            END IF;
        END LOOP;

        -- Abbreviation expansion: pick top 4 most frequent words starting with src.replace_from
        FOR new_word IN
            SELECT replace_to
            FROM "dictionary".replace_from_to
            WHERE source = 'santamariense'
              AND replace_to IS NOT NULL
              AND replace_to !~ '\d'
              AND unaccent(upper(replace_to)) LIKE unaccent(upper(src.replace_from)) || '%'
            ORDER BY occurrences_on_cnefe DESC
            LIMIT 4
        LOOP
            IF NOT new_word = ANY(arr) THEN
                arr := arr || new_word;
                sc := sc || 1.0;
            END IF;
        END LOOP;

        -- Add capitalized version of the original word if not already in array
        --IF length(src.replace_from) <= 4 AND array_length(arr, 1) > 0 THEN
            arr := arr || src.replace_from;
            sc := sc || 1.0;
        --END IF;

        -- Accent suffix ão
        IF src.replace_from LIKE '%AO' THEN
            arr := arr || initcap(regexp_replace(src.replace_from, 'AO$', 'ão'));
            sc := sc || 1.0;
        END IF;

        -- Accent suffix ção
        IF src.replace_from LIKE '%CAO' THEN
            arr := arr || initcap(regexp_replace(src.replace_from, 'CAO$', 'ção'));
            sc := sc || 1.0;
        END IF;
        
        -- Add initcap version of the original word if not already in array
        init_cap_candidate := initcap(lower(src.replace_from));
        IF NOT init_cap_candidate = ANY(arr) AND array_length(arr, 1) > 0 THEN
            arr := arr || init_cap_candidate;
            sc := sc || 1.0;
        END IF;

        -- Include gender and plural variations of the word : BEGIN
           FOREACH w IN ARRAY arr LOOP
               -- Check endings and generate variations
               IF w ~ 'o$' THEN
                   FOREACH new_word IN ARRAY ARRAY[replace(w,'o','a'), replace(w,'o','os'), replace(w,'o','as')] LOOP
                       -- Only add if it exists in dictionary
                       IF EXISTS (
                           SELECT 1
                           FROM "dictionary".replace_from_to
                           WHERE source = 'santamariense'
                             AND replace_to = new_word
                       ) THEN
                           arr := arr || new_word;
                       END IF;
                   END LOOP;
                   
               ELSIF w ~ 'a$' THEN
                   FOREACH new_word IN ARRAY ARRAY[replace(w,'a','o'), replace(w,'a','os'), replace(w,'a','as')] LOOP
                       IF EXISTS (
                           SELECT 1
                           FROM "dictionary".replace_from_to
                           WHERE source = 'santamariense'
                             AND replace_to = new_word
                       ) THEN
                           arr := arr || new_word;
                       END IF;
                   END LOOP;
                   
               ELSIF w ~ 'os$' THEN
                   FOREACH new_word IN ARRAY ARRAY[replace(w,'os','o'), replace(w,'os','a'), replace(w,'os','as')] LOOP
                       IF EXISTS (
                           SELECT 1
                           FROM "dictionary".replace_from_to
                           WHERE source = 'santamariense'
                             AND replace_to = new_word
                       ) THEN
                           arr := arr || new_word;
                       END IF;
                   END LOOP;
                   
               ELSIF w ~ 'as$' THEN
                   FOREACH new_word IN ARRAY ARRAY[replace(w,'as','o'), replace(w,'as','a'), replace(w,'as','os')] LOOP
                       IF EXISTS (
                           SELECT 1
                           FROM "dictionary".replace_from_to
                           WHERE source = 'santamariense'
                             AND replace_to = new_word
                       ) THEN
                           arr := arr || new_word;
                       END IF;
                   END LOOP;
               END IF;
           END LOOP;
        -- Include gender and plural variations of the word : END

        -- Remove duplicates and words with numbers
        arr := (
            SELECT array_agg(DISTINCT val ORDER BY val)
            FROM unnest(arr) AS val
            WHERE val !~ '\d'   -- exclude values with numbers
        );

        sc := (
            SELECT array_agg(1.0)  -- reset all scores to 1.0 for cleaned values
            FROM unnest(arr)
        );

        -- Only return if we found any good matches
        IF array_length(arr, 1) > 0 THEN
            replace_from_var := src.replace_from;
            suggested_replace_to := arr;
            score := sc;
            occurrences_on_cnefe_var := src.occurrences_on_cnefe;
            sample_var := src.sample;
            RETURN NEXT;
        END IF;
    END LOOP;
END;
$$ LANGUAGE plpgsql;






-- Create a table of words and its possible correction
DROP TABLE IF EXISTS dictionary.set_of_words_to_correct;
CREATE TABLE dictionary.set_of_words_to_correct AS
SELECT 
    smr.*, 
    CAST(NULL AS text) AS user_name,
    CAST(NULL AS text) AS user_selection,
    CAST(NULL AS text) AS user_public_domain_license,
    CAST(0 AS integer) AS attempt_counter,
    CAST(NULL AS text[]) AS skipped_by_user,
    CAST(FALSE AS boolean) AS locked_by_user
FROM dictionary.suggest_missing_replacements(
    1000,       -- number_of_rows
    NULL,      -- replace_from_word_length
    0.3,       -- min_similarity
    'DSC_ESTABELECIMENTO', -- field_name
    NULL,      -- min_occurrences_missing
    5          -- min_occurrences_source
) AS smr
ORDER BY replace_from_var;



-- Fetch generated table
SELECT * FROM dictionary.set_of_words_to_correct ORDER BY replace_from_var;

/*
Code to export dictionary.set_of_words_to_correct

pg_dump -h localhost -U postgres -d ibge_censo2022_addr_coord -t dictionary.set_of_words_to_correct --inserts --column-inserts > set_of_words_to_correct_inserts.sql


*/


/* -- Dictionary tests
SELECT replace_to FROM "dictionary".replace_from_to 
WHERE source = 'santamariense'
AND replace_to = 'Cabeleireira';


*/

/* -- Obtain information about the table

SELECT 
    column_name,
    data_type,
    is_nullable,
    character_maximum_length,
    column_default
FROM information_schema.columns
WHERE table_schema = 'dictionary'
  AND table_name   = 'set_of_words_to_correct'
ORDER BY ordinal_position;

*/







----------------------------------------------------------------------------------------------------------------------------------
-- Manual fetching of words that are missing their correct format, and suggested their possible values --
----------------------------------------------------------------------------------------------------------------------------------

    -- List words by their occurrences | Query here to compose query below
    SELECT replace_from, occurrences_on_cnefe
    FROM "dictionary".replace_from_to
    WHERE replace_to IS NOT NULL
      AND field_name = 'DSC_ESTABELECIMENTO'
      AND length(replace_from) > 3
      --AND occurrences_on_cnefe < 16 - CONTINUAR EM 14
    ORDER BY occurrences_on_cnefe DESC, replace_from ASC
    LIMIT 1000;





PARTICULAR,EDUCACIONAL,GINASIO,ESTOFADOS,COLONIA,BICICLETA,COMUNITARIA,NORTE,LAGOA,OVINOS,SEGUROS,SAPATARIA,SORTE,ENERGIA,PRACA,MEDICA,MINAS,CLUB,MILITAR,CABELEREIRA,LANTERNAGEM,PSICOLOGIA,TRES,ASSESSORIA,MIGUEL,ANEXO,SOLAR,SORVETES,TABACARIA,COMUNICACAO,ANIMAL,FLORES,VIVA,EVANGELHO,MANOEL,ESTILO,HORTIFRUTI,ALEGRE,MUNDIAL,MATERIAS,CRAS,FACCAO,PEIXE,REIS,LOPES,UNHAS,DIAS,PRESBITERIANA,POCO,AVENIDA,ESMALTERIA,JUNIOR,BOVINA,BANHO,LOCACAO,RAIMUNDO,TECIDOS,MARCOS,COLCHOES,FAMILIAR,BOMBONIERE,MISSAO,REFORCO,SENHOR,MISSIONARIA,CEREAIS,COMBUSTIVEL,PORTO,CONSERTOS,DELICIAS,CONSELHO,LAVAGEM,CRIATORIO,BOLOS,ESTOQUE,SHOPPING,INTERNET,SOARES,PAULA,APOIO,CRIA,PEDRA,LUCAS,BARBOSA,CABELOS,MAGAZINE,SOUSA,COCHEIRA,REFORMA,MULHER,ARENA,OVELHAS,CANTINA,LEITEIRA,OVELHA,EDIFICIO,MOTORES,MOTEL,MADEIREIRA,DESIGN,MANIA,BAIA,DIVERSOS,FRUTARIA,CERAMICA,DIGITAL,GRACA,REVENDA,CAMARA,SERVICE,SUCATA,PRIME,CLARA,VIEIRA,TRANSPORTE,BRANCA,COCO,MARANATA,VICENTE,IDEAL,MASTER,APOSTOLICA,DELEGACIA,BATERIAS,ANDRADE,FORTE,HAMBURGUERIA,BEAUTY,BEAUTY,DECORACOES,ESPORTE,DELIVERY,COSTUREIRA,CONCEICAO,PESCA,SONHO,DAGUA,CONDOMINIO,PENSAO,PRODUTOR,NACIONAL,LUIS,REFEITORIO,TURISMO,AGUAS,PISCINA,USINA,BRANCO,PUBLICO,TRATAMENTO,GUARDA,MERCADORIAS,TRABALHADORES,PROJETO,MADEIRAS,LANCHERIA,LADO,CAVALOS,IRMAO,DENTARIO,JOIAS,CAMINHOES,OTICAS,DOCERIA,HORTALICAS,PRAIA,PASTEL,INDUSTRIAL,LOJAO,TRABALHO,FERNANDES,TAXI,LIDER,BABY,CHICO,FABRICACAO,JEANS,DIESEL,ELETRICOS,BAHIA,BICHO,BRADESCO,TESTEMUNHAS,INTIMA,UMBANDA,ONIBUS,VACA,PEQUENO,JOGOS,RETIFICA,ENGENHO,MOURA,DISK,ATACADAO,ATACADAO,ATACADO,NUNES,PAVILHAO,MENDES,XEROX,ALUMINIO,CRIS,PETENCOSTAL,PAGUE,GERALDO,ASSOCIADOS,BARRA,VENDINHA,SERRALHARIA,CRIANCA,PLACAS,PEDICURE,HORA,TUTELAR,HELENA,NOSSO,TOSA,BARZINHO,BEIRA,MARQUES,FIEL,RAMOS,CERTO,PADRE,CAMPOS,NATURAIS,TORNEARIA,JOGO,MADUREIRA,PAROQUIA,CALHAS,LAVAJATO,ROSE,RESIDENCIAL,BONITA,QUEIJO,FREITAS,PROF,EMPRESARIAL,RURAIS,PODER,LOCADORA,DELICIA,MAQUINA,PAES,ABANDONADO,ANDRE,LUCIA,DECORACAO,CAMINHAO,CAMINHO,PARK,COMIDA,NETO,SOCORRO,MOREIRA,VISAO,ANTENA,CONCERTO,GARRAGEM,MANGUEIRA,PUBLICA,TREINAMENTO,CONTRUCAO,JOAQUIM,MARCELO,INTERNACIONAL,MELO,MALHARIA,TULHA,FRIOS,TATTOO,ASSIS,CARDOSO,TEREZINHA,MACHADO,CANAA,NUCLEO,SUINO,ADVOGACIA,BUFFET,BUFFET,ELETRODOMESTICOS,MARMITARIA,FIRMA,FEDERAL,PLANTAS,STOP,BUTECO,BUTECO,AREIA,PAULISTA,PALMA,BODE,EXPRESS,CORPO,RELOJOARIA,ATENDIMENTO,DIVINO,BICICLETAS,CAVALO,FUNDO,SEMPRE,BOLO,AUTOMOTIVOS,BIBLIOTECA,CHAPEACAO,CORACAO,VOVO,TENDA,ACUCAR,MUSICA,AUTOPECAS,BALDIO,ESTAR,FERRAGEM,OPCAO,TECNOLOGIA,CABELEIREIROS,DEPILACAO,VACAS,FERNANDO,STAR,TELECOM,PRIMAVERA,BEBIDA,TROPICAL,SEMENTES,PIMENTA,BENTO,LINDA,CASTRO,SOCIEDADE,COOPERATIVA,PORTAO,SOLDA,FABRICO,SORVETE,CULTURAL,ALVORADA,VIVEIRO,BENEDITO,TECH,ROBERTO,MINEIRO,AVICULTURA,TERREIRO,CONDICIONADO,BOLSAS,ESCOLINHA,AUTOS,GELO,ADMINISTRACAO,JURIDICA,UNISSEX,BRINQUEDOS,BORGES,CURSO,ESQUADRIAS,ELETRICO,IDENTIFICADO,GABRIEL,ADVOGADO,ENCONTRO,CICERO,MEDICINA,VIVO,POVO,REGIONAL,LOCAL,PETSHOP,LINGERIE,BATATA,FENIX,ENTRADA,OLEO,FELIZ,GONCALVES,MULTI,PRETO,TOCA,PEDRAS,GOURMET,ESPORTIVA,SUSHI,USINAGEM,PINHEIRO,ESPECIALIZADA,CARVAO,FONTE,PARADA,VAREJAO,BAIRRO,BETEL,TEMPERO,RENASCER,HORAS,TATOO,DESOCUPADO,PETISCARIA,COMPRA,DANIEL,HARAS,UNIFORMES,REFERENCIA,BURGER,BURGER,CLINICAS,VETERINARIO,OUTLET,BENCAO,CIMENTO,HORIZONTE,TELEFONIA,BRITO,DOMINGOS,LUIZA,BARROS,LOGISTICA,MORENA,PORTAS,MIRANDA,CORTES,ALEMAO,BETO,TRATORES,METAL,RAFAEL,MINERAL,DANCA,CRISTAL,BARBEIRO,DENTARIA,OLARIA,GLORIA,CIDADE,TATUAGEM,FILHOS,ALFA,ESTADIO,MARCIA,DISTRIBUICAO,LIVRARIA,FORUM,CANTO,RAINHA,MORAES,SABORES,DIVINA,ARMAZEN,ARMAZEN,NATURAL,PINTURAS,CHAVES,FRENTE,BOMBA,SISTEMA,SMART,TRIGO,GRAU,CAPRINO,BLOCOS,FACULDADE,SOBRANCELHAS,COELHO,PORTAL,VEICULAR,GRACAS,GENEROS,CASAS,BALNEARIO,SANDRA,PARANA,REGISTRO,VILLA,TABACO,MONTEIRO,AUTOMOTIVAS,AUTOMOTIVAS,FEIRA,CURAL,QUERO,AMBIENTAL,ESGOTO,FOTO,DAVI,GRILL,TEMPO,LOTERIAS,MEIO,CAFEICULTURA,MOTOR,RENOVADA,RODAS,BLACK,RICARDO,BELO,BARBARA,LOTERIA,NAILS,VAREJO,VESTUARIO,CURSOS,TEIXEIRA,ESTAMPARIA,MARY,NASCIMENTO,IMPERIAL,IPIRANGA,CALDO,CHIC,MARIO,VENDE,HIDRAULICA,CRED,SERGIO,BRASA,ECONOMICA,MATA,NOIVAS









--DROP TABLE IF EXISTS dictionary.set_of_words_to_correct_new_*20250921;
--CREATE TABLE dictionary.set_of_words_to_correct_new_*20250921 AS











SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Atendimento','Teleatendimento','Atendimento ao','Entretenimento','Aterramento','Empreendimento','de Atendimento','Abastecimento','Sedimento','Avivamento',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Atendimento')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Banheiro','Banheiro do','Banheiro da','Banheiro e','e Banheiro','Galinheiro', 'do Banheiro',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Banheiro')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Morador','Moradores','Moraes','Moreira','Decorador','Sem Morador','Moradores do','Moradores da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Morador')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Aviário','Agroaviário','e Aviário','Aviário e','Rodoviário','Ferroviário',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Aviário')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Perfumaria','e Perfumaria','Perfumaria e','Perfumada','Perfumadas','Perfume','Peixaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Perfumaria')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Templo','do Templo','Templo de','Tempão','Tempeiro','Temporário','Temporários','Tempo','Tempos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Templo')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Jeová','de Jeová','Testemunhas de Jeová','Jeová Salão',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Jeová')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Burguer','Burguers','Hamburguer','Hamburgueres','Burgueria','Hamburgueria','de Usados','Burguesa','Burguezinha','de Hamburguer','Hamburguer de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Burguer')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Usado','Usados','Usada','Usadas','Novos e Usados','de Usados',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Usado')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Design','Designer','Design de','Designer de','Design e','e Design',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Design')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Retiro','Retiro dos','Retiro das','Retiro da','Retiro dos','Retiro de','Bom Retiro',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Retiro')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fitness',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fitness')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Secador','Secador de','Secadores','Secadoras','Seção',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Secador')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Oração','de Oração','Orações','Oração de','Oração da','Oração do','Decoração',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Oração')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Transportador','Transportadores','Transportadora','Transporte','Transportes','Transporte de','de Transporte','de Transportadora','da Transportadora',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Transportador')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Segurança','Seguranças','de Segurança','Segurança em','Seguradora','Seguros','Segurança do','Seguradoria','Seguradores',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Segurança')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Bicicletaria','Bicicletas','Bicicleta','Bicicleteiro','Bicicletário','Bicicletaria de','Bicicletaria da','Bicicletariado','Bicicletaria das','Bicicletaria dos','Oficina de Bicicleta','Bicicletinha','e Bicicleta','Bicicleta e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Bicicletaria')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Solução','Soluções','Solução em','Solutions','Soluction',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Solução')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Multimarca','Multimarcas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Multimarca')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Espetinho','Espetinho de','Espetinho da','Espetinho do','Espetinhos','do Espetinho','dos Espetinho',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Espetinho')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Esporte','Esportes','de Esportes','de Esporte','Esportivo','Esportiva','Poliesportivo','Sports','Esporte Clube','Exportador','Exportadora',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Esporte')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Despachante','Despachante e','e Despachante','Despachadoria','Despachantes','Despachante Detran',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Despachante')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Tapeçaria','Mercearia','Tabacaria','Tapiocaria','e Tapeçaria','Tapeçaria e','Tapiocarias',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Tapeçaria')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Planejado','Planejada','Planejados','Planejadas','Planejadores','Planejáveis','Planejador','Planejados e','e Planejados','Planejamento',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Planejad')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Contábil','Assessoria Contábil','Escritório Contábil','Contábeis','Contabilidade','e Contábil','Contábil e','Contabilidade e Advocacia',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Contábil')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Quitanda','Quitandas','Quitandeiro','Quitandeiros','Quitandeira','Quitandeiras','Quitandinha','Quitandinhas','Quitanda do','Quitanda da','e Quitanda','Quitanda e','Quitinete','Quitinetes','Quimbanda',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Quitanda')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fundamental','Fundamentais','Fundamento','Fundamentos','Ensino Fundamental','Fundamental e','e Fundamental','EEE Fundamental','Fundão','FUNDAE',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fundamental')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Masculina','Masculino','Masculinas','Masculinos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Masculin')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Feminina','Feminino','Femininas','Femininos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Feminin')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Boteco','de Boteco','Botecos','Botelho','Boticário','Botequim','Boteco da','Boteco do',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Boteco')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Doutor','Doutores','Doutora','Doutores','Doutorzão','Doutorzinho','Produtor','Produtora',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Doutor')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Médico','Médicos','Médica','Médicas','Medicina','Mediúnico','Mediúnica','Mediúnicos','Mediúnicas','Medicamento','Medicamentos','Médica e','e Médica','Medicinal','Médicos e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Médico')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Jardim','do Jardim','Jardinagem','Jardim dos','Jardim das','e Banana','do Jardim',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Jardim')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Banana','Bananas','Bananal','Bananais','de Bananas','e Banana','Banana e','Bananazinha','Bananeiras','Bananicultura','Bananalzinho',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Banana')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Agrícola','Agrícolas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Agrícola')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Peixaria','Peixaria e','e Peixaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Peixaria')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Artesanato','Artesanatos','Artesanal','Artesanais','Artesã','Artesãs','Artesão','Artesãos','de Artesanato','Artesanato de','Artefatos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Artesanato')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cartório','Cartorial','Carros','Cartório de','Cartório da','Cartório do','Laboratório','Cartorário','Cartorários','Cartorária','Cartorárias',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cartório')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Alojamento','Alojamentos','do Alojamento','Alojamento de','Alinhamento','Alimentos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Alojamento')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Paraíso','Paraíso para','Paraíso das','Paraíso dos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Paraíso')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Artigo','Artigos','Artigos de','Artigos para','de Artigos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Artigo')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Visual',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Visual')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cacau','Cacau e','e Cacau','de Cacau','Cachaça',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cacau')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Utilidade','Utilidades','de Utilidades','Utilidades para','Utilidades e','e Utilidades','Especialidade','Unidade',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Utilidade')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Lavanderia','da Lavanderia','Lavanderia e','e Lavanderia','Lavanderia do','Lavanderia da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Lavanderia')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Pastelaria','Pizzaria','Pastelaria e','e Pastelaria','Pastelaria do','Pastelaria da','Pastel','Pastéis',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Pastelaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Tinta','Tintas','das Tintas','Tinturaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Tinta')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Primeiro','Segundo','Terceiro','Quarto','Quinto','Sexto','Sétimo','Oitavo','Nono','Primeira','Segunda','Terceira','Quarta','Quinta','Sexta','Sétima','Oitava','Nona','Segundinha','Terceirinha','Secundário','Secundária','Terceirizado',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND (
               similarity(unaccent(upper('Primeir')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Segund')), rft.replace_from)  > 0.45 OR
               similarity(unaccent(upper('Terceir')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Quart')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Quint')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Sext')), rft.replace_from)    > 0.45 OR
               similarity(unaccent(upper('Sétim')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Oitav')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Nono')), rft.replace_from)    > 0.45 
             )
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Janeiro','Fevereiro','Março','Abril','Maio','Junho','Julho','Agosto','Setembro','Outubro','Novembro','Dezembro','Marco','Júlio','Júlia','Agostino','Agostinho','Setembrino',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND (
               similarity(unaccent(upper('Janei')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Fever')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Março')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Abril')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Maio')), rft.replace_from)  > 0.45 OR
               similarity(unaccent(upper('Junho')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Julho')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Agost')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Setem')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Outub')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Novem')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Dezem')), rft.replace_from) > 0.45
             )
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Um' ,'Dois','Três','Quatro','Cinco','Seis','Sete','Oito','Nove','e Um' ,'e Dois','e Três','e Quatro','e Cinco','e Seis','e Sete','e Oito','e Nove',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND (
               similarity(unaccent(upper('Um')), rft.replace_from)     > 0.45 OR
               similarity(unaccent(upper('Dois')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Três')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Quatro')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Cinco')), rft.replace_from)  > 0.45 OR
               similarity(unaccent(upper('Seis')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Sete')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Oito')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Nove')), rft.replace_from)   > 0.45
             )
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Onze','Doze','Treze','Quatorze','Quinze','Dezesseis','Dezessete','Dezoito','Dezenove',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND (
               similarity(unaccent(upper('Onze')), rft.replace_from)      > 0.45 OR
               similarity(unaccent(upper('Doze')), rft.replace_from)      > 0.45 OR
               similarity(unaccent(upper('Treze')), rft.replace_from)     > 0.45 OR
               similarity(unaccent(upper('Quatorze')), rft.replace_from)  > 0.45 OR
               similarity(unaccent(upper('Quinze')), rft.replace_from)    > 0.45 OR
               similarity(unaccent(upper('Dezesseis')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Dezessete')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Dezoito')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Dezenove')), rft.replace_from)  > 0.45
             )
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Dez','Vinte','Trinta','Quarenta','Cinquenta','Sessenta','Setenta','Oitenta','Noventa','Vinte e','Trinta e','Quarenta e','Cinquenta e','Sessenta e','Setenta e','Oitenta e','Noventa e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND (
               similarity(unaccent(upper('Dez')), rft.replace_from)       > 0.45 OR
               similarity(unaccent(upper('Vinte')), rft.replace_from)     > 0.45 OR
               similarity(unaccent(upper('Trinta')), rft.replace_from)    > 0.45 OR
               similarity(unaccent(upper('Quarenta')), rft.replace_from)  > 0.45 OR
               similarity(unaccent(upper('Cinquenta')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Sessenta')), rft.replace_from)  > 0.45 OR
               similarity(unaccent(upper('Setenta')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Oitenta')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Noventa')), rft.replace_from)   > 0.45
             )
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cento','Duzentos','Trezentos','Quatrocentos','Quinhentos','Seiscentos','Setecentos','Oitocentos','Novecentos','Cento e','Duzentos e','Trezentos e','Quatrocentos e','Quinhentos e','Seiscentos e','Setecentos e','Oitocentos e','Novecentos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND (
               similarity(unaccent(upper('Cento')), rft.replace_from)        > 0.45 OR
               similarity(unaccent(upper('Duzentos')), rft.replace_from)     > 0.45 OR
               similarity(unaccent(upper('Trezentos')), rft.replace_from)    > 0.45 OR
               similarity(unaccent(upper('Quatrocentos')), rft.replace_from) > 0.45 OR
               similarity(unaccent(upper('Quinhentos')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Seiscentos')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Setecentos')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Oitocentos')), rft.replace_from)   > 0.45 OR
               similarity(unaccent(upper('Novecentos')), rft.replace_from)   > 0.45
             )
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Pilates','de Pilates','Pilar','Fisiopilates',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Pilates')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cozinha','da Cozinha','Cozinhando','Cozinheiro','Cozinheira','Cozinha de','de Cozinha',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cozinha')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Ferreira','Ferraria','Parreiral','Parreira','Pereira','Freire','Ferreiro','Ferreiros','Ferragem','Fruteira','Madeireira','Ferramentas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Ferreira')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Manutenção','e Manutenção','Manutenção e','Manutenção de','em Manutenção','Manutenções','Manutenção da','Manutenção do','Eletromanutenção',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Manutenção')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Forno','e Forno','Forno e','e Fornos','Fornos e','Fornos de','Formosa',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Forno')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estábulo','e Estábulo','Estábulo e','Estrebaria','Estância','Estabelecimento',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estábulo')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Frigorífico','e Frigorífico','Frigorífico e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Frigorífico')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Consultoria','Consultorias','Consultório','Construtora','Consultórios','e Consultório','Consultório e','Consultoria de','Consultores','Consultor',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Consultoria')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Consultoria','Consultorias','Consultório','Construtora','Consultórios','e Consultório','Consultório e','Consultoria de','Consultores','Consultor',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Consultoria')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Armarinho','Armarinho e','e Armarinho','Armarinho de','Marinho',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Armarinho')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Marmoraria','Marmitaria','Mármores','Marmoraria e','e Marmoraria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Marmoraria')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'d''Água','d''Aguiar',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Dagua')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Caixa','Caixaria','Caixa d''Água','Caixa Aqui','Caixão','Caixas de','de Caixas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Caixa')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Caprino','e Caprino','Caprino e','de Caprinos','Caprinocultor','Caprinocultura','Capricho','Caprinos e Ovinos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Caprino')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Popular','Populares','Super Popular','Hiper Popular','Preço Popular',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Popular')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Grupo','do Grupo','Grupo de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Grupo')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Sacolão','do Sacolão','Sacolão das','Sacolão dos','Sacolãozinho','Sacomé','Sacoleiras','Sacoleiro','e Sacolão','Sacolão e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Sacolão')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Chaveiro','Chacreiro','Chaveiraria','Chaveiro e','e Chaveiro',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Chaveiro')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Carne','Carnes','de Carne','Casa de Carne','Carneção','Carneança','Carneiro','Carneiros',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Carne')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cômodo','Cômodo de','Cômodos','Cosmos','Comodato','Campo de Futebol',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cômodo')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Futebol','de Futebol','Futsal','Futuro','Campo de Futebol',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Futebol')), rft.replace_from) > 0.3
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Galinheiro','Galinheiro e','e Galinheiro','Galinha e','e Galinha',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Galinheiro')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Galinheiro','Galinheiro e','e Galinheiro','Galinha e','e Galinha',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Galinheiro')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Grão','de Grãos','Grãos','Grade','Graduação','Gravação','Gratidão','Grão de','Grãos de','Grãos e','e Grãos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Grão')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Pneu','de Pneu','Pneus','de Pneus','Pneumatic','Pneumatico','Pneumaticos','Pneus de Motos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Pneu')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Frango','Frangos','de Frango','de Frangos','Frangos e','e Frangos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Frango')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Rápido','Rapidez','Rapidinho','Rapidinha','Rapido e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Rápido')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Antigo','Antiga','Antigão',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Antigo')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Comunitário','Comunitária','Comunidade','Centro Comunitário','Salão Comunitário',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Comunitári')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Prédio','Prédio','Predial','do Prédio',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Prédio')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Amigo','Amigos','dos Amigos','Amigos de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Amigo')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estação','Estação de','da Estação','Estação de Água','Prestação','Exportação','Subestação',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estação')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estação','Estação de','da Estação','Estação de Água','Prestação','Exportação','Subestação',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estação')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Gasolina','de Gasolina','Posto de Gasolina','Gasolina e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Gasolina')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Prefeitura','Prefeitura de','da Prefeitura','Prefeitura Municipal','Prefeito','Perfeito','Subprefeitura','Cafeicultura','Prefeitinho','Empreiteira',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Prefeitura')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Ensino','de Ensino','Ensino de','Multiensino','Ensinamento','Ensino Técnico','Ensino Infantil','Ensino Fundamental',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Ensino')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Salgado','Salgados','Salgadeiro','Salgadeira','Salgadinho','Salgadinha','de Salgados','dos Salgados','e Salgados','Salgados e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Salgado')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Instituto','Instituto de','Instituto do','Institucional','Instituição',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Instituto')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Vidraçaria','Vidraçaria do','Vidraças',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Vidraçaria')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Refrigeração','Refrigerar','e Refrigeração','Refrigeração e','Refrigerantes','Auto Refrigeração','de Refrigeração','Refrigeração de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Refrigeração')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Presente','Presentes','de Presentes','Presentão','Representante','Representantes','e Presentes','Presentes e','Presidente',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Presente')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Alimento','Alimentos','de Alimentos','Alimentação','Alimentício','Alimentícios','Alinhamento','Alimentares','Alimentos para','de Alimentos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Alimento')), rft.replace_from) > 0.40
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Leiteiro','Leitaria','Leiteira','Gado Leiteiro','Leite',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Leiteiro')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Empório','Empório do','Empório da','Empório dos','Empório das',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Empório')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Esperança','Vila Esperança','Herança','Boa Esperança',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Esperança')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Adega','e Adega','Adega e','Adega de','Adega da','Adega dos','Adega das',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Adega')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Creche','e Creche','Creche e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Creche')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Gráfica','e Gráfica','Gráfica e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Gráfica')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Identificação','sem Identificação','Identificação 1','Identificação 2','Identificação 3','Identificado','Identificada','Identificando','Identificar',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Identificação')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cemitério','Cemiteriozinho','Cemitério de','Cemitério do','Cemitério da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cemitério')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Técnico','Técnica','Técnico de','Técnica de','Técnica do','Técnica da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Técnic')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Odontologia','de Odontologia','Odontológico','Odontológica','Odontólogo','Odontóloga','Odontológicos','Odontológicas','Odontologia e','e Odontologia','Odontologico e','e Odontologico','Odontologica e','e Odontologica','Odontoradiologia','Centro Odontológico',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Odontológic')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Infantil','e Infantil','Infantil e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Infantil')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Máquina','Máquinas','Maquinário','Máquinas e','e Máquinas','Máquina de','Máquinas de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Máquina')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Brechó','e Brechó','Brechó e','Brechó da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Brechó')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Ferro','de Ferro','Ferroviário','Ferro de','Ferro e','e Ferro',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Ferro')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Central','Central de','Central do','Central da','Central dos','Central das',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Central')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Granja','Granja de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Granja')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Papelaria','Papelaria e','e Papelaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Papelaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Atelier','Atelier de','Atelier do','Atelier da','Atelier dos','Atelier das',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Atelie')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Serviço','Serviços','de Serviço','Serviço de','Serviços de','e Serviços','Serviços e','Services','Serviço do','Serviço da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Serviço')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Hotel','Hoteleiro','Hotelaria','Hotelzinho','Hotel e','e Hotel','Hotel do','Hotel da','Motel','Hostel',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Hotel')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fumo','Fumo e','e Fumo',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fumo')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Santo','Santos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Santo')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Barraca','Barracão','Barraca de','Barracão de','Barracões','Barracas','Barraca do','Barraca da','Borracharia','Barracão do','Barracão da','Barraco','Barraco de','Barraco da','Barraco do','Barraco das','Barraco dos','Barracão e','e Barracão',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Barraca')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Contabilidade','Contabilizar','Contábil','Contábeis','Comunidade','Portabilidade','Sustentabilidade','Contabilidade e Advocacia',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Contabilidade')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Senhora','Senhor','Senhorinha','Senhorita','Nossa Senhora','Senhora das','Senhora de','Senhora do','Senhor Jesus',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Senhora')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Moda','Modas','da Moda',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Moda')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Galinha','de Galinha','e Galinha','Galinha e','Galinheiro','Galinhas','Galinhazinha','Galinhas e','e Galinhas','Galináceos','de Galinhas','Criação de Galinhas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Galinha')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Empresa','Empresa de','Empréstimos','Empresários','Empresariais','Empregado','Impressos','Emprestado','Empresarial','da Empresa',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Empresa')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Açaí','Açaí e','e Açaí','Açaí da','Açaí do','Açaí na','Açaí no',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Açaí')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Jato','Jatobá','Jatobazinho','Lava a Jato','Jatobazim',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Jato')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Jato','Jatobá','Jatobazinho','Lava a Jato','Jatobazim',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Jato')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Nossa','Nossa Senhora','Nosso','Nossa Senhora de','Nossa Senhora da','Nossa Senhora do',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Nossa')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Academia','da Academia','Lado da Academia','Academia de','Acadêmicos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Academia')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Motocicleta','Motocicletas','de Motocicletas','Motocicletas e','e Motocicletas','Bicicleta','Bicicletas','Motorcycles','Motociclistas','Motociclista','Motociclístico',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Motocicleta')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Moto','Moto','de Moto','de Motos','e Motos','Motos e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Moto')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Sala','Salão','Sala de','Sala em','Salas','Sala de Aula','Sala A','Sala B','Sala C',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Sala')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Milho','de Milho','Cultura de Milho','e Milho','Milho e','Milionário',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Milho')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Armazém','Armazém de','Armazém do','Armazém da','Armazém dos','Armazém das','Armazenamento','Armazéns','Armazenagem','Armarinho','Bar e Armazém','Armazenar','Armazenado','Carmem',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Armazém')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Café','de Café','Cafezinho','Cafezim','Café e','e Café','Cafezal','Cafezalzinho',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cafezinho')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Café','de Café','Cafezinho','Cafezim','Café e','e Café','Cafezal','Cafezalzinho',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Café')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Venda','Venda de','Vende','Vende-se','Vendas e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Venda')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Studio','Estúdio','Studio de','Studio e','Studio Pet','Studios',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Studio')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estacionamento','Estabelecimento','e Estacionamento','Estacionário','Estacionamento e','Acionamento','Estacionados','Estacionamento de Veículos','Estacionamento do','Estacionamento da','Estacionamento dos','Estacionamento das','em Funcionamento',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estacionamento')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Peças','Peças','e Peças','de Peças','Peças e','Peças de','Peçanhas','Peças para','Auto Peças','Peças do',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Peças')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Peças','Peças','e Peças','de Peças','Peças e','Peças de','Peçanhas','Peças para','Auto Peças','Peças do',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Peças')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Serraria','Serralheria','e Serraria','e Serralheria','Serraria e','Serralheria e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Serralheria')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Serraria','Serralheria','e Serraria','e Serralheria','Serraria e','Serralheria e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Serraria')), rft.replace_from) > 0.45
     )
     
UNION ALL


-- NOTE: THE folloing PART IS ALREADY UNDER VERIFICATION before 2025 09 21


SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Conserto','Conserto de','Consertar','Consertos','Conserta-se','Concerto',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Conserto')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Ginásio','Ginásio de','do Ginásio','Ginásio da','Ginásio do','Ginasião','Ginástica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Ginásio')), rft.replace_from) > 0.45
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Teatro','Anfiteatro','Teatro de','Teatro da','Teatro do','Trator','Tratores',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Teatro')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Decoração','de Decoração','Decoração de','Decorador','Decoradora','Decorações','de Criação','de Confecção','Decoração e','e Decoração','Decoração de Festas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Decoração')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Churrasco','Churrasqueira','Churrasqueiras','Churros','Churrascaria','Churrasquinho','Churrascaria e','e Churrascaria','Churrascos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Churrasco')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Madeireira','Madeira','Madureira','Madeiramento','Madeira sem','Madeireira e','e Madeireira','Madeiras e','e Madeiras','Meladeira',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Madeireira')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Catequese','Catequético','Catequéticos','Catequética','Catequéticas','Catequismo',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Catequese')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cantinho','Cantinho de','Cantinho da','Cantinho do','Cantinho das','Cantinho dos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cantinho')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Universal','Universitário','Universitária','Universalismo','Universo','Universalista','Universalistas','da Universal','Universidade','Universitário','Universitária',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Univers')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Tapioca','Tapiocaria','de Tapioca','Tapioca Tabernáculo','Tapiocarias','Tapiocaria e','e Tapiocaria','Tapiocas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Tapioca')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Tabernáculo','Tabernáculo da','Igreja Tabernáculo','Pentecostal Tabernáculo','Tabernáculo Evangélico',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Tabernáculo')), rft.replace_from) > 0.3
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Esquadria','Esquadrias','Esquadros','Esquadrias e','e Esquadrias',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Esquadria')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Dedetizadora','Dedetizador','Dessalinizadora','Dedetizadora e','e Dedetizadora','Dedetizar','Dedetiza',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Dedetizadora')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Escolinha','Escolinha de','da Escolinha',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Escolinha')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Dentista','Dentário','Dentária','Adventista',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Dentário')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Dentista','Dentário','Dentária','Adventista',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Dentista')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Costura','Costureira','Costureiras','e Costureira','Costureira e','Costuras em',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Costura')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Abandonado','Abandonada','Abandonado da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Abandonado')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Ferragem','Ferragens','Ferragem e','e Ferragem','Ferragens e','e Ferragens','Ferragens',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Ferragem')), rft.replace_from) > 0.45
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Ferramenta','Ferramentas','de Ferramentas','Ferramentas e','e Ferramentas','Ferramentista','Ferragem','Ferragens','Ferramentaria','Ferramentário',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Ferramenta')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Atacado','Atacadão','Atacado e','Atacado de','Atacado dos','Atacado das','Atacadão de','Atacadão dos','Atacadão das','Atacadinho','Atracadouro','Macroatacado','Atacadista','Atacadistas','Atacarejo','Atacarejista',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Atacadista')), rft.replace_from) > 0.35
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Atacado','Atacadão','Atacado e','Atacado de','Atacado dos','Atacado das','Atacadão de','Atacadão dos','Atacadão das','Atacadinho','Atracadouro','Macroatacado','Atacadista','Atacadistas','Atacarejo','Atacarejista',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Atacado')), rft.replace_from) > 0.35
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Acessório','Acessórios','Acessórios de','e Acessórios','Acessórios e','Acessórios em','de Acessório','Accessories','Assessoria','Acesso','Assessorial',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Assessório')), rft.replace_from) > 0.3
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Acessório','Acessórios','Acessórios de','e Acessórios','Acessórios e','Acessórios em','de Acessório','Accessories','Assessoria','Acesso',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Acessório')), rft.replace_from) > 0.3
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Lavoura','Lavouras','Lavoura de','e Lavoura','Lavoura e','Lavoureiro','Louvor','Louvores',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Lavoura')), rft.replace_from) > 0.3
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Construtor','Construtora','Construtores','Construtoras','Construction','Construção',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Construtor')), rft.replace_from) > 0.5
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Idenfificação','sem Idenfificação','Não Idenfificado','Identificado','Identificada','Notificação','Notificado','Notificada','Panificação',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Idenfificação')), rft.replace_from) > 0.35
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Império','Império das','Império dos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Império')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Secretaria','da Secretaria','Secretaria de','Secretaria da','Secretaria do','Secretária','Secretário','Secretárias','Secretários',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Secretaria')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Limpeza','de Limpeza','Limpeza de','Limpezas','Multilimpeza',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Limpeza')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fechado','Fechada','Fechados','Fechadas','Fachada','Fachadas','Fashion','Fechamento',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fechad')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Mandioca','Mandioca de','de Mandioca','e Mandioca','Mandioca e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Mandioca')), rft.replace_from) > 0.5
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Milho','Milho de','de Milho','Milho e','e Milho','Milharal',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Milho')), rft.replace_from) > 0.5
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Milho','Milho de','de Milho','Milharal',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Milho')), rft.replace_from) > 0.5
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Aluguel','Aluga-se','Aluga','Alugamos','Alugar','Alugava','Aluguéis','Alugado','Alugada',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Alug')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Tattoo','Tatuagem','Tatu','Tatuador','Tatuadora',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Tattoo')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Tatuagem','de Tatuagem',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Tatuagem')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Suíno','Suínos','Suínos de','de Suínos','Suinocultura','Suínos e','e Suínos','Suinocultor',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Suíno')), rft.replace_from) > 0.45
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Clube','Clube de','Clube da','Clube do','Clube das','Clube dos','do Clube',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Clube')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Umbanda','Umbandista','Umbandistas','de Umbanda','Umbandismo','Umbandistico','Quimbanda','Banda',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Umbanda')), rft.replace_from) > 0.3
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Candomblé','Candomblecista','de Candomblé',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Candomblé')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Poliesportivo','Poliesportiva','Esportivo','Esportiva','Esportivos','Esportivas','Poliesportivo de','Poliesportiva de','Sport',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Poliesportiv')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estabelecimento','Estabelecimentos','Estabelecimento de','do Estabelecimento','Estacionamento','Estabelecimento Comercial','Estabelecimento Agropecuário',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estabelecimento')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Criatório','Criatório de','Criatório de Gado',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Criatório')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Lavagem','Lavagem de','Lava','Lavagem de Carros','Lavanderia','Ecolavagem','de Lavagem',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Lavagem')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Lavação','Lavação de','Lava Carros','Lava','Lavação de Carros','Lavanderia','Salvação','Plantação',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Lavação')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Matadouro','do Matadouro','Matadouro de','Abatedouro','Tratadouro','Meladouro',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Matadouro')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Saúde','de Saúde','e Saúde','Saúde e','Posto de Saúde','Saúde da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Saúde')), rft.replace_from) > 0.4
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Santa','Santana',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Santa')), rft.replace_from) > 0.5
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Autopeça','Autopeças',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Autopeça')), rft.replace_from) > 0.5
     )

UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Beleza','de Beleza','Salão de Beleza','Belezer',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Beleza')), rft.replace_from) > 0.5
     )
         
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Galpão','Galpão de','e Galpão','Galpão e','Galpãozinho','Galpãozinhos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Galpão')), rft.replace_from) > 0.4
     )
         
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Garagem','Garagens',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Garagem')), rft.replace_from) > 0.4
     )
         
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Celular','Celulares','de Celulares','de Celular','Celulares e','e Celulares',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Celular')), rft.replace_from) > 0.4
     )
         
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Veículo','Veículos','de Veículos','Veicular','Veiculares',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Veículo')), rft.replace_from) > 0.4
     )
         
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Variedade','Variedades','de Variedades','Propriedade','Solidariedade',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Variedade')), rft.replace_from) > 0.4
     )
         
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Tabaco','Tabacaria','de Tabaco','e Tabacaria','Tabacaria e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Tabaco')), rft.replace_from) > 0.4
     )
         
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Sorvete','Sorvetes','Sorveteria','e Sorveteria','Sorveteria e','Sorveteiro','Sorveteria do','Sorveteria da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Sorvete')), rft.replace_from) > 0.4
     )
         
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Sobrancelha','Sobrancelhas','Designer de Sobrancelhas','de Sobrancelhas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Sobrancelha')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Sociedade','Soledade','Solidariedade','da Sociedade',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Sociedade')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Centro','Centro de','do Centro',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Centro')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Sindicato','Sindicato de','do Sindicato','Sindicato dos','Sindicato das','Sindicato do','Sindicato da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Sindicato')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Saneamento','Saneamento de','de Saneamento',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Saneamento')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Reciclagem','Reciclagens','de Reciclagem','Reciclagem de','Reciclados','Recicladas','Reciclável','Recicláveis',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Reciclagem')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Roupa','Roupas','de Roupas','Roupas de','Loja de Roupas','Confecção de Roupas','e Roupas','Roupas e','Rouparia',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Roupa')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Metalúrgica','Metalúrgico','Metalurgia','Metalúrgica','Metalurgicos','e Metalúrgica','Metalúrgica e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Metalúrgica')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Metalúrgica','Metalúrgico','Metalurgia','Metalúrgica','Metalurgicos','Representação Comercial','de Representação',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Metalúrgica')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Representante','Representação','Representações','Representações de','Representação Comercial','de Representação',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Representa')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Representante','Representação','Representações','Representações de','Representação Comercial','de Representação',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Representa')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Farinha','Farinha e','e Farinha','Farinha de','de Farinha','Casa de Farinha',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Farinha')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Barbearia','Barbearia e','e Barbearia','Barbearia do','da Barbearia',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Barbearia')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Quadrangular','Igreja Quadrangular','Quadrangular Templo',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Quadrangular')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Psiquiatria','Psiquiatra','Psiquiatria','Neuropsiquiatria','Psiquiátrica','Psiquiátricas','Psiquiátrico','Psiquiátricos','Pediatria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Psiquiatria')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Produtor','Produtora','Produtos','Produtores','Produtoras','Produtor de','Produtor do','Produtor da','Produto','Produtos','Produtos de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Produtor')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Pousada','Pousada de','Pousada do','Pousada da','Pousada e','e Pousada','da Pousada',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Pousada')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Pentecostal','Neopentecostal','Pentecostal do','Pentecostal da','Igreja Pentecostal','Pentecostal Templo','Pentecostal Casa','Deus Pentecostal','Pentecostal Jesus','Pentecostal Deus','Pentecostal Assembleia','Evangélica Pentecostal','Pentecostal Cristo','Pentecostal Tempo','Pentecostal Unida','Pentecostal Visão','Pentecostal Chama','Pentecostais',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Pentecostal')), rft.replace_from) > 0.3
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Pensionato','Pensionato de','Pensionato do','Pensionato da','Pensionista','Pensionistas','Pensional',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Pensionato')), rft.replace_from) > 0.3
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Pecuária','Pecuária de','Pecuarista','Agropecuária','Pecuária Leiteira','Pecuária de Corte','Pecuária de leite',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Pecuária')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Odontologia','de Odontologia','Odontológico','Odontológica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Odontologia')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Ministério','Ministério de','Ministério do','Ministério da','Ministerial','Ministeriais','Ministério Jesus','Deus Ministério',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Ministério')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Mercantil','Mercadinho','Mecânico','Mecânica','do Mercantil','Mini Mercantil',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Mercantil')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Mercantil','Mercadinho','Mecânico','Mecânica','do Mercantil','Mini Mercantil',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Mercantil')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Material','Materiais','Matéria','Material de','Materiais de','de Material','de Materiais','Materiais para','Ministerial',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Material')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Maçonaria','Marcenaria','Maçônico','Maçônica','Maçons','Massoterapia',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Maçonaria')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Maçonaria','Maçônico','Maçônica','Maçons','Massoterapia',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Massonaria')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Laboratório','Laboratórios','Laboratório de','Laboratorial','Laboratory','Laboratories',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Laboratório')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Lanternagem','Micro Lanternagem','Auto Lanternagem','Lanternagem e Pintura','Pintura e Lanternagem',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Lanternagem')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Plantio','Plantio de','Planta','Plantam','Plantação de','Plantação','Plantava',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Plantio')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Evangélico','Evangélicos','Evangélica','Evangélicas','Evangélica de','Evangelista','Evangélica Assembleia','Evangelização','Evangelho','Evangelística','Evangelísticas','Igreja Evangélica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Evangélic')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Informática','de Informática','Informatizado','Informatização','Informativo','Informativa','Informação','Micro Informática','Industrialização','da Informática',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Informática')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Indústria','Indústrias','Indústria de','Industrial','Industriais','Agroindústria','Agroindustrial','Industrial e','Industrialização','Micro Indústria','Industrializado','Industrializada','Indústria e','e Indústria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Indústria')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Imóvel','Imóveis','Automóvel','Automóveis','Imóvel Vago','Imóveis de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Imóvel')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Hospital','Hospitaleiro','Hospitaleiros','Hospitalar','Hospitalares','Hospital de','Hospital da','Hospital do','do Hospital',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Hospital')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Hortaliça','Hortaliças','de Hortaliças','Hortaliças e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Hortaliça')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Arquitetura','Arquiteturas','Arquitetos','Arquitetas','de Arquitetura','Arquitetura de','Arquitetura da','Arquitetura do','Arquiteto','Arquiteta','Arquitetura e','e Arquitetura',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Arquitetura')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Engenharia','Engenharias','de Engenharia','Engenharia de','Engenharia da','Engenharia do','Engenheiro','Engenheira','e Engenharia','Engenharia e','Engenho',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Engenharia')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Guardar','Guardaria','Guardava','de Guardar','Guardadores','Quadra','Quadra de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Guardar')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Gaiolaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Gaiolaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Francisco','São Francisco','Francisca','San Francisco','Francisco de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Francisco')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Hortifruti','Hortifrutigranjeiro','Hortifrutigranjeiros',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Hortifruti')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fruta','Frutas','das Frutas','Fruteira','da Fruta','Frutaria','e Fruteira','Fruteira e','Bar e Fruteira',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fruteira')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fruta','Frutas','das Frutas','Fruteira','da Fruta','Frutaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fruta')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fruta','Frutas','das Frutas','Fruteira','da Fruta','Frutaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fruta')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Floricultura','Floriculturas','Floricultura de','Floricultura da','Floricultura do','Floricultor',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Floricultura')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Financiamento','Financiamentos','Financeira','Financiamento de','Financiamento da','Financiamento do','Financiadora','Balanceamento','Financie',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Financiamento')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Mercearia','Merceariazinha','Mercado','Mercadinho','Mercadoria','Mercadorias','e Mercearia','Mercearia e','Marcenaria','Cervejaria','Bar e Mercearia','Mercearia sem',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Mercearia')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Mercadinho','Mercado','Mercearia','Mercadoria','Mercadorias','e Mercadinho','Mercadinho e','Supermercadinho',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Mercadinho')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Católica','Católico','Católica Santa','Católica São','Católica Nossa','Católica Apostólica','Apostólica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Católica')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Batista','Batista de','Igreja Batista',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Batista')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Pizzaria','Petiscaria','Peixaria','Pizzaria de','Pizzaria da','Pizzaria e','e Pizzaria','da Pizzaria','Pizzas Pizzaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Pitiçaria')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Pizzaria','Pizzaria de','Pizzaria da','Pizzaria e','e Pizzaria','da Pizzaria','Pizzas Pizzaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Pizzaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Restaurante','Restaurante de','Restaurante da','Restaurante e','e Restaurante','do Restaurante','Bar e Restaurante',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Restaurante')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Festa','Festas','de Festa','de Festas','Festa e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Festa')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Panificadora','Panificador','Panifício','Panificação','Panificadoras','Panificadora e','e Panificadora','Panificação e','e Panificação','da Panificadora','do Panifício','Benefício',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Panifício')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Padaria','e Padaria','Padaria e','Padaria do','Padaria da','Mini Padaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Padaria')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Bancária','Bancário','Banco',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Bancária')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Agência','Adjacência','Adjacências','Agenciador','Agenciamento','Agências','Agência da','Agência do',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Agência')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Lancheria','da Lancheria','Bar e Lancheria','Lancheria e','e Lancheria','Lancheria sem','Lancheria da','Lancheria do','Lanches','Lanchonete',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Lancheria')), rft.replace_from) > 0.35
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Lanchonete','da Lanchonete','Bar e Lanchonete','Lanchonete e','e Lanchonete','Lanchonete sem','Lanchonete da','Lanchonete do','Lanches','Lancheria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Lanchonete')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Educação','da Educação','Educação de','Educação Infantil','Educação Básica','Educado','Educada','Educandário','Educacional',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Educação')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Loja','Lojas','Loja de','da Loja','Sobreloja','Lojinha','Lojinha de','Loja de Roupas','Loja sem','Alojamento','Alojamentos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Loja')), rft.replace_from) > 0.3
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Oficina','de Oficina','Oficina de','da Oficina','Oficina da','Oficina do','Oficina das','Oficina dos','Oficina Mecânica','Oficina de Carro','Fundos Oficina',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Oficina')), rft.replace_from) > 0.4
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Empréstimo','de Empréstimo','Empréstimo de','Empréstimo',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Empréstimo')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fotografia','de Fotografia','Fotográfico','Fotográfica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fotografia')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fisioterapia','Fisioterapeuta','Fisioterapias','Microfisioterapia','Fisioterapia e','de Fisioterapia','e Fisioterapia','Fisioterapeutico','Fisioterapeutica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fisioterapia')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Capela','Capela Nossa','Capela de','Capela da','Capela do','da Capela','Capelário','Capelão',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Capela')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Igreja','Igreja Nossa','Igreja de','Igreja da','Igreja do','de Igreja','da Igreja','Igreja Adventista','Igreja Evangélica','Igrejinha','Igreja Testemunhas','Igreja Quadrangular','Igreja Templo','Igreja Missionária','Igreja Batista','Igreja Assembleia','Igreja Universal','Igreja Congregação','Fundos da Igreja','Igreja Ministério',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Igreja')), rft.replace_from) > 0.3
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Loteria','Loterias','Lotérica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Loteria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Abatedouro','Abatedouro de','Abatedoura',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Abatedouro')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Congregação','Congregação Cristã','da Congregação','Congregacional','Congregações','Deus Congregação',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Congregação')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Assembleia','Assembleia de','da Assembleia','Assembleia de Deus','Igreja Assembleia',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Assembleia')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Funerária','Funerária São','Funerária Nossa','Funerária Pax','da Funerária','Funilaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Funerária')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Funilaria','Funerária','Funilaria e','e Funilaria','Funilaria de','de Funilaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Funilaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estufa','Estufas','Estufa e','e Estufa','Estufa de','de Estufa',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estufa')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estrebaria','Estrebarias','Estrebaria e','e Estrebaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estrebaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Chácara','Chácara de','Chácara da','Chácara do','Chácara São','Chácara e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Chácara')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Sítio','Sítio de','Sítio da','Sítio do','Sítio São','Sítio e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Sítio')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fazenda','Fazenda de','Fazenda da','Fazenda do','Fazenda São',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fazenda')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estância',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estância')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Espírita','Espírito','Espiritista','Espírita de','Espiritual','Espiritualista','Espiritista',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Espírita')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Espaço','Espaço de','e Espaço','Espaço e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Espaço')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Esmalteria','Esmalteria e','e Esmalteria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Esmalteria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Equipamento','Equipamentos','Equipamentos de','e Equipamento','Equipamento e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Equipamento')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Embalagem','Embalagens','Embalagem de','Embalagens de','de Embalagem','de Embalagens',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Embalagem')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Eletrônica','Eletrônica de','Eletrônico','Eletrônicos','e Eletrônicos','Eletrônicos e','Elétrica','Elétrica de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Eletrônic')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estética','de Estética','Estética de','Estética e','e Estética','Auto Mecânica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estética')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Mecânica','Mecânica de','Mecânica e','e Mecânica','Auto Mecânica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Mecânica')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Municipal','Municipal de','Municipal da','Municipal do','Municipal das','Municipal dos','Municipal José','Municipal João','Municipal São',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Municipal')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Estadual','Estadual de','Estadual da','Estadual do','Estadual das','Estadual dos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Estadual')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Distribuidor','Distribuidora','Distribuidor de','Distribuidora de','Distribuição','Distribuidores','Distribuidoras',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Distribuidor')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Fábrica','de Fábrica','Fábrica de','Fabricação','Fábricas','Fábrico','Fábricos','Fabrica','Fabricam','Fabricava','Fabricavam',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Fábrica')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Deus','de Deus','em Deus',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Deus')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Desativado','Desativados','Desativada','Desativadas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Desativado')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Delivery',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Delivery')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Feijão','Feijão e','e Feijão','de Feijão','Feijãozal',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Feijão')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Curral','Curral de','Curral e','e Curral','Curral do','Curral dos','Curral da','Curral das','Curralinho',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Curral')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Comércio','Comércios','Comércio de','Comércio dos','Comércio em','Comercial',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Comércio')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cocheira','Cocheiras','Cocheira e','e Cocheira',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Coxeira')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Conveniência','Conveniências','Conveniência e','e Conveniência','Conveniências e','e Conveniências','Mini Conveniência',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Conveniência')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cosmético','Cosméticos','Cosméticos e','e Cosméticos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cosmético')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Corretor','Corretores','Corretor de','Corretora de','Corretora',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Corretor')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Construção','em Construção','de Construção','Construções','do Construtor','Construtor',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Construção')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Confeitaria','e Confeitaria','Confeitaria e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Confeitaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Comunicação','Comunicações','de Comunicação',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Comunicação')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Combustível','Combustíveis','de Combustível','de Combustíveis',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Combustível')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Costureira','Costureiras','e Costureira','Costureira e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Costureira')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Clínica','Clínica de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Clínica')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Chiqueiro','Chiqueiro e','e Chiqueiro','Chiqueirão','Chiqueirões',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Xiqueiro')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Chiqueiro','Chiqueiro e','e Chiqueiro','Chiqueirão','Chiqueirões',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Chiqueiro')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Chaveiro','Chaveiro e','e Chaveiro',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Chaveiro')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Veterinária','Veterinário','Veterinárias','Veterinários','Veterinária e','e Veterinária',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Veterinária')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Carvoaria','da Carvoaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Carvoaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Carpinteiro','Carpintaria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Carpinteiro')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Carpintaria','Carpintaria do','de Carpintaria','e Carpintaria','Carpinteiro','Carpintaria de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Carpintaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Carpintaria','Carpintaria do','de Carpintaria','e Carpintaria','Carpinteiro','Carpintaria de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Carpintaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Caminhão','Caminhões','de Caminhão','e Caminhão','Caminho','Caminhão de','de Caminhão',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Caminhão')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Caminhões','Caminhão','de Caminhões','e Caminhões','Caminho','Caminhões de','de Caminhões',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Caminhões')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Calçado','Calçados','de Calçados','dos Calçados','Calçando','Calçados e','e Calçados','Calçados com',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Calçado')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Calçado','Calçados','de Calçados','dos Calçados','Calçando','Calçados e','e Calçados','Calçados com',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Calçado')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cabeleireiro','Cabeleireira','Cabeleireiros','Cabeleireiras',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cabeleireiro')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Boutique','La Boutique','Le Boutique','Boutique de','Boutique da','Boutique dos','Boutique dos','Botequim','e Botequim',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Boutique')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Botequim','e Botequim','Boutique',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Botequim')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Bovino','de Bovinos','Bovinos de','Bovinos da','Bovinos do','Bovinos','Bovino e','e Bovinos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Bovino')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Agrimensura','e Agrimensura','Agrimensura e','Agrimensor',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Agrimensura')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Borracharia','Borracharia de','Borracharia da','Borracharia do','Borracharia e','e Borracharia',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Borracharia')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Bodega','Bodega de','Bodega e','e Bodega','Bodegas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Bodega')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Bebida','Bebidas','Bebidas e','e Bebidas','de Bebida','de Bebidas','Bebidas do','Bebidas da','Bebidas dos','Bebidas das','Bebidas LTDA',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Bebida')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Automotivo','Automotivos','Automotivs','Automotivas','Automático','Automática',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'AUTOMOTIVO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Automotivo')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Artefatos','Artefatos de','de Artefatos','Artefato de','de Artefatos',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ARTEFATOS') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Artefatos')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Assistência','Assistência de','de Assistência','Assistência em','Assistencial','Assistencialismo','e Assistência','Assistencialista','Assistência Social','Subsistência',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ASSISTENCIA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Assistência')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Assistência','Assistência de','de Assistência','Assistência em','Assistencial','Assistencialismo','e Assistência','Assistencialista','Assistência Social','Subsistência',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ASSISTENCIA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Assistência')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Animais','de Animais','Animais de','Animal','de Animal','Animais e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ANIMAIS') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Animais')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Alcoólico','Alcoólica','Alcoólicos','Alcoólicas','Alcool','Agropecuaristas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ALCOOLICO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Alcoólico')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Agropecuária','Agropecuário','Agropecuárias','Agropecuários','Agropecuarista','Agropecuaristas',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'AGROPECUARIA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Agropecuária')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Cultura','Culturas','Cultura de','de Cultura','e Cultura','Cultura e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'CULTURA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Cultura')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Agricultura','Agricultor','Agricultura de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'AGRICULTURA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Agricultura')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Advogado','Advogada','Advocacia','de Advocacia','Advogados','Advogadas','Advocatício',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ADVOCACIA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Advocacia')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Advogado','Advogada','Advocacia','Advogados','Advogadas','Advocatício',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ADVOGADO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Advogado')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Administrador','Administradora','Administra','Administram','Administrando','Administrar','Administração','Administrativo','Administrativa',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'Administrador') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Administrador')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Abençoado','Abençoada','Abençoar','Abençoando','Abençoa','Abençoam',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ABENCOADO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Abençoado')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Drogaria','Drogaria São',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'DROGARIA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Drogaria')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Farmácia','Farmácias','Farmácia de','Farmácia do','Farmácia da',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'FARMACIA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Farmácia')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'El Shadai',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ELSHADAI') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('ElShadai')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Gado','de Gado','Gado de','Cadeado',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'GADO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Gado')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Denominação','Denominações',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'DENOMINACAO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Denominação')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Company',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'COMPANY') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Company')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Depósito','Depositar','Depósito de','Depósito do','Depósito da','Depósito dos','Depósito das','Depósito e','e Depósito',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'DEPOSITO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Depósito')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Nome','sem Nome',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'NOME') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Nome')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Imobiliária','Imobiliário','Imobiliários',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'IMOBILIARIA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Imobiliária')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Confecções','Confecções de','Confecções do','Confecções da','Confecções e','e Confecções',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'CONFECCOES') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Confecções')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Confecção','Confecção de','Confecção do','Confecção da','Confecção e','e Confecção',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'CONFECCAO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Confecção')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Açougue','Açougue de','Açougue do','Açougue da','Açougue e','e Açougue',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ACOUGUE') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Açougue')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Ótica','Ótica de','Ótica do','Ótica da','Ótica e','e Ótica',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'OTICA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Ótica')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Escritório','Escritório de','Escritório do','Escritório da','Escritório e','e Escritório',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ESCRITORIO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Escritório')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Ração','Rações','Ração Barracão','Ração de','de Ração','Ração e',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'RACAO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Ração')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Polícia','Policial','Polícia de','Policiamento','de Polícia','Posto Policial',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'POLICIA') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Polícia')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Produção','Produções','Produção de','de Produção','Produzir','Produz',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'PRODUCAO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Produção')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Plantação','Plantações','Plantação de','Plantação do','Plantação da','Plantação dos','Plantação das',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'PLANTACAO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Plantação')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Colégio','Colégio de','Colégio do','Colégio da','Colégio dos','Colégio das',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'COLEGIO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Colégio')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Associação','Associação de','Associação do','Associação da','Associação dos','Associação das',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'ASSOCIACAO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Associação')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Consultório','Consultórios','Consultoria',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'CONSULTORIO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Consultório')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Criação','Criação de','Criações','Criações de',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'CRIACAO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Criacao')), rft.replace_from) > 0.5
     )
     
UNION ALL

SELECT replace_from AS replace_from_var,
       ARRAY[initcap(replace_from),'Supermercado','Supermercados',replace_from] AS suggested_replace_to, --suggested_replacements AS suggested_replace_to,
       NULL AS score,
       occurrences_on_cnefe AS occurrences_on_cnefe_var,
       sample AS sample_var, 
       CAST(NULL AS text) AS user_name,
       CAST(NULL AS text) AS user_selection,
       CAST(NULL AS text) AS user_public_domain_license,
       CAST(0 AS integer) AS attempt_counter,
       CAST(NULL AS text[]) AS skipped_by_user,
       CAST(FALSE AS boolean) AS locked_by_user
FROM (       
       SELECT rft.*,
              (
                  SELECT array_agg(DISTINCT rft3.replace_to)
                  FROM (
                      SELECT DISTINCT rft2.replace_to, rft2.occurrences_on_cnefe
                      FROM "dictionary".replace_from_to rft2
                      WHERE rft2.replace_to IS NOT NULL
                        AND similarity(unaccent(upper(replace_to)), 'SUPERMERCADO') > 0.45
                        AND "source"='santamariense'
                      GROUP BY rft2.replace_to, rft2.occurrences_on_cnefe
                      ORDER BY rft2.occurrences_on_cnefe DESC
                      LIMIT 8
                  ) rft3
              ) AS suggested_replacements
       FROM "dictionary".replace_from_to rft
       WHERE rft.replace_to IS NULL
         AND similarity(unaccent(upper('Supermercado')), rft.replace_from) > 0.5
     )
    
;



