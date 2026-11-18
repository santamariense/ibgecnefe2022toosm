
-- Unir todos as tabelas de faces em uma só. IBGE disponibilizou um arquivo para cada município
CREATE OR REPLACE PROCEDURE unir_tabelas_de_faces_em_uma_so_tabela()
LANGUAGE plpgsql
AS $$
DECLARE
    tabelas TEXT[];
    drop_query TEXT;
BEGIN
    -- Identificar todas as tabelas contendo a string 'faces_de_logradouros' em seus nomes
    SELECT array_agg(quote_ident(table_schema) || '.' || quote_ident(table_name))
    INTO tabelas
    FROM information_schema.tables
    WHERE table_name LIKE '%_faces_de_logradouros%';

    -- Checar se há tabelas a serem unidas
    IF tabelas IS NULL THEN
        RAISE NOTICE 'Nenhuma tabela contendo a string faces_de_logradouros foi encontrada. Nada a ser unido';
        RETURN;
    END IF;

    -- Montar a consulta SQL dinâmica para unir as tabelas
    EXECUTE 'DROP TABLE IF EXISTS faces_de_logradouros';

    EXECUTE 'CREATE TABLE faces_de_logradouros AS ' ||
            'SELECT * FROM ' || array_to_string(tabelas, ' UNION ALL SELECT * FROM ');

    RAISE NOTICE 'Tabelas foram unidas em faces_de_logradouros com sucesso';

    -- Excluir tabelas que fora juntadas, neste caso, as que contem a string '_faces_de_logradouros' em seus nomes
    FOR drop_query IN
        SELECT 'DROP TABLE ' || quote_ident(table_schema) || '.' || quote_ident(table_name)
        FROM information_schema.tables
        WHERE table_name LIKE '%_faces_de_logradouros%'
    LOOP
        EXECUTE drop_query;
        RAISE NOTICE 'Tabela excluida: %', drop_query;
    END LOOP;

    RAISE NOTICE 'Todas as tabelas temporárias foram excluidas com sucesso';
END;
$$;
CALL unir_tabelas_de_faces_em_uma_so_tabela();
-- Cria coluna Chave primária e preenche
ALTER TABLE public.faces_de_logradouros ADD COLUMN id BIGSERIAL;
ALTER TABLE public.faces_de_logradouros ADD PRIMARY KEY (id);




-- Redireciona as geometrias de face no sentido 001 -> 002 -> 003 -> nnn -> 001

-- Indexa campos para aumentar performance
DROP INDEX IF EXISTS idx_faces_gid; CREATE INDEX idx_faces_gid ON public.faces_de_logradouros(gid);
DROP INDEX IF EXISTS idx_faces_cd_setor; CREATE INDEX idx_faces_cd_setor ON public.faces_de_logradouros(cd_setor);
DROP INDEX IF EXISTS idx_faces_cd_quadra; CREATE INDEX idx_faces_cd_quadra ON public.faces_de_logradouros(cd_quadra);
DROP INDEX IF EXISTS idx_faces_cd_face; CREATE INDEX idx_faces_cd_face ON public.faces_de_logradouros(cd_face);
DROP INDEX IF EXISTS idx_faces_nm_tip_log; CREATE INDEX idx_faces_nm_tip_log ON public.faces_de_logradouros(nm_tip_log);
DROP INDEX IF EXISTS idx_faces_nm_tit_log; CREATE INDEX idx_faces_nm_tit_log ON public.faces_de_logradouros(nm_tit_log);
DROP INDEX IF EXISTS idx_faces_nm_log; CREATE INDEX idx_faces_nm_log ON public.faces_de_logradouros(nm_log);
DROP INDEX IF EXISTS idx_faces_geom; CREATE INDEX idx_faces_geom ON public.faces_de_logradouros USING GIST(geom);
-- Função que redireciona faces. NULL se não for possível determinar o sentido da face.
CREATE OR REPLACE FUNCTION direciona_faces_de_quadra_em_sentido_horario(setor TEXT, quadra TEXT, face TEXT)
RETURNS GEOMETRY AS $$
DECLARE
    --setor TEXT;
    --quadra TEXT;
    f TEXT; -- f de face
    face_list TEXT[];
    next_face TEXT;
    prev_face TEXT;
    gid_var BIGINT;
    geom_var GEOMETRY;
    next_gid_var BIGINT;
    next_geom_var GEOMETRY;
    prev_gid_var BIGINT;
    prev_geom_var GEOMETRY;
    geom_direcionada GEOMETRY = NULL; -- Retornando nulo, não aplicar offset
    -- Distâncias | Legenda: 
       -- dist = distância, 
       -- gc = geometria corrente, pg = próxima geometria, ga = geometria anterior
       -- gci = geometria corrente invertida
       -- pi = ponto inicial, pf = ponto_final
    dist_gc_pf_pg_pi FLOAT;
    dist_gc_pf_pg_pf FLOAT;
    dist_gc_pi_ga_pi FLOAT;
    dist_gc_pi_ga_pf FLOAT;
    dist_gci_pf_ga_pi FLOAT;
    dist_gci_pf_ga_pf FLOAT;
    dist_gci_pi_ga_pi FLOAT;
    dist_gci_pi_ga_pf FLOAT;
            
