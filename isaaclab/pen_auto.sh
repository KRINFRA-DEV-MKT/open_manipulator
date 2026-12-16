#!/usr/bin/env bash
# Run each stage from the repository root. Keep candidates private until reviewed.
set -euo pipefail
cd "$(dirname "$0")/.."
work=isaaclab/agents/${RUN_ID:-pen_auto}
mkdir -p "$work"
sim=./isaaclab/run.sh
vla=./vla/run.sh
case "${1:-all}" in
  expert)
    "$sim" expert --dataset "$work/pen.hdf5" --episodes 16 --grasp_z 0.0095 \
      --gripper_profile precision --contact_profile robust --position_jitter 0.004 \
      --yaw_jitter 0.04 --seed 43 --audit_contacts --viz none ;;
  il)
    "$sim" train --dataset "$work/pen.hdf5" --allow_scripted_data \
      --policy chunk --chunk_size 256 --execute_steps 256 --episode_start_only \
      --history 3 --image_size 128 --epochs 1500 --batch_size 16 --validation_fraction 0.25 \
      --seed 42 --joint_noise_std 0.003 --velocity_noise_std 0.01 --cache_images --output "$work/il" ;;
  policy)
    "$sim" policy --checkpoint "$work/il/best.pt" --episodes 5 --seed 3000 \
      --viz none --report "$work/il_eval.json" ;;
  rl)
    "$sim" rl --bc_checkpoint "$work/il/best.pt" --output "$work/rl" \
      --iterations 8 --rollout_steps 256 --ppo_epochs 4 --batch_size 64 \
      --reset_mode home --episode_seconds 10 --eval_interval 4 --eval_episodes 2 \
      --eval_seed 1000 --no-initial_eval --no-randomize_physics --seed 44 \
      --residual_scale .003 .003 .003 .003 .003 .003 --viz none ;;
  eval)
    "$sim" rl --mode evaluate --checkpoint "$work/rl/best.pt" --eval_episodes 5 \
      --eval_seed 2000 --eval_reset home --viz none --output "$work/paired.json" ;;
  convert)
    bash vla/setup.sh
    "$vla" convert --dataset "$work/pen.hdf5" --validation_fraction 0.25 --seed 42 --output "$work/bundle" ;;
  vla)
    OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 "$vla" train --bundle "$work/bundle" --output "$work/vla" --steps 1000 \
      --batch_size 8 --validate_every 250 ;;
  sim)
    OMP_NUM_THREADS=1 "$vla" sim --bundle "$work/bundle" --checkpoint "$work/vla/best" \
      --max_steps 300 --replan_steps 5 --viz none --report "$work/vla_sim.json" ;;
  all)
    for stage in expert il policy rl eval convert vla sim; do
      bash isaaclab/pen_auto.sh "$stage"
    done ;;
  *) echo 'Expected expert, il, policy, rl, eval, convert, vla, sim or all' >&2; exit 2 ;;
esac
