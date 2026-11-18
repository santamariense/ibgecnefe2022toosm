#!/usr/bin/env python3

import os
import sys
import shutil


def get_project_dir():
    script_dir = os.path.dirname(
        os.path.abspath(__file__)
    )

    return os.path.dirname(
        script_dir
    )


def remove_output_folder(
    project_dir,
    cod_setor
):
    output_dir = os.path.join(
        project_dir,
        "output",
        cod_setor
    )

    if not os.path.exists(output_dir):
        print(
            "Nothing to remove:"
        )

        print(output_dir)

        return

    print(
        "\n========================================"
    )

    print(
        "REMOVING OUTPUT DIRECTORY"
    )

    print(
        "========================================\n"
    )

    print(
        f"Deleting folder:"
    )

    print(output_dir)

    shutil.rmtree(output_dir)

    print(
        "\nDONE."
    )


def main(cod_setor):
    project_dir = get_project_dir()

    remove_output_folder(
        project_dir,
        cod_setor
    )


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(
            "Usage: python3 clear_folder_and_subfolders.py cod_setor"
        )

        sys.exit(1)

    cod_setor = sys.argv[1]

    main(cod_setor)
