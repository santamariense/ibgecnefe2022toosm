# First, download osm files from a server


import re
import os

# Input files
list_of_osm_files = [
    'brazil_and_portugal.osm'
]
merged_file = 'data_from_portuguese_countries.osm'

# Output files
output_path = 'all_portuguese_words_from_osm.csv'
occurrences_output = 'dict_import_portuguese_words_occurrences_on_osm.csv'

# Decide which file to use (merged or single)
if len(list_of_osm_files) == 1:
    file_to_process = list_of_osm_files[0]
else:
    files_to_merge = ' '.join(list_of_osm_files)
    os.system(f'cat {files_to_merge} > {merged_file}')
    file_to_process = merged_file

# Regex to remove URLs
url_pattern = re.compile(r'(https?://\S+|www\.\S+)')

# Tags of interest
tags_of_interest = [
    'name', 'alt_name', 'official_name', 'short_name', 'loc_name', 'old_name',
    'description', 'note', 'fixme', 'operator', 'brand', 'destination',
    'destination:street', 'inscription'
]

# Extract words from the OSM file
file = open(file_to_process, 'r', encoding='utf-8')
output = open(output_path, 'w', encoding='utf-8')

for line in file:
    line = line.strip()

    if '<tag k="' in line:
        try:
            k_part = line.split('k="')[1].split('"')[0]
            v_part = line.split('v="')[1].split('"')[0]

            if k_part in tags_of_interest or k_part.endswith(':pt'):
                parts = v_part.split(';')
                for part in parts:
                    clean_part = part.strip()
                    if clean_part and not url_pattern.search(clean_part):
                        output.write(f'{clean_part}\n')

        except IndexError:
            continue

file.close()
output.close()

# Bash pipeline to process words
bash_command = f'''
cat {output_path} | \
sed "s/[^a-zA-Z0-9áàâãäéèêëíïóôõöúçñÁÀÂÃÄÉÈÊËÍÏÓÔÕÖÚÇÑ'’-]/ /g" | \
tr ' ' '\\n' | \
grep -v '^$' | \
grep -v '[0-9]' | \
awk '{{{{ if ($0 ~ /^[A-Z]+$/) print $0; else {{ first=toupper(substr($0,1,1)); rest=tolower(substr($0,2)); print first rest }} }}}}' | \
sort | \
uniq -c | \
sort -nr | \
awk '{{{{print $2","$1}}}}' > {occurrences_output}
'''

# Execute the bash command
os.system(bash_command)

# Add header to the output CSV
with open(occurrences_output, 'r+', encoding='utf-8') as f:
    content = f.read()
    f.seek(0, 0)
    f.write('word,occurrences\n' + content)

