## Building the Normalization Dictionary

This step required the most time and effort in the entire process.

Initially, no Portuguese lexicon or word-replacement dictionary compatible with the **ODbL license** (used by OpenStreetMap) could be found. To avoid potential copyright issues, dictionaries from uncertain or incompatible sources were deliberately avoided.

Instead, the strategy adopted was to gradually assemble a dictionary from multiple small sources that were confirmed to be license-compatible. During this process, hundreds of thousands of words were manually reviewed and corrected. Particular attention was given to cases where the correct form was not simply a matter of missing accents. This manual review significantly improved the quality of the normalization dictionary.

### Using the OSM dataset as a source

The first set of corrections in the replacement dictionary was derived directly from the **OpenStreetMap dataset** itself.

One way to address the lack of an existing dictionary is to construct a lexicon directly from the OSM database for **Brazil and other Portuguese-speaking countries**. In this case, the resulting substitution dictionary remains compatible with the **ODbL license**. It is important to note that this table (part of the normalization dictionary) **only corrects accentuation**. It does not correct other types of spelling errors, such as missing or extra letters.

After extracting the candidate words, all words with **more than one occurrence** were manually reviewed. Words with incorrect accentuation were removed.

Words that appeared **only once** were also excluded for two main reasons:

1. They represent a very large portion of the list (almost half of all entries).
2. Many of them are misspellings or difficult to verify reliably.

Even when a single-occurrence word appears to be correct, it is often more efficient to verify it during the **data import or mapping stage** rather than including it in the normalization dictionary.

Some edge cases may still result in substitutions that introduce incorrectly accented words. However, the objective of this process is to **minimize the amount of manual correction required later**.

### Additional sources

Later in the process, other compatible sources were identified. For example, **Wikidata** proved useful for improving and validating word corrections. Wikidata license is CC0 1.0 Universal (Creative Commons Zero), which is compatible with OSM. The source used to correct each word is in the dictionary itselt on Database: dictionary.replace_from_to

### Code

All operations related to the dictionary—such as assembling its components, applying additional inserts and updates, selecting candidate words for correction, and other related tasks—are implemented in:

`/src/sql/build_dictionary.sql`

This script is responsible for constructing the **final normalization dictionary**, which is then used to correct and standardize text values in the **CNEFE dataset**.


