
   ------------------------------------
   -- CREATE INDEXES FOR PERFORMANCE --
   ------------------------------------
   -- 1. Filter + join | It runs in 6 minutes
   CREATE INDEX IF NOT EXISTS idx_dtc_cod_setor_id ON public.dados_tipos_corrigidos ("COD_SETOR", id);
   -- Better LIKE performance | It runs in 4 minutes
   CREATE INDEX IF NOT EXISTS idx_dtc_cod_setor_pattern ON public.dados_tipos_corrigidos ("COD_SETOR" bpchar_pattern_ops);
   -- 2. Join indexes (ALL id-based joins)
   CREATE INDEX IF NOT EXISTS idx_a2l_id ON final_addresses.organized_addresses_2nd_line (id); -- It runs instantly
   CREATE INDEX IF NOT EXISTS idx_pef_id ON final_addresses.final_addresses_plus_extra_fields (id); -- It runs in 4 minutes
   CREATE INDEX IF NOT EXISTS idx_atu_id ON pois.attachable_table_unwrapped (id); -- It runs in 2 minutes
   CREATE INDEX IF NOT EXISTS idx_ncu_id ON pois.attachable_table_not_cleared_unwrapped (id); -- It runs in 2 minutes
   CREATE INDEX IF NOT EXISTS idx_faf_id ON formatted_text.all_fields (id); -- It runs in instantly
   -- 3. Window function optimization | It runs in 4 minutes
   CREATE INDEX IF NOT EXISTS idx_pef_grouped_distance ON final_addresses.final_addresses_plus_extra_fields ("_grouped_domiciles_id", _distance_moved_meters);
   -- 4. Faces tables
   -- Base table primary join | It runs in 22 seconds
   CREATE INDEX IF NOT EXISTS idx_faces_id ON public.faces_de_logradouros (id);
   -- Composite join | It runs in 23 seconds
   CREATE INDEX IF NOT EXISTS idx_faces_setor_quadra_face ON public.faces_de_logradouros (cd_setor, cd_quadra, cd_face);
   -- Offset table join | It runs in 25 seconds
   CREATE INDEX IF NOT EXISTS idx_ldo_id ON public.faces_de_logradouros_direcionadas_com_offset_4_e_8 (id);
   -- 5. Fix for casting issues (if types cannot be changed)
   CREATE INDEX IF NOT EXISTS idx_faces_quadra_cast ON public.faces_de_logradouros ((cd_quadra::SMALLINT)); -- It runs instantly
   CREATE INDEX IF NOT EXISTS idx_faces_face_cast ON public.faces_de_logradouros ((cd_face::SMALLINT)); -- It runs in instantly


   CREATE SCHEMA IF NOT EXISTS final_addresses_files;
   
