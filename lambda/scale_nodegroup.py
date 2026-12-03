"""Scale an EKS managed node group down at night and up in the morning.

Invoked by EventBridge Scheduler with {"action": "stop"} or {"action": "start"}.
"""
import logging
import os

import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

eks = boto3.client("eks")

CLUSTER = os.environ["CLUSTER_NAME"]
NODEGROUP = os.environ["NODEGROUP_NAME"]
DAY_DESIRED = int(os.environ.get("DAY_DESIRED", "2"))
DAY_MAX = int(os.environ.get("DAY_MAX", "3"))


def handler(event, context):
    action = (event or {}).get("action")
    if action == "stop":
        scaling = {"minSize": 0, "maxSize": DAY_MAX, "desiredSize": 0}
    elif action == "start":
        scaling = {"minSize": 1, "maxSize": DAY_MAX, "desiredSize": DAY_DESIRED}
    else:
        raise ValueError(f"Unknown action: {action!r} (expected 'stop' or 'start')")

    logger.info("Scaling %s/%s to %s", CLUSTER, NODEGROUP, scaling)
    response = eks.update_nodegroup_config(
        clusterName=CLUSTER,
        nodegroupName=NODEGROUP,
        scalingConfig=scaling,
    )
    return {"action": action, "update_id": response["update"]["id"], "scaling": scaling}
