import re

# File paths
file_words = 'original_words_to_be_replaced.csv'
file_patterns = 'patterns_for_replacement.csv'
output_file = 'dict_final_patterns_corrected.csv'

# Load patterns
patterns = {}
with open(file_patterns, 'r', encoding='utf-8') as f:
    for line in f:
        line = line.strip()
        if line:
            parts = line.split(';')
            if len(parts) == 2:
                orig_pattern, corrected_pattern = parts
                patterns[orig_pattern] = corrected_pattern

# Function to extract numbers in order
def extract_numbers(word):
    return re.findall(r'\d+', word)

# Replace placeholders (@ # $ % *) with numbers in order
def replace_placeholders(template, numbers):
    result = ''
    num_idx = 0
    for char in template:
        if char in ['@', '#', '$', '%', '*']:
            if num_idx < len(numbers):
                result += numbers[num_idx]  # Keep as string
                num_idx += 1
            else:
                result += char
        else:
            result += char
    return result

# Process words
output = []
output.append('replace_from;replace_to')

with open(file_words, 'r', encoding='utf-8') as f:
    lines = f.readlines()

for line in lines[1:]:  # Skip header
    line = line.strip()
    if line:
        word, pattern = line.split(',')
        corrected_template = patterns.get(pattern)
        if corrected_template:
            numbers = extract_numbers(word)
            corrected_word = replace_placeholders(corrected_template, numbers)
            output.append(f'{word};{corrected_word}')
        else:
            pass  # Ignore words without a matched pattern

# Write output
with open(output_file, 'w', encoding='utf-8') as f:
    for row in output:
        f.write(row + '\n')

#print('Process completed. Output saved to', output_file)

