#!/usr/bin/env python3
from lxml import etree
import xml.etree.ElementTree as ET
import csv
import sys

# Raise limit for very large tag values
#csv.field_size_limit(sys.maxsize)

# Input and output files
input_file = "brazil_osm_file_from_geofabrik.osm"
output_file = "extracted_names_pois_from_osm_file_brazil.csv"

# Placeholders
comma_placeholder    = "§§CM§§"   # comma ,
quote_placeholder    = "§§DQ§§"   # double quote "
apos_placeholder     = "§§SQ§§"   # single quote '
newline_placeholder  = "§§NL§§"   # new line \n

with open(output_file, "w", encoding="utf-8") as out_f:
    # Write header
    out_f.write("type,id,key,value\n")
    
    context = etree.iterparse(input_file, events=("end",), tag=("node","way","relation"))
    for event, elem in context:
        obj_type = elem.tag[0]  # n, w, r
        obj_id = elem.get("id")
        
        tags = []
        has_name_tag = False
        
        # Collect all tags and check if any key contains 'name'
        for tag in elem.findall("tag"):
            key = tag.get("k")
            if key:
                key = (
                    key.replace(",", comma_placeholder)
                         .replace('"', quote_placeholder)
                         .replace("'", apos_placeholder)
                         .replace("\n", newline_placeholder)
                )
            value = tag.get("v")
            if value:
                value = (
                    value.replace(",", comma_placeholder)
                         .replace('"', quote_placeholder)
                         .replace("'", apos_placeholder)
                         .replace("\n", newline_placeholder)
                )
            tags.append((key, value))
            
            if key and "name" in key.lower():
                has_name_tag = True
        
        # Output all tags if object contains at least one 'name' key
        if has_name_tag:
            for key, value in tags:
                out_f.write(f"{obj_type},{obj_id},{key},{value}\n")
        
        # Free memory
        elem.clear()
        while elem.getprevious() is not None:
            del elem.getparent()[0]

