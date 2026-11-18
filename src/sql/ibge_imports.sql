
-- Create schema ibge | For imported ibge data
CREATE SCHEMA IF NOT EXISTS ibge;

-- Import municipality border geometry, name and geocode
DROP TABLE IF EXISTS ibge.municipios;
CREATE TABLE ibge.municipios AS
SELECT extra.population, areas.*
FROM dblink(
    'dbname=ibge_bc250_shapefile_2021_11_18',
    'SELECT gid, nome, geocodigo, geom FROM public.lml_municipio_a'
) AS areas(
    gid INTEGER,
    nome TEXT,
    geocodigo TEXT,
    geom GEOMETRY
)
LEFT JOIN dblink(
    'dbname=brroadclass',
    'SELECT ibge_geoco, population FROM public.cidades_latlon'
) AS extra(
    ibge_geoco TEXT,
    population INTEGER
)
ON areas.geocodigo = extra.ibge_geoco;

--Import from IBGE urban areas for filtering data further
DROP TABLE IF EXISTS ibge.urban_areas;
CREATE TABLE ibge.urban_areas AS
SELECT *
FROM dblink(
    'dbname=brroadclass',
    'SELECT gid, tipo, geom FROM public.areasconurbadas'
) AS t(
    gid INTEGER,
    tipo TEXT,
    geom GEOMETRY
);

   