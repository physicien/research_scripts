#!/bin/bash

#SBATCH --job-name=CNT5_5-14_C100-D5d_x
#SBATCH --account=def-cotemich
#SBATCH --mail-type=END,FAIL          # Mail events (NONE,BEGIN,END,FAIL,ALL)
#SBATCH --mail-user=your_email@mail.com
##SBATCH --ntasks=20                   # cpus, if across several nodes
##SBATCH --mem-per-cpu=1G              # memory, if across several nodes
#SBATCH --nodes=1                     # nb of whole nodes
#SBATCH --ntasks-per-node=20          # cpus, if whole node
#SBATCH --mem=20G                     # memory, mem=0 for all memory of the node
##SBATCH --tmp=2000G                   # storage
#SBATCH --time=00-03:00		      # time (DD-HH:MM)
#SBATCH --output=%x_%j.log 	      # output .log file
##SBATCH --error=%x_%j.err             # error .err file
##SBATCH --signal=B:USR1@300           # send USR1 signal before the time limit

#######################################
# Job variables and settings:
orca_version=6.1.1
file=CNT5_5-14_C100-D5d
xyzdir=xyz
ibasis=
xyzfile=$file.xyz
storage=$SLURM_TMPDIR
method=XTB2
max_mem=750
charge=0
mult=1
usesolv=false
solvmodel=ALPB
solvent=Water

#######################################
# Files names
BASENAME=$SLURM_JOB_NAME
XTB_NAME=XTB_$BASENAME
BASHFCT=bash_functions.sh

#######################################
# Functions
source $BASHFCT

#######################################
#Create a local working directory for the ORCA calculation
LAUNCHDIR=$PWD;
XYZDIR=$LAUNCHDIR/$xyzdir/$ibasis
WORKDIR=$storage/$BASENAME"_"$SLURM_JOB_ID
mkdir -p $WORKDIR

#Copy the input file and the script to the local working directory
cp $XYZDIR/$xyzfile $WORKDIR/$xyzfile
cp "$(readlink -f $0)" "$WORKDIR"
cp $LAUNCHDIR/$BASHFCT $WORKDIR

cd $WORKDIR

#######################################
# Setup of the ORCA implicit solvation keyword
usesolv_setup $usesolv $solvmodel $solvent

#Create the thermostatistics input file
#
# --bhess is the single-point Hessian: it applies a biasing potential, built
# from the RMSD to the input structure, that creates an artificial minimum
# there. That is what makes the run legitimate on a geometry which is not a
# stationary point at this level, which is the usual case when the structure
# comes from a higher level, or from a constrained or partial optimisation.
# Without it the spurious imaginary modes ruin the entropy. See Bursch et al.
# 2022, Angew. Chem. Int. Ed. 61, e202205735 section 3.2, and Spicher &
# Grimme, JCTC 2021, 17.
#
# ibasis names the level the geometry came from and is only part of the path,
# nothing is recomputed with it. Leave it empty for a flat xyz directory.
cat << EOF > $XTB_NAME.inp
! $method NUMFREQ $solv
# Semiempirical method:   $method
# Basis:                  $ibasis
%maxcore $max_mem
%pal nprocs $SLURM_NTASKS
end
%base "$XTB_NAME"
%xtb
      XTBINPUTSTRING  "--bhess"
end
*xyzfile $charge $mult $xyzfile
EOF

#######################################
#               OUTPUT                #
#######################################
di=$(time_now)
print_start $di

#Start ORCA
load_orca $orca_version

section_title "INPUT"
print_inp "Slurm Job ID" $SLURM_JOB_ID
print_inp "Slurm Ntasks" $SLURM_NTASKS
print_inp "ORCA version" $orca_version
print_inp "XYZ file" $xyzfile
print_inp "Geometry level" $ibasis
print_inp "Semiempirical method" $method
print_inp "Charge" $charge
print_inp "Multiplicity" $mult
print_inp "Use solvation" $usesolv
print_inp "Solvent" $solvent
printf "\n"

run_orca $XTB_NAME "XTB CALCULATION" "Thermostatistical corrections"
print_xtb_output $XTB_NAME

df=$(time_now)
print_end $di $df

#Move the files to the local working directory
mv $LAUNCHDIR/$BASENAME"_"$SLURM_JOB_ID.log $WORKDIR
#mv $LAUNCHDIR/$BASENAME"_"$SLURM_JOB_ID.err $WORKDIR
mv $WORKDIR $LAUNCHDIR
