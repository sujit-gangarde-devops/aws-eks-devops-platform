"""Small Flask API used to demonstrate the AWS EKS platform.

The database password is never stored in the image or in Kubernetes:
the pod reads it from AWS Secrets Manager at runtime using its IAM role (IRSA).
"""
import json
import os
import socket

import boto3
import pymysql
from flask import Flask, jsonify

app = Flask(__name__)

APP_VERSION = os.getenv("APP_VERSION", "dev")
AWS_REGION = os.getenv("AWS_REGION", "ap-south-1")


def get_db_credentials():
    """Return {'username': ..., 'password': ...} from Secrets Manager, or None if not configured."""
    secret_arn = os.getenv("DB_SECRET_ARN")
    if not secret_arn:
        return None
    client = boto3.client("secretsmanager", region_name=AWS_REGION)
    response = client.get_secret_value(SecretId=secret_arn)
    return json.loads(response["SecretString"])


@app.get("/")
def index():
    return jsonify(
        app="aws-devops-app",
        version=APP_VERSION,
        pod=socket.gethostname(),
    )


@app.get("/health")
def health():
    return jsonify(status="ok"), 200


@app.get("/db")
def db_check():
    creds = get_db_credentials()
    if creds is None:
        return jsonify(database="not configured"), 200
    try:
        connection = pymysql.connect(
            host=os.environ["DB_HOST"],
            user=creds["username"],
            password=creds["password"],
            database=os.getenv("DB_NAME", "appdb"),
            connect_timeout=5,
        )
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
            cursor.fetchone()
        connection.close()
        return jsonify(database="connected"), 200
    except Exception as exc:  # report the failure instead of crashing the pod
        return jsonify(database="error", detail=str(exc)), 503


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
