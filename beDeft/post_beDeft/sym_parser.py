# -*- coding: utf-8 -*-
"""
Parser for the vibrational symmetries exported by ORCA.
"""

import re

import numpy as np


class ParsedSym:
    """
    Parse a file containing vibrational modes and their symmetry labels.

    Extracts the degeneracy/dimension and irreducible representation labels
    from the 'VIBRATIONAL FREQUENCIES' section of an ORCA output file.

    Parameters
    ----------
    path : str or pathlib.Path
        Path of the ORCA output file to be parsed.

    Attributes
    ----------
    data : tuple of numpy.ndarray
        A tuple (symmetries_idx, symmetry_labels) extracted from the file.
    """

    def __init__(self, path):
        self.data = self.read_data(path)

    def read_data(self, path):
        """
        Read the file and return the symmetry data as numpy arrays.

        Parameters
        ----------
        path : str or pathlib.Path
            Path of the file to be parsed.

        Returns
        -------
        sym_idx : numpy.ndarray
            1D array of integers representing the symmetry block or dimension.
        sym_labels : numpy.ndarray
            1D array of strings representing the irreducible representations.
        """
        data_list1 = []
        data_list2 = []

        # Matches lines like: "   6:   450.12 cm**-1   1-Ag"
        pattern_line = re.compile(
            r"^\s+\d+:\s+\d+\.\d{2}\s+cm\*{2}-1\s+(\d+)-(\S+)"
        )

        # Read the file
        with open(path, "r", encoding="utf-8") as f:
            lines = [line.rstrip() for line in f]

        # Extract data from each line
        parse = False
        for line in lines:
            if line.startswith("VIBRATIONAL FREQUENCIES"):
                parse = True
            elif line.startswith("NORMAL MODES"):
                break
            elif parse:
                match = pattern_line.match(line)
                if match:
                    data_list1.append(int(match.group(1)))
                    data_list2.append(str(match.group(2)))

        # Convert directly to 1D numpy arrays
        sym_idx = np.array(data_list1, dtype=int)
        sym_labels = np.array(data_list2, dtype=str)

        return sym_idx, sym_labels

