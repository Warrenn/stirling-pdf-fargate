#!/usr/bin/env bash
# Deploy (or update) the Stirling-PDF Fargate stack.
# Auto-detects your current public IP and allows only that IP to reach the app.
# Re-run this script any time your public IP changes.
set -euo pipefail

STACK_NAME="${STACK_NAME:-stirling-pdf}"
REGION="${AWS_REGION:-af-south-1}"
TEMPLATE="$(dirname "$0")/stirling-pdf.yaml"

# Detect public IP (override by exporting MYIP=1.2.3.4)
MYIP="${MYIP:-$(curl -fsS https://checkip.amazonaws.com)}"
MYIP="${MYIP//[[:space:]]/}"
if [[ ! "$MYIP" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
  echo "ERROR: could not determine a valid public IP (got '$MYIP'). Set MYIP=x.x.x.x and retry." >&2
  exit 1
fi

echo "Deploying stack '$STACK_NAME' in $REGION, allowing IP $MYIP/32 ..."
aws cloudformation deploy \
  --region "$REGION" \
  --stack-name "$STACK_NAME" \
  --template-file "$TEMPLATE" \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides "AllowedCidr=${MYIP}/32" \
  "$@"

echo
echo "Done. Start the app with:  ./start.sh"