BEGIN

   SELECT ARRAY(SELECT DISTINCT cd_face FROM public.faces_de_logradouros WHERE cd_setor = setor AND cd_quadra = quadra ORDER BY cd_face ASC) INTO face_list;
   -- Somente redireciona as linhas se tiver mais de uma face onde se basear
   IF array_length(face_list, 1) > 1 THEN 
      SELECT gid, ST_GeometryN(geom, 1) INTO gid_var, geom_var FROM public.faces_de_logradouros WHERE cd_setor = setor AND cd_quadra = quadra AND cd_face = face; -- face atual

      next_face := LPAD(((face::INT)+1)::TEXT, LENGTH(face), '0');
      IF next_face NOT IN (SELECT unnest(face_list)) THEN
         next_face := LPAD(face_list[1], LENGTH(face), '0');
      END IF;

      prev_face := LPAD(((face::INT)-1)::TEXT, LENGTH(face), '0');
      IF prev_face NOT IN (SELECT unnest(face_list)) AND 
         array_length(face_list, 1) <> 2 THEN
         prev_face := LPAD(face_list[array_upper(face_list, 1)], LENGTH(face), '0');
      END IF;

         SELECT gid, ST_GeometryN(geom, 1) INTO next_gid_var, next_geom_var FROM public.faces_de_logradouros WHERE cd_setor = setor AND cd_quadra = quadra AND cd_face = next_face; -- proxima face
         SELECT gid, ST_GeometryN(geom, 1) INTO prev_gid_var, prev_geom_var FROM public.faces_de_logradouros WHERE cd_setor = setor AND cd_quadra = quadra AND cd_face = prev_face; -- face anterior

         dist_gc_pf_pg_pi = ST_Distance( ST_EndPoint(ST_Transform(geom_var,3857)), ST_StartPoint(ST_Transform(next_geom_var,3857)));
         dist_gc_pf_pg_pf = ST_Distance( ST_EndPoint(ST_Transform(geom_var,3857)),   ST_EndPoint(ST_Transform(next_geom_var,3857)));
         dist_gc_pi_ga_pi = ST_Distance( ST_StartPoint(ST_Transform(geom_var,3857)), ST_StartPoint(ST_Transform(prev_geom_var,3857)));
         dist_gc_pi_ga_pf = ST_Distance( ST_StartPoint(ST_Transform(geom_var,3857)),   ST_EndPoint(ST_Transform(prev_geom_var,3857)));
         dist_gci_pf_ga_pi = ST_Distance( ST_EndPoint(ST_Transform(ST_Reverse(geom_var),3857)), ST_StartPoint(ST_Transform(next_geom_var,3857)));
         dist_gci_pf_ga_pf = ST_Distance( ST_EndPoint(ST_Transform(ST_Reverse(geom_var),3857)),   ST_EndPoint(ST_Transform(next_geom_var,3857)));
         dist_gci_pi_ga_pi = ST_Distance( ST_StartPoint(ST_Transform(ST_Reverse(geom_var),3857)), ST_StartPoint(ST_Transform(prev_geom_var,3857)));
         dist_gci_pi_ga_pf = ST_Distance( ST_StartPoint(ST_Transform(ST_Reverse(geom_var),3857)), ST_EndPoint(ST_Transform(prev_geom_var,3857)));

         IF ST_Intersects(geom_var, next_geom_var) OR ST_Intersects(geom_var, prev_geom_var) 
         THEN
            IF ( dist_gc_pf_pg_pi > 1 AND dist_gc_pf_pg_pf > 1  ) AND ( dist_gci_pf_ga_pi < 1 OR dist_gci_pf_ga_pf < 1  )            
            THEN  -- Redireciona baseada na próxima face:
               geom_direcionada := ST_Reverse(geom_var);
            ELSEIF  
               ( dist_gc_pi_ga_pi > 1 AND dist_gc_pi_ga_pf > 1  ) AND ( dist_gci_pi_ga_pi < 1 OR  dist_gci_pi_ga_pf < 1  )
            THEN -- Redireciona baseada na face anterior, util quando quadra não é fechada:
                  geom_direcionada := ST_Reverse(geom_var);
            ELSE -- Não redireciona, pois está correta
               geom_direcionada = geom_var;
            END IF;
         ELSE -- Se não intersecta com a próxima ou anterior, anula
            geom_direcionada := NULL;
         END IF; 
   ELSE
      geom_direcionada := NULL;
   END IF;
   RETURN geom_direcionada;
