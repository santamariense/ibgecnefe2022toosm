#!/usr/bin/env python3

'''
============================   DRAFT AREA    =====================================================

Import shapefiles to postgres

Example:
shp2pgsql -D -I -s 4326 file.shp table_name | psql ...

===============================================================================================
'''

import os
import psycopg2


################################ CONFIGURE SCRIPT HERE ################################

postgres_path = '/var/lib/postgresql'

os_user_login = os.getlogin()  # gotten automatically
os_user_password = 'put_password_here'

hostname_address = 'localhost'

db_username = 'postgres'
db_password = 'postgres'

db_name = 'places_and_admin_levels_and_landuses_brazil'  # Create DB if it does not exist

src = '4326'  # WGS-84 = 4326

shps_directory = '/path_to/ibgecnefe2022toosm/osm_data_for_comparison/places/'

# run script with:
# python3 load_shps_to_psql.py

#######################################################################################


################################ CREATE DATABASE ################################

print('\n=== Creating database if not exists ===\n')

sql = f"CREATE DATABASE {db_name};"

command_linuxbash = (
    'cd ' + postgres_path +
    ' && echo "' + os_user_password + '" | sudo -S -u ' +
    db_username +
    ' psql -c "' + sql + '"'
)

os.system(command_linuxbash)


################################ CREATE EXTENSIONS ################################

print('\n=== Creating extensions ===\n')

sql = '''
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS postgis_topology;
CREATE EXTENSION IF NOT EXISTS hstore;
CREATE EXTENSION IF NOT EXISTS dblink;
'''

con = psycopg2.connect(
    host=hostname_address,
    database=db_name,
    user=db_username,
    password=db_password
)

cur = con.cursor()

cur.execute(sql)

con.commit()

cur.close()
con.close()


################################ CREATE SHAPEFILE LIST ################################

shps_list = shps_directory + 'listofshapefiles.txt'

# Create and clear file
with open(shps_list, 'w') as f:
    f.write('')

# Fill shapefile list into file
with open(shps_list, 'a') as f:

    for shapefile in sorted(os.listdir(shps_directory)):

        if shapefile.endswith(".shp"):

            shp_file = os.path.join(shps_directory, shapefile)

            f.write(shp_file + '\n')


################################ IMPORT SHAPEFILES ################################

with open(shps_list) as shplisttxt:

    for shp_file_in_list in shplisttxt:

        shp_file = shp_file_in_list.strip()

        if shp_file == '':
            continue

        tablename = (
            shp_file
            .replace(shps_directory, '')
            .replace('.shp', '')
        )

        print('\n========================================================')
        print('Importing:', shp_file)
        print('Table:', tablename)
        print('========================================================\n')

        ################################ IMPORT USING PIPE ################################

        command_import = (
            'shp2pgsql '
            '-D '           # PostgreSQL dump format (faster)
            '-I '           # Create spatial index
            '-s ' + src + ' '
            '"' + shp_file + '" '
            '"' + tablename + '" '
            '| '
            'PGPASSWORD="' + db_password + '" '
            'psql '
            '-h ' + hostname_address + ' '
            '-U ' + db_username + ' '
            '-d ' + db_name
        )

        result = os.system(command_import)

        ################################ RESULT ################################

        if result == 0:

            print('\n>>>', tablename, 'table has been created successfully <<<\n')

        else:

            print('\n>>> ERROR importing table:', tablename, '<<<\n')


print('\n=== FINISHED ===\n')
