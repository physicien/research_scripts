# -*- coding: utf-8 -*-
"""
Calculation of electron-phonon coupling (EPC) parameters.
Uses beDeft and ORCA output files.

Usage: python epc.py c70-D5h
"""

import argparse
import logging
import re
from pathlib import Path
import cclib
import numpy as np
from mat_parser import ParsedMatrix
from sym_parser import ParsedSym

# Logger configuration
logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")

# Create parser
parser = argparse.ArgumentParser(description="Total EPC of a molecule")
parser.add_argument("molecule",
                    type=str,
                    help="name of the molecule, e.g. c70-D5h"
                    )

# GLOBAL CONSTANTES
MOLECULE = parser.parse_args().molecule

# Irreps of the modes that can couple the conduction orbitals of each molecule:
# those contained in the product of the irreps of two of these orbitals. Within
# one degenerate set, only the symmetric part of the product counts, as g_mn is
# symmetric. Only valid for the orbitals listed here, so any change of ncond
# requires a new list.
ALLOWED_IRREPS = {
    # T1u
    "c60-Ih": {"Ag", "Hg"},
    # E1'', A1'', A1'
    "c70-D5h": {"A1'", "A1''", "E1'", "E1''", "E2'"},
    # A1g
    "c80-D5d": {"A1g"},
    # A2'', E1'
    "c90-D5h": {"A1'", "E1''", "E2'"},
    # A1u, E1g, A1g, E1u
    "c100-D5d": {"A1g", "A1u", "A2u", "E1g", "E1u", "E2g", "E2u"},
}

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


def irrep(label: str) -> str:
    """
    Irrep of an ORCA symmetry label, without the component index and with the
    double prime written as two single ones: E1"(0) becomes E1''.
    """
    return re.sub(r"\(\d+\)$", "", label).replace('"', "''")


def print_missing(missing: dict, molecule: str):
    """
    Report the modes left out of the total EPC.

    Parameters
    ----------
    missing : dict
        Irrep of each mode without a valid matrix, keyed by mode index. None
        if the irrep is unknown.
    molecule : str
        Name of the molecule, used to find which irreps can couple.
    """
    if not missing:
        print("No missing mode.")
        return

    allowed = ALLOWED_IRREPS.get(molecule)
    if allowed is None:
        print(f"WARNING: {molecule} is not in ALLOWED_IRREPS, so the modes that"
              " are zero by symmetry are unknown.")
        needed = list(missing)
    else:
        needed = [i for i, s in missing.items() if s is None or s in allowed]
        print(f"Missing modes, zero by symmetry: {len(missing) - len(needed)}")

    if needed:
        print(f"WARNING: {len(needed)} modes are missing, the total may be too"
              " low:")
        print(", ".join(str(i) for i in needed))


# Initialization of the accumulators
g_meV_tot = 0.0
mat_tot = None
missing = {}

print(f"Molecule: {MOLECULE}")

# Main iteration
for imode, frq in enumerate(freqs_cm1):
    # Security to prevent index overflows (IndexError)
    if imode + 6 >= len(sym1) or imode + 6 >= len(sym2):
        logging.warning(
            f"Mode {imode}: Symmetry data missing "
            f"(index {imode+6} out of bounds)."
        )
        missing[imode] = None
        continue

    s1 = sym1[imode + 6]
    s2 = sym2[imode + 6]
    gpath = DATA_DIR / f"g_{imode:03d}.out"

    # Check for file existence before calculation
    if not gpath.exists():
        print(f"Mode {imode:3d}: File {gpath.name} not found -> NaN")
        missing[imode] = irrep(s2)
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
        missing[imode] = irrep(s2)

# Displaying the global results
print("\n" + "=" * 40)
print(f"Total EPC parameter: {g_meV_tot:4.4f} meV")
print_missing(missing, MOLECULE)
print("=" * 40)

if mat_tot is not None:
    print("Total EPC matrix:")
    with np.printoptions(precision=4, suppress=True):
        print(mat_tot)
else:
    print("No valid matrix could be accumulated.")