END;
$$ LANGUAGE plpgsql;
-- Dividir o procedimento abaixo para executar vários estados simultaneamente.
  -- gera_faces_redirecionadas_por_estado.sql
-- Ou se quiser rodar, pode demorar vários dias
DROP TABLE IF EXISTS public.faces_de_logradouros_direcionadas;
CREATE TABLE public.faces_de_logradouros_direcionadas AS
SELECT id,
	direciona_faces_de_quadra_em_sentido_horario(cd_setor,cd_quadra,cd_face) as geom_direcionada
FROM public.faces_de_logradouros;


-- Desloca alinhamento das faces para dentro da quadra
   -- Distancia do offset a ser decidida
DROP TABLE IF EXISTS public.faces_de_logradouros_direcionadas_com_offset_4_e_8;
CREATE TABLE public.faces_de_logradouros_direcionadas_com_offset_4_e_8 AS
SELECT id,
   geom_direcionada,
   ST_LineSubstring(
       ST_Transform(
           ST_OffsetCurve(
               ST_Transform(geom_direcionada, 3857), 
               -4,  -- Negative value for right offset
               'quad_segs=4 join=mitre'
           ), 
           4326
       ),  LEAST((4 / (ST_Length(ST_Transform(geom_direcionada, 3857)) / 100)) / 100, 0.04), 
           GREATEST((100 - (4 / (ST_Length(ST_Transform(geom_direcionada, 3857)) / 100))) / 100, 0.96)
   )AS geom_direcionada_com_offset_4, 
   ST_LineSubstring(
       ST_Transform(
           ST_OffsetCurve(
               ST_Transform(geom_direcionada, 3857), 
               -8,  -- Negative value for right offset
               'quad_segs=4 join=mitre'
           ), 
           4326
       ),  LEAST((8 / (ST_Length(ST_Transform(geom_direcionada, 3857)) / 100)) / 100, 0.04), 
           GREATEST((100 - (8 / (ST_Length(ST_Transform(geom_direcionada, 3857)) / 100))) / 100, 0.96)
   )AS geom_direcionada_com_offset_8
FROM public.faces_de_logradouros_direcionadas;



