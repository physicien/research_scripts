#!/bin/bash

#SBATCH --job-name=BN-BDPA_dimer_1_q
#SBATCH --account=rrg-cotemich-ac
#SBATCH --mail-type=END,FAIL          # Mail events (NONE,BEGIN,END,FAIL,ALL)
#SBATCH --mail-user=your_email@mail.com
##SBATCH --ntasks=64                   # cpus, if across several nodes
##SBATCH --mem-per-cpu=4G              # memory, if across several nodes
#SBATCH --nodes=1                     # nb of whole nodes
#SBATCH --ntasks-per-node=64          # cpus, if whole node
#SBATCH --mem=256G                    # memory, mem=0 for all memory of the node
##SBATCH --tmp=2000G                   # storage
#SBATCH --time=00-12:00		      # time (DD-HH:MM)
#SBATCH --output=%x_%j.log 	      # output .log file
##SBATCH --error=%x_%j.err             # error .err file
##SBATCH --signal=B:USR1@300           # send USR1 signal before the time limit

#######################################
# Job variables and settings:
orca_version=6.1.1
file=BN-BDPA_dimer_1
xyzdir=xyz/QMMM        # def2-TZVPP pass; use xyz/QMMM/initial_geo for def2-SVP
xyzfile=$file.xyz
storage=$SLURM_TMPDIR
dft_func=B3LYP/G
disp=D4
basis=def2-SVP
qmmm="QM/XTB"
qm_atoms="432:539"
# ActiveAtoms freezes every atom outside the listed range, which is the
# production protocol (host held fixed, guests free). Leave active_atoms
# empty to relax all atoms, as was done for the short-tube fragments.
active_atoms=$qm_atoms
max_mem=3000
grid=DefGrid3
scf=TightSCF
opt=TightOpt
dthresh=0.01
charge=0
mult=1
solvent=

#######################################
# Files names
BASENAME=$SLURM_JOB_NAME
OPT_NAME=OPT_$BASENAME
BASHFCT=bash_functions.sh

#######################################
# Functions
source $BASHFCT

#######################################
#Create a local working directory for the ORCA calculation
LAUNCHDIR=$PWD;
XYZDIR=$LAUNCHDIR/$xyzdir
WORKDIR=$storage/$BASENAME"_"$SLURM_JOB_ID
mkdir -p $WORKDIR

#Copy the input file and the script to the local working directory
cp $XYZDIR/$xyzfile $WORKDIR/$xyzfile
cp "$(readlink -f $0)" "$WORKDIR"
cp $LAUNCHDIR/$BASHFCT $WORKDIR

cd $WORKDIR

#######################################
#CPCM settings 
if [ -n "$solvent" ]; then
  cpcm="CPCM($solvent)"
fi

# Setup of the ORCA QM/QM2 atom selection. The whole block is assembled
# here so that no empty line is emitted inside %qmmm when all atoms are
# free.
qmmm_block="  QMAtoms     {$qm_atoms} end"
if [ -n "$active_atoms" ]; then
  qmmm_block="$qmmm_block
  ActiveAtoms {$active_atoms} end"
fi

#Create the geometry optimization input file
cat << EOF > $OPT_NAME.inp
! $qmmm $dft_func $basis $disp $grid $opt $scf PrintGap $cpcm
# DFT functional:   $dft_func
# Basis:            $basis
%maxcore $max_mem
%pal nprocs $SLURM_NTASKS
end
%base "$OPT_NAME"
%qmmm
$qmmm_block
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
print_inp "Multiscale implementation" $qmmm
print_inp "QM atoms" $qm_atoms
print_inp "Active atoms" "${active_atoms:-all}"
print_inp "DFT functional" $dft_func
print_inp "Dispersion correction" $disp
print_inp "Basis set" $basis
print_inp "Grid" $grid
print_inp "SCF level" $scf
print_inp "Opt level" $opt
print_inp "Degeneracy threshold" $dthresh
print_inp "Charge" $charge
print_inp "Multiplicity" $mult
print_inp "Solvent" $solvent
print_inp "Use Symmetry" $usesym
printf "\n"

run_orca $OPT_NAME "GEOMETRY OPTIMIZATION" "Geometry optimization"
print_opt_output $OPT_NAME $dthresh $disp

df=$(time_now)
print_end $di $df

#Move the files to the local working directory 
mv $LAUNCHDIR/$BASENAME"_"$SLURM_JOB_ID.log $WORKDIR
#mv $LAUNCHDIR/$BASENAME"_"$SLURM_JOB_ID.err $WORKDIR
mv $WORKDIR $LAUNCHDIR
