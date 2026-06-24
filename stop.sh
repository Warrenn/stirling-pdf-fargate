#!/usr/bin/env bash
# Stop all running Stirling-PDF tasks (returns you to $0 compute cost).
set -euo pipefail

STACK_NAME="${STACK_NAME:-stirling-pdf}"
REGION="${AWS_REGION:-af-south-1}"

CLUSTER="$(aws cloudformation describe-stacks \
  --region "$REGION" --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs[?OutputKey=='ClusterName'].OutputValue" --output text)"

if [[ -z "$CLUSTER" || "$CLUSTER" == "None" ]]; then
  echo "ERROR: stack '$STACK_NAME' not found in $REGION." >&2
  exit 1
fi

mapfile -t TASKS < <(aws ecs list-tasks --region "$REGION" --cluster "$CLUSTER" \
  --query "taskArns[]" --output text | tr '\t' '\n')

if [[ ${#TASKS[@]} -eq 0 || -z "${TASKS[0]:-}" ]]; then
  echo "No running tasks. Already at $0 compute cost."
  exit 0
fi

for t in "${TASKS[@]}"; do
  echo "Stopping $t ..."
  aws ecs stop-task --region "$REGION" --cluster "$CLUSTER" --task "$t" \
    --query "task.taskArn" --output text >/dev/null
done

echo "Stopped ${#TASKS[@]} task(s)."