-- Pontos de endereços 2010: Extrair cada coluna dos dados originais.
DROP TABLE IF EXISTS public.dados2010_tipos_corrigidos;
CREATE TABLE public.dados2010_tipos_corrigidos AS
   SELECT
      -- Exclui excesso de espaços; Substitui '?' de volta para ',';
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM   1 FOR 15), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(15) AS "COD_SETOR",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM  16 FOR  1), '?', ','), ' {2,}', ' ', 'g')), '')::SMALLINT    AS "SIT_SETOR",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM  17 FOR 20), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(20) AS "NOM_TIPO_SEGLOGR",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM  37 FOR 30), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(30) AS "NOM_TITULO_SEGLOGR",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM  67 FOR 60), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(60) AS "NOM_SEGLOGR",	   
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 127 FOR  8), '?', ','), ' {2,}', ' ', 'g')), '')::BIGINT      AS "NUM_ENDERECO", -- Checar se ::BIGINT
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 135 FOR  7), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(7)  AS "DSC_MODIFICADOR",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 142 FOR 20), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(20) AS "NOM_COMP_ELEM1",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 162 FOR 10), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(10) AS "VAL_COMP_ELEM1",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 172 FOR 20), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(20) AS "NOM_COMP_ELEM2",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 192 FOR 10), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(10) AS "VAL_COMP_ELEM2",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 202 FOR 20), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(20) AS "NOM_COMP_ELEM3",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 222 FOR 10), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(10) AS "VAL_COMP_ELEM3",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 232 FOR 20), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(20) AS "NOM_COMP_ELEM4",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 252 FOR 10), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(10) AS "VAL_COMP_ELEM4",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 262 FOR 20), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(20) AS "NOM_COMP_ELEM5",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 282 FOR 10), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(10) AS "VAL_COMP_ELEM5",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 292 FOR 20), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(20) AS "NOM_COMP_ELEM6",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 312 FOR 10), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(10) AS "VAL_COMP_ELEM6",	   
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 322 FOR 15), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(15) AS "LATITUDE",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 337 FOR 15), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(15) AS "LONGITUDE",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 352 FOR 60), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(60) AS "DSC_LOCALIDADE",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 412 FOR 60), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(60) AS "NULO",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 472 FOR  2), '?', ','), ' {2,}', ' ', 'g')), '')::SMALLINT    AS "COD_ESPECIE",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 474 FOR 40), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(40) AS "DSC_ESTABELECIMENTO",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 514 FOR  1), '?', ','), ' {2,}', ' ', 'g')), '')::SMALLINT    AS "IND_ENDERECO",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 515 FOR 30), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(30) AS "IDENT_DOM_COLET",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 545 FOR  3), '?', ','), ' {2,}', ' ', 'g')), '')::SMALLINT    AS "NUM_QUADRA",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 548 FOR  3), '?', ','), ' {2,}', ' ', 'g')), '')::SMALLINT    AS "NUM_FACE",
      NULLIF(trim(regexp_replace(replace(substring(field001 FROM 551 FOR  8), '?', ','), ' {2,}', ' ', 'g')), '')::VARCHAR(8)  AS "CEP"
   FROM public.dadoscrus2010
   WHERE length(field001) = 558; -- Ignora 169 casos de linhas fora do padrão de 558 caracteres, como as que contem 'Espcie trocada pelo sistema.'




