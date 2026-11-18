#!/usr/bin/env python3

import os
import sys
import gzip
import shutil


SKIP_EXTENSIONS = [
    ".gz"
]


def compress_file(file_path):
    if file_path.endswith(".gz"):
        return

    gz_path = file_path + ".gz"

    try:
        with open(file_path, "rb") as f_in:
            with gzip.open(
                gz_path,
                "wb",
                compresslevel=9
            ) as f_out:
                shutil.copyfileobj(
                    f_in,
                    f_out
                )

        os.remove(file_path)

        print(
            f"COMPRESSED: "
            f"{file_path}"
        )

    except Exception as e:
        print(
            f"ERROR compressing "
            f"{file_path}"
        )

        print(e)


def compress_output_folder(
    output_dir
):
    for root, dirs, files in os.walk(
        output_dir
    ):
        for file in files:
            path = os.path.join(
                root,
                file
            )

            if any(
                file.endswith(ext)
                for ext in SKIP_EXTENSIONS
            ):
                continue

            compress_file(path)


def main():
    if len(sys.argv) != 2:
        print(
            "Usage: python3 "
            "gzip_all_files.py "
            "cod_setor"
        )

        sys.exit(1)

    cod_setor = sys.argv[1]

    output_dir = os.path.join(
        "output",
        cod_setor
    )

    if not os.path.exists(
        output_dir
    ):
        print(
            f"ERROR: Output folder not found: "
            f"{output_dir}"
        )

        sys.exit(1)

    compress_output_folder(
        output_dir
    )

    print(
        "\nCompression completed."
    )


if __name__ == "__main__":
    main()
