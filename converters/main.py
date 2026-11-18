import subprocess
import sys


def run_command(command):
    print(f"\nRunning: {' '.join(command)}\n")

    result = subprocess.run(command)

    if result.returncode != 0:
        print(f"Error: command failed with exit code {result.returncode}")
        sys.exit(result.returncode)
        
    # Pauses execution after each step so you can debug (test)
    ## input("\n⏸️⏸️⏸️ Step completed. Press Enter to continue to the next step...")


def main():
    if len(sys.argv) < 2:
        print("Usage:")
        print("python3 main.py <start|finish|geocode> [COD_SETOR]")
        sys.exit(1)

    action = sys.argv[1]

    if action in ["start", "finish"]:
        if len(sys.argv) != 2:
            print(f"Usage: python3 main.py {action}")
            sys.exit(1)

        if action == "start":
            commands = [
                [
                    "python3",
                    "py/run_sql_file.py",
                    "01_create_temp_schema_and_create_indexes.sql",
                ]
            ]

        else:  # finish
            commands = [
                [
                    "python3",
                    "py/run_sql_file.py",
                    "99_drop_temp_schema_and_create_indexes.sql",
                ]
            ]

    elif action == "geocode":
        if len(sys.argv) != 3:
            print("Usage: python3 main.py geocode <COD_SETOR>")
            sys.exit(1)

        cod_setor = sys.argv[2]

        commands = [
              [
                  "python3",
                  "py/clear_folder_and_subfolders.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/run_sql_file.py",
                  "98_drop_temporary_tables.sql",
                  f"COD_SETOR={cod_setor}"
              ],
              [
                  "python3",
                  "py/run_sql_file.py",
                  "02_final_addresses_to_osm.sql",
                  f"COD_SETOR={cod_setor}"
              ],
              [
                  "python3",
                  "py/run_sql_file.py",
                  "03_final_original_plus_intermediate_data.sql",
                  f"COD_SETOR={cod_setor}"
              ],
              [
                  "python3",
                  "py/run_sql_file.py",
                  "04_final_tracked_moved_point.sql",
                  f"COD_SETOR={cod_setor}"
              ],
              [
                  "python3",
                  "py/run_sql_file.py",
                  "05_final_faces_8m.sql",
                  f"cd_setor={cod_setor}"
              ],
              [
                  "python3",
                  "py/run_sql_file.py",
                  "06_all_highways_with_names.sql",
                  f"geocodigo={cod_setor}"
              ],
              [
                  "python3",
                  "py/run_sql_file.py",
                  "07_final_faces_8m_geom.sql",
                  f"cd_setor={cod_setor}"
              ],
              [
                  "python3",
                  "py/run_sql_file.py",
                  "09_all_places_with_names.sql",
                  f"geocodigo={cod_setor}"
              ],    
              [
                  "python3",
                  "py/psql2geojson.py",
                  f"final_addresses_files.all_highways_with_names_{cod_setor}",
                  f"{cod_setor}"
              ],
              [
                  "python3",
                  "py/psql2geojson.py",
                  f"final_addresses_files.all_places_with_names_{cod_setor}",
                  f"{cod_setor}"
              ],
              [
                  "python3",
                  "py/psql2geojson.py",
                  f"final_addresses_files.final_faces_8m_geom_{cod_setor}",
                  f"{cod_setor}"
              ],
              [
                  "python3",
                  "py/psql2csv.py",
                  f"final_addresses_files.final_addresses_to_osm_{cod_setor}",
                  cod_setor
              ],
              [
                  "python3",
                  "py/psql2csv.py",
                  f"final_addresses_files.final_original_plus_intermediate_data_{cod_setor}",
                  cod_setor
              ],
              [
                  "python3",
                  "py/psql2csv.py",
                  f"final_addresses_files.final_tracked_moved_point_{cod_setor}",
                  cod_setor
              ],
              [
                  "python3",
                  "py/psql2csv.py",
                  f"final_addresses_files.final_faces_8m_{cod_setor}",
                  cod_setor
              ],
              [
                  "python3",
                  "py/final_validations.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/list_suburbs.py",
                  f"{cod_setor}"
              ],
              [
                  "python3",
                  "py/normalize_addr_suburb.py",
                  f"{cod_setor}"
              ],
              [
                  "python3",
                  "py/detect_points_at_the_same_position.py",
                  f"{cod_setor}"
              ],
              [
                  "python3",
                  "py/cut_nodes_by_suburb_and_street.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/detect_unmatching_highways_and_places.py",
                  f"{cod_setor}"
              ],
              [
                  "python3",
                  "py/detect_unmatching_suburbs.py",
                  f"{cod_setor}"
              ],
              [
                  "python3",
                  "py/normalize_logradouro.py",
                  f"{cod_setor}"
              ],
              [
                  "python3",
                  "py/load_unmatching_addr_to_database.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/load_unmatching_suburb_to_database.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "d=final_addresses_to_osm",
                  "locked=no",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "d=final_faces_8m",
                  "locked=yes",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "final_faces_8m.csv",
                  "locked=yes",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "d=final_original_plus_intermediate_data",
                  "locked=yes",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "d=final_tracked_moved_point",
                  "locked=yes",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "points_at_the_same_coords.csv",
                  "locked=yes",
                  cod_setor
              ],
              [
                  "python3",
                  "py/group_by_suburb.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "d=final_addresses_to_osm_matched_and_grouped_by_suburb",
                  "locked=no",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "d=final_faces_8m_matched_and_grouped_by_suburb",
                  "locked=yes",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "d=final_original_plus_intermediate_data_matched_and_grouped_by_suburb",
                  "locked=yes",
                  cod_setor
              ],
              [
                  "python3",
                  "py/csv2osm.py",
                  "d=final_tracked_moved_point_matched_and_grouped_by_suburb",
                  "locked=yes",
                  cod_setor
              ],
              [
                  "python3",
                  "py/move_files_and_folders.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/map_grouped_and_divided_files_path_and_position_into_db.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/delete_processing_files.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/gzip_all_files.py",
                  cod_setor
              ],
              [
                  "python3",
                  "py/run_sql_file.py",
                  "98_drop_temporary_tables.sql",
                  f"COD_SETOR={cod_setor}"
              ],
        ]
        
        
        '''
        '''

    else:
        print(f"Invalid action: {action}")
        print("Valid actions: start, finish, geocode")
        sys.exit(1)

    for command in commands:
        run_command(command)

    print("\nAll steps completed successfully.")


if __name__ == "__main__":
    main()
