#!/bin/bash

#SBATCH --job-name=mode_sym
#SBATCH --array=0-12
#SBATCH --account=rrg-cotemich-ac
#SBATCH --mail-type=END,FAIL          # Mail events (NONE,BEGIN,END,FAIL,ALL)
#SBATCH --mail-user=your_email@mail.com
#SBATCH --ntasks=1                    # cpus, if across several nodes
#SBATCH --mem-per-cpu=8G              # memory, if across several nodes
#SBATCH --time=00-02:00               # time (DD-HH:MM)
#SBATCH --output=%x_%a_%A.log        # output .log file

#######################################
# Job variables and settings:
runs=(
  def2-SVP:c60-Ih    def2-SVP:c70-D5h    def2-SVP:c80-D5d
  def2-SVP:c90-D5h   def2-SVP:c100-D5d
  def2-TZVP:c60-Ih   def2-TZVP:c70-D5h   def2-TZVP:c80-D5d
  def2-TZVP:c90-D5h  def2-TZVP:c100-D5d
  def2-TZVPP:c60-Ih  def2-TZVPP:c90-D5h  def2-TZVPP:c100-D5d
)
run=${runs[$SLURM_ARRAY_TASK_ID]}
basis=${run%%:*}
mol=${run##*:}
group=${mol##*-}
name="$mol"_nu_$basis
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
# Symmetry of the normal modes
mkdir -p $outdir
time python mode_sym.py data/$basis/FRQ_${mol}_f.hess -gr $group \
  > $outdir/${mol^}.out
rc=$?                                 # keep the status for Slurm

#######################################
# Name the log file after the molecule
log=mode_sym_"$SLURM_ARRAY_TASK_ID"_$SLURM_ARRAY_JOB_ID.log
mv $SLURM_SUBMIT_DIR/$log \
  $SLURM_SUBMIT_DIR/"$name"_$SLURM_ARRAY_JOB_ID.log
exit $rc
