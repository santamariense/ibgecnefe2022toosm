
-- Create schema
CREATE SCHEMA IF NOT EXISTS stats;

-- COD_UNICO_ENDERECO stats
DROP VIEW IF EXISTS stats.not_unique_cod_unico_endereco;
CREATE OR REPLACE VIEW stats.not_unique_cod_unico_endereco AS
SELECT 
    "COD_UNICO_ENDERECO",
    COUNT(*) AS total_ocorrencias
FROM public.dados_tipos_corrigidos
WHERE "COD_UNICO_ENDERECO" IS NOT NULL
  --AND "COD_MUNICIPIO" = 4320651  -- test
GROUP BY "COD_UNICO_ENDERECO"
HAVING COUNT(*) > 1
ORDER BY total_ocorrencias DESC;

   -- It turned out that 4,190,447 values of "COD_UNICO_ENDERECO" are not unique, in a total amount of 106,396,899, which means almost 4% of the total
   -- By observing the not unique COD_UNICO_ENDERECO we see that they generally refers to different domiciles in the same address where one of them is a POI

