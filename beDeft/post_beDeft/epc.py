# -*- coding: utf-8 -*-
"""
Calculation of electron-phonon coupling (EPC) parameters.
Uses beDeft and ORCA output files.
"""

import logging
from pathlib import Path
import cclib
import numpy as np
from mat_parser import ParsedMatrix
from sym_parser import ParsedSym

# Logger configuration
logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")

# GLOBAL CONSTANTES
MOLECULE = "c60-Ih"
#MOLECULE = "c90-D5h"
#MOLECULE = "c100-D5d"

# File paths management
BASE_DIR = Path(__file__).parent if "__file__" in locals() else Path(".")
FILENAME = BASE_DIR / ".." / "FRQ_orca" / f"FRQ_{MOLECULE}_f.out"
DATA_DIR = BASE_DIR / "data" / MOLECULE

# Conversion factors
CM1_TO_HARTREE = 4.55633e-6
HARTREE_TO_EV = 27.211386245981
EV_TO_MEV = 1000

# Parsing data from ORCA and beDeft
try:
    frqfile = cclib.parser.ccopen(str(FILENAME))
    moldata = frqfile.parse()
    freqs_cm1 = moldata.vibfreqs
    symmetries = ParsedSym(str(FILENAME))
    sym1, sym2 = symmetries.data
except Exception as e:
    logging.error(f"Unable to load {e}")
    raise


def g_nu_meV(matrix_path: Path, mode_idx: int, freq_cm1: float):
    """
    Takes the raw matrix from beDeft, applies the conversion factors from
    atomic units to meV, and integrates the degeneracy of the treated
    vibrational mode.

    Parameters
    ----------
    matrix_path : pathlib.Path
        Absolute or relative path to the coupling matrix file.
    mode_idx : int
        Index of the calculated vibrational mode.
    freq_cm1 : float
        Frequency of the mode in cm-1.

    Returns
    -------
    g_meV : float
        EPC parameter for the selected mode, expressed in meV.
    mat_g_meV : numpy.ndarray
        Complete matrix of pairwise state coupling constants for this
        mode, expressed in meV.

    Raises
    ------
    FileNotFoundError
        If the file specified by `matrix_path` does not exist.
    ValueError
        If the matrix read is empty or if the provided frequency is zero.
    """
    if freq_cm1 == 0:
        raise ValueError("The frequency of the mode cannot be zero.")

    # Frequency from ORCA
    omega_au = freq_cm1 * CM1_TO_HARTREE

    # Matrix from beDeft
    g_beDeft = ParsedMatrix(str(matrix_path))
    g_matrix = g_beDeft.matrix

    # Making g_mn,\nu dimensionless
    #dimless_factor = np.sqrt(1 / (2 * omega_au**3 ))
    #g_dimless = dimless_factor * g_matrix
    
    # Degeneracy (nb of matrix element of the pseudo-degenerate Block state)
    g2 = g_matrix.size
    if g2 == 0:
        raise ValueError(f"The matrix read from {matrix_path} is empty.")

    # Vectorized calculation of the squared matrix
    g_matrix_sq = g_matrix**2

    # Calculation of the common conversion factor
    conversion_factor = (2 / (g2 * omega_au)) * HARTREE_TO_EV * EV_TO_MEV

    mat_g_meV = g_matrix_sq * conversion_factor
    g_meV = np.sum(g_matrix_sq) * conversion_factor

    return g_meV, mat_g_meV


# Initialization of the accumulators
g_meV_tot = 0.0
mat_tot = None

print(f"Molecule: {MOLECULE}")

# Main iteration
for imode, frq in enumerate(freqs_cm1):
    # Security to prevent index overflows (IndexError)
    if imode + 6 >= len(sym1) or imode + 6 >= len(sym2):
        logging.warning(
            f"Mode {imode}: Symmetry data missing "
            f"(index {imode+6} out of bounds)."
        )
        continue

    s1 = sym1[imode + 6]
    s2 = sym2[imode + 6]
    gpath = DATA_DIR / f"g_{imode:03d}.out"

    # Check for file existence before calculation
    if not gpath.exists():
        print(f"Mode {imode:3d}: File {gpath.name} not found -> NaN")
        continue

    try:
        epc, mat = g_nu_meV(gpath, imode, frq)

        # Initialization of total matrix at first valid mode found
        if mat_tot is None:
            mat_tot = np.zeros_like(mat)

        print(f"Mode {imode:3d}: {frq:10.2f} cm**-1 {epc:10.4f} {s1:6d}-{s2:s}")
        with np.printoptions(precision=4, suppress=True):
            print(mat)

        g_meV_tot += epc
        mat_tot += mat

    except Exception as e:
        logging.debug(f"Error processing mode {imode}: {e}")
        print(f"Mode {imode:3d}: Calculation error -> NaN")

# Displaying the global results
print("\n" + "=" * 40)
print(f"Total EPC parameter: {g_meV_tot:4.4f} meV")
print("=" * 40)

if mat_tot is not None:
    print("Total EPC matrix:")
    with np.printoptions(precision=4, suppress=True):
        print(mat_tot)
else:
    print("No valid matrix could be accumulated.")

