#!/bin/bash

#SBATCH --job-name=BDPA_dimer_LR_09_bs
#SBATCH --account=rrg-cotemich-ac
#SBATCH --mail-type=END,FAIL          # Mail events (NONE,BEGIN,END,FAIL,ALL)
#SBATCH --mail-user=your_email@mail.com
##SBATCH --ntasks=64                   # cpus, if across several nodes
##SBATCH --mem-per-cpu=4G              # memory, if across several nodes
#SBATCH --nodes=1                     # nb of whole nodes
#SBATCH --ntasks-per-node=80          # cpus, if whole node
#SBATCH --mem=320G                    # memory, mem=0 for all memory of the node
##SBATCH --tmp=2000G                   # storage
#SBATCH --time=00-03:00		      # time (DD-HH:MM)
#SBATCH --output=%x_%j.log 	      # output .log file
##SBATCH --error=%x_%j.err             # error .err file
##SBATCH --signal=B:USR1@300           # send USR1 signal before the time limit

#######################################
# Job variables and settings:
orca_version=6.1.1
file=BDPA_dimer_LR_09
xyzdir=xyz             # vacuum BS; use xyz/QMMM for the confined Stage 4
xyzfile=$file.xyz
mofile=$file.gbw
storage=$SLURM_TMPDIR
dft_func=B3LYP/G
disp=D4
basis=def2-TZVPP
ibasis=def2-TZVPP
max_mem=3000
grid=DefGrid3
scf=TightSCF
dthresh=0.01
charge=0
mult=1
solvent=
usesym=false
NA=1
NB=1

#######################################
# Files names
BASENAME=$SLURM_JOB_NAME
SYM_NAME=SYM_$BASENAME
BS_NAME=BS_$BASENAME
BASHFCT=bash_functions.sh

#######################################
# Functions
source $BASHFCT

#######################################
#Create a local working directory for the ORCA calculation
LAUNCHDIR=$PWD;
XYZDIR=$LAUNCHDIR/$xyzdir/$ibasis
MODIR=$XYZDIR/MO
WORKDIR=$storage/$BASENAME"_"$SLURM_JOB_ID
mkdir -p $WORKDIR

#Copy the input file and the script to the local working directory
cp $XYZDIR/$xyzfile $WORKDIR/$xyzfile
cp $MODIR/$mofile $WORKDIR/$mofile
cp "$(readlink -f $0)" "$WORKDIR"
cp $LAUNCHDIR/$BASHFCT $WORKDIR

cd $WORKDIR

#######################################
#Create the symetrization input file
cat << EOF > $SYM_NAME.inp
! $dft_func $basis NoIter XYZfile
# DFT functional:   $dft_func
# Basis:            $basis
%pal nprocs $(sym_nprocs $SLURM_NTASKS)
end
%base "$SYM_NAME"
%sym SymThresh 1.0e-2
end
*xyzfile $charge $mult $xyzfile
EOF

# Setup of the ORCA Sym block
usesym_simple_setup $usesym

#CPCM settings 
if [ -n "$solvent" ]; then
  cpcm="CPCM($solvent)"
fi

#Create the ground state calculation input file
cat << EOF > $BS_NAME.inp
! $dft_func $basis $disp $grid $sym $scf $cpcm
# DFT functional:   $dft_func
# Basis:            $basis
%maxcore $max_mem
%pal nprocs $SLURM_NTASKS
end
%base "$BS_NAME"
$sym_block
%scf
      Guess         MORead
      MOInp         "$mofile"
      BrokenSym     $NA,$NB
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
print_inp "DFT functional" $dft_func
print_inp "Dispersion correction" $disp
print_inp "Basis set" $basis
print_inp "Grid" $grid
print_inp "SCF level" $scf
print_inp "Degeneracy threshold" $dthresh
print_inp "Charge" $charge
print_inp "Multiplicity" $mult
print_inp "Solvent" $solvent
print_inp "Use Symmetry" $usesym
printf "\n"

if $usesym; then
  run_orca $SYM_NAME "SYMMETRIZATION" "Symmetrization of the structure"
  print_sym_output $SYM_NAME
fi

run_orca $BS_NAME "MAGNETIC PROPERTIES" "Broken-symmetry calculation"
print_gs_output $BS_NAME $dthresh $disp

df=$(time_now)
print_end $di $df

#Move the files to the local working directory 
mv $LAUNCHDIR/$BASENAME"_"$SLURM_JOB_ID.log $WORKDIR
#mv $LAUNCHDIR/$BASENAME"_"$SLURM_JOB_ID.err $WORKDIR
mv $WORKDIR $LAUNCHDIR
