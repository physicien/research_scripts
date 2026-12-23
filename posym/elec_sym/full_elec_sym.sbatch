#!/bin/bash

#SBATCH --job-name=full_elec_sym
#SBATCH --array=0-4
#SBATCH --account=rrg-cotemich-ac
#SBATCH --mail-type=END,FAIL          # Mail events (NONE,BEGIN,END,FAIL,ALL)
#SBATCH --mail-user=your_email@mail.com
#SBATCH --ntasks=1                    # cpus, if across several nodes
#SBATCH --mem-per-cpu=4G              # memory, if across several nodes
#SBATCH --time=00-03:00               # time (DD-HH:MM)
#SBATCH --output=%x_%a_%A.log         # output .log file

#######################################
# Job variables and settings:
# molecule:last orbital (0-based). The last orbital is the 10th empty one,
# extended to the end of its degenerate set.
runs=(c60-Ih:193 c70-D5h:219 c80-D5d:250 c90-D5h:280 c100-D5d:309)
run=${runs[$SLURM_ARRAY_TASK_ID]}
mol=${run%%:*}
last=${run##*:}
group=${mol##*-}
name="$mol"_p_full
basis=def2-SVP
version=1.3.3                         # posym version, checked below
outdir=results/$basis

# Name the job after the molecule, all the tasks of an array share one name
scontrol update JobId=$SLURM_JOB_ID JobName=$name

#######################################
# Setup of the modules
module load scipy-stack
source /lustre09/project/6004866/$USER/virtualenv/SYM_ENV/bin/activate
python -c "import importlib.metadata as m, sys; \
  sys.exit(m.version('posym') != '$version')" || exit 1

#######################################
# Symmetry of the orbitals 0 to $last
mkdir -p $outdir
time python -u elec_sym.py data/$basis/OPT_${mol}_f.fch -gr $group \
  -orb0 0 -orb1 $last > $outdir/${mol^}.out
rc=$?                                 # keep the status for Slurm

#######################################
# Name the log file after the molecule
log=full_elec_sym_"$SLURM_ARRAY_TASK_ID"_$SLURM_ARRAY_JOB_ID.log
mv $SLURM_SUBMIT_DIR/$log \
  $SLURM_SUBMIT_DIR/"$name"_$SLURM_ARRAY_JOB_ID.log
exit $rc
