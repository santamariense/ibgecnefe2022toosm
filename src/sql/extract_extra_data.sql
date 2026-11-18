
-- Create temporary schema
CREATE SCHEMA IF NOT EXISTS extra;

-- Filter only geocode area: domiciles points
DROP TABLE IF EXISTS extra.list_of_suburbs_by_municipality;
CREATE TABLE IF NOT EXISTS extra.list_of_suburbs_by_municipality AS
  SELECT dtc."COD_MUNICIPIO",
         mun.nome AS municipio,
         loc.dsc_localidade_formatted AS localidade
  FROM public.dados_tipos_corrigidos AS dtc
  LEFT JOIN formatted_text.dsc_localidade AS loc ON loc."DSC_LOCALIDADE" = dtc."DSC_LOCALIDADE"
  LEFT JOIN ibge.municipios AS mun ON mun.geocodigo = dtc."COD_MUNICIPIO"::TEXT
  GROUP BY dtc."COD_MUNICIPIO", mun.nome, loc.dsc_localidade_formatted
  ORDER BY dtc."COD_MUNICIPIO" ASC, mun.nome ASC, loc.dsc_localidade_formatted ASC;


