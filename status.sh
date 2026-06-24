#!/usr/bin/env bash
# Show any running Stirling-PDF tasks and their URLs.
set -euo pipefail

STACK_NAME="${STACK_NAME:-stirling-pdf}"
REGION="${AWS_REGION:-af-south-1}"

CLUSTER="$(aws cloudformation describe-stacks \
  --region "$REGION" --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs[?OutputKey=='ClusterName'].OutputValue" --output text)"
PORT="$(aws cloudformation describe-stacks \
  --region "$REGION" --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs[?OutputKey=='ContainerPort'].OutputValue" --output text)"

if [[ -z "$CLUSTER" || "$CLUSTER" == "None" ]]; then
  echo "ERROR: stack '$STACK_NAME' not found in $REGION." >&2
  exit 1
fi

mapfile -t TASKS < <(aws ecs list-tasks --region "$REGION" --cluster "$CLUSTER" \
  --query "taskArns[]" --output text | tr '\t' '\n')

if [[ ${#TASKS[@]} -eq 0 || -z "${TASKS[0]:-}" ]]; then
  echo "No running tasks (idle, \$0 compute cost)."
  exit 0
fi

for t in "${TASKS[@]}"; do
  STATUS="$(aws ecs describe-tasks --region "$REGION" --cluster "$CLUSTER" --tasks "$t" \
    --query "tasks[0].lastStatus" --output text)"
  ENI_ID="$(aws ecs describe-tasks --region "$REGION" --cluster "$CLUSTER" --tasks "$t" \
    --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value" --output text)"
  IP="n/a"
  if [[ -n "$ENI_ID" && "$ENI_ID" != "None" ]]; then
    IP="$(aws ec2 describe-network-interfaces --region "$REGION" \
      --network-interface-ids "$ENI_ID" \
      --query "NetworkInterfaces[0].Association.PublicIp" --output text)"
  fi
  echo "Task ${t##*/}  [$STATUS]  ->  http://${IP}:${PORT}"
done
