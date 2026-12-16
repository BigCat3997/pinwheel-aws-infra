#!/bin/bash
set -euxo pipefail
exec > >(tee -a /var/log/user-data.log) 2>&1

# Amazon Linux 2023 ships with the SSM agent; make sure it is enabled and running.
# The instance has no internet route: the agent registers through the SSM
# interface endpoints (ssm, ssmmessages, ec2messages).
systemctl enable --now amazon-ssm-agent

echo "bootstrap complete"
