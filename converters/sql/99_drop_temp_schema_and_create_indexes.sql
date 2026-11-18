
   --------------------------------------
   -- DROP INDEXES USED FOR PERFOMANCE --
   --------------------------------------
   -- 1. Filter + join
   DROP INDEX IF EXISTS public.idx_dtc_cod_setor_id;
   DROP INDEX IF EXISTS public.idx_dtc_cod_setor_pattern;
   -- 2. Join indexes
   DROP INDEX IF EXISTS final_addresses.idx_a2l_id;
   DROP INDEX IF EXISTS final_addresses.idx_pef_id;
   DROP INDEX IF EXISTS pois.idx_atu_id;
   DROP INDEX IF EXISTS pois.idx_ncu_id;
   DROP INDEX IF EXISTS formatted_text.idx_faf_id;
   -- 3. Window function optimization
   DROP INDEX IF EXISTS final_addresses.idx_pef_grouped_distance;
   -- 4. Faces tables
   DROP INDEX IF EXISTS public.idx_faces_id;
   DROP INDEX IF EXISTS public.idx_faces_setor_quadra_face;
   -- 5. Offset table
   DROP INDEX IF EXISTS public.idx_ldo_id;
   -- 6. Expression (cast) indexes
   DROP INDEX IF EXISTS public.idx_faces_quadra_cast;
   DROP INDEX IF EXISTS public.idx_faces_face_cast;