-- Pontos de endereços 2022: Corrigir cada tipo de dado para tipo mais apropriado e definir como null as que estão vazias
DELETE FROM public.dadoscrus WHERE "COD_UNICO_ENDERECO" = 'COD_UNICO_ENDERECO'; -- Apagar todas as linhas que eram para ser cabeçalhos
DROP TABLE IF EXISTS public.dados_tipos_corrigidos;
CREATE TABLE public.dados_tipos_corrigidos AS
   SELECT
      NULLIF("COD_UNICO_ENDERECO", '')::INTEGER AS "COD_UNICO_ENDERECO",
      NULLIF("COD_UF", '')::SMALLINT AS "COD_UF",
      NULLIF("COD_MUNICIPIO", '')::INTEGER AS "COD_MUNICIPIO",
      NULLIF("COD_DISTRITO", '')::INTEGER AS "COD_DISTRITO",
      NULLIF("COD_SUBDISTRITO", '')::BIGINT AS "COD_SUBDISTRITO",
      NULLIF("COD_SETOR", '')::CHAR(16) AS "COD_SETOR",
      NULLIF("NUM_QUADRA", '')::SMALLINT AS "NUM_QUADRA",
      NULLIF("NUM_FACE", '')::SMALLINT AS "NUM_FACE",
      NULLIF("CEP"::CHAR(8), '')::CHAR(8) AS "CEP",
      NULLIF("DSC_LOCALIDADE", '')::VARCHAR(60) AS "DSC_LOCALIDADE",
      NULLIF("NOM_TIPO_SEGLOGR", '')::VARCHAR(22) AS "NOM_TIPO_SEGLOGR",
      NULLIF("NOM_TITULO_SEGLOGR", '')::VARCHAR(26) AS "NOM_TITULO_SEGLOGR",
      NULLIF("NOM_SEGLOGR", '')::VARCHAR(26) AS "NOM_SEGLOGR",
      NULLIF("NUM_ENDERECO", '')::BIGINT AS "NUM_ENDERECO",
      NULLIF("DSC_MODIFICADOR", '')::VARCHAR(102) AS "DSC_MODIFICADOR",
      NULLIF("NOM_COMP_ELEM1", '')::VARCHAR(102) AS "NOM_COMP_ELEM1",
      NULLIF("VAL_COMP_ELEM1", '')::VARCHAR(16) AS "VAL_COMP_ELEM1",
      NULLIF("NOM_COMP_ELEM2", '')::VARCHAR(16) AS "NOM_COMP_ELEM2",
      NULLIF("VAL_COMP_ELEM2", '')::VARCHAR(12) AS "VAL_COMP_ELEM2",
      NULLIF("NOM_COMP_ELEM3", '')::VARCHAR(16) AS "NOM_COMP_ELEM3",
      NULLIF("VAL_COMP_ELEM3", '')::VARCHAR(12) AS "VAL_COMP_ELEM3",
      NULLIF("NOM_COMP_ELEM4", '')::VARCHAR(16) AS "NOM_COMP_ELEM4",
      NULLIF("VAL_COMP_ELEM4", '')::VARCHAR(12) AS "VAL_COMP_ELEM4",
      NULLIF("NOM_COMP_ELEM5", '')::VARCHAR(16) AS "NOM_COMP_ELEM5",
      NULLIF("VAL_COMP_ELEM5", '')::VARCHAR(12) AS "VAL_COMP_ELEM5",
      NULLIF("LATITUDE", '')::DECIMAL(8, 6) AS "LATITUDE",
      NULLIF("LONGITUDE", '')::DECIMAL(8, 6) AS "LONGITUDE",
      NULLIF("NV_GEO_COORD", '')::SMALLINT AS "NV_GEO_COORD",
      NULLIF("COD_ESPECIE", '')::SMALLINT AS "COD_ESPECIE",
      NULLIF("DSC_ESTABELECIMENTO", '')::VARCHAR(100) AS "DSC_ESTABELECIMENTO",
      NULLIF("COD_INDICADOR_ESTAB_ENDERECO", '')::SMALLINT AS "COD_INDICADOR_ESTAB_ENDERECO",
      NULLIF("COD_INDICADOR_CONST_ENDERECO", '')::SMALLINT AS "COD_INDICADOR_CONST_ENDERECO",
      NULLIF("COD_INDICADOR_FINALIDADE_CONST", '')::SMALLINT AS "COD_INDICADOR_FINALIDADE_CONST",
      NULLIF("COD_TIPO_ESPECI", '')::SMALLINT AS "COD_TIPO_ESPECI"
   FROM public.dadoscrus;

-- Pontos de endereços: Criar um campo para ser a Primary Key, e preenchê-lo

ALTER TABLE public.dados_tipos_corrigidos ADD COLUMN id SERIAL; 
UPDATE public.dados_tipos_corrigidos SET id = DEFAULT;
ALTER TABLE public.dados_tipos_corrigidos ADD CONSTRAINT dados_tipos_corrigidos_pkey PRIMARY KEY (id);



CREATE EXTENSION IF NOT EXISTS plpython3u;




