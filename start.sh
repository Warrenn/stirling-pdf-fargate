#!/usr/bin/env bash
# Launch a Stirling-PDF task on demand and print its URL.
# Costs nothing until run; stop it with ./stop.sh when finished.
set -euo pipefail

STACK_NAME="${STACK_NAME:-stirling-pdf}"
REGION="${AWS_REGION:-af-south-1}"

get_output() {
  aws cloudformation describe-stacks \
    --region "$REGION" --stack-name "$STACK_NAME" \
    --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue" --output text
}

CLUSTER="$(get_output ClusterName)"
TASKDEF="$(get_output TaskDefinitionArn)"
SUBNET="$(get_output SubnetId)"
SG="$(get_output SecurityGroupId)"
PORT="$(get_output ContainerPort)"

if [[ -z "$CLUSTER" || "$CLUSTER" == "None" ]]; then
  echo "ERROR: stack '$STACK_NAME' not found in $REGION. Run ./deploy.sh first." >&2
  exit 1
fi

echo "Launching task in cluster '$CLUSTER' ..."
TASK_ARN="$(aws ecs run-task \
  --region "$REGION" \
  --cluster "$CLUSTER" \
  --task-definition "$TASKDEF" \
  --launch-type FARGATE \
  --count 1 \
  --network-configuration "awsvpcConfiguration={subnets=[$SUBNET],securityGroups=[$SG],assignPublicIp=ENABLED}" \
  --query "tasks[0].taskArn" --output text)"

if [[ -z "$TASK_ARN" || "$TASK_ARN" == "None" ]]; then
  echo "ERROR: failed to launch task." >&2
  exit 1
fi

echo "Task $TASK_ARN starting. Waiting for it to run ..."
aws ecs wait tasks-running --region "$REGION" --cluster "$CLUSTER" --tasks "$TASK_ARN"

ENI_ID="$(aws ecs describe-tasks \
  --region "$REGION" --cluster "$CLUSTER" --tasks "$TASK_ARN" \
  --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value" \
  --output text)"

PUBLIC_IP="$(aws ec2 describe-network-interfaces \
  --region "$REGION" --network-interface-ids "$ENI_ID" \
  --query "NetworkInterfaces[0].Association.PublicIp" --output text)"

echo
echo "================================================================"
echo "  Stirling-PDF is starting up (give the app ~30-60s to boot)."
echo "  URL:  http://${PUBLIC_IP}:${PORT}"
echo
echo "  Stop it when done:  ./stop.sh"
echo "================================================================"
