# -*- coding: utf-8 -*-
"""
Parser for the matrices exported by beDeft.

Handles single-column format files containing dimension headers and float values
written in Fortran double precision notation (using 'D' for exponents).
"""

import re

import numpy as np


class ParsedMatrix:
    """
    Parse a file containing a matrix organized in a single column.

    The file must contain the dimensions M and N on its first line,
    followed by the numerical values.

    Parameters
    ----------
    path : str or pathlib.Path
        Path of the file to be parsed.

    Attributes
    ----------
    matrix : numpy.ndarray
        Two-dimensional array of shape (M, N) containing the extracted matrix.
    """

    def __init__(self, path):
        self.matrix = self.read_data(path)

    def read_data(self, path):
        """
        Read the file and return the matrix as a numpy array.

        Parameters
        ----------
        path : str or pathlib.Path
            Path of the file to be parsed.

        Returns
        -------
        matrix : numpy.ndarray
            Array of shape (M, N) containing the matrix extracted from the file.

        Raises
        ------
        ValueError
            If a data line does not match the expected scientific format.
        IndexError
            If the first line does not contain enough elements for dimensions.
        """
        data_list = []
        # Match Fortran floats like ' -1.23456789D+02' or ' 0.123D-01'
        pattern_line = re.compile(r"^\s*([+-]?\d+\.\d+)[Dd]([+-]\d+)\s*$")

        # Read the file
        with open(path, "r", encoding="utf-8") as f:
            lines = [line.strip() for line in f if line.strip()]

        if not lines:
            raise ValueError(f"The file {path} is empty.")

        # Extract dimensions from the first line
        mn = lines[0].split()
        if len(mn) < 2:
            raise IndexError("First line must contain both M and N dimensions.")

        m = int(mn[0])
        n = int(mn[1])

        # Extract numerical data from subsequent lines
        for line in lines[1:]:
            match = pattern_line.match(line)
            if not match:
                raise ValueError(
                    f"Line does not match expected float format: '{line}'"
                )
            # Reconstruct Python scientific notation: base + 'E' + exponent
            val_str = f"{match.group(1)}E{match.group(2)}"
            data_list.append(float(val_str))

        # Convert to numpy array and reshape
        matrix = np.array(data_list).reshape(m, n)
        return matrix

