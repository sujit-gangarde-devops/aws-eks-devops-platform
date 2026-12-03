# AWS EKS DevOps Platform (Terraform + GitHub Actions + Argo CD)

A production-style platform on AWS built with Terraform: a Python API runs on **Amazon EKS** behind an **Application Load Balancer**, reads its database password from **AWS Secrets Manager** through **IRSA**, stores data in **RDS MySQL**, and is delivered with **GitHub Actions → Amazon ECR → Argo CD (GitOps)**. Monitoring uses **CloudWatch Container Insights**, alarms and **SNS**; a **Lambda** function scales the nodes to zero at night to save cost.

## Architecture

```
Developer ──push──▶ GitHub ──▶ GitHub Actions (OIDC, no AWS keys)
                                 │  flake8 + pytest + helm lint
                                 │  docker build → Trivy scan → push to ECR
                                 └─ commit new image tag to helm/values-dev.yaml
                                                   │
Argo CD (in EKS) ◀──── watches Git ────────────────┘  auto-sync, self-heal

Internet ─▶ ALB (public subnets, AWS Load Balancer Controller, optional Route 53 via ExternalDNS)
              └─▶ EKS pods (private subnets, HPA 2–5, probes, non-root, read-only FS)
                    ├─ IRSA role ─▶ Secrets Manager (RDS-managed master password)
                    └─ MySQL 3306 ─▶ RDS (database subnets, SG allows EKS nodes only)

CloudWatch: Container Insights (nodes/pods), alarms (node CPU, pod restarts, RDS CPU/storage) ─▶ SNS email
EventBridge Scheduler ─▶ Lambda (Python, boto3) ─▶ node group 0 at 22:00 IST, back at 08:00
Terraform state: S3 (versioned, encrypted) + DynamoDB lock table
```

## What it covers

| Area | Tools / services |
|---|---|
| IaC | Terraform (modules, remote state in S3, DynamoDB locking), terraform-aws-modules (VPC, EKS, IAM) |
| Network | VPC, public / private / database subnets across 2 AZs, NAT gateway, security groups, ALB, Route 53 (optional) |
| Compute | EKS 1.31, managed node group, HPA, metrics-server, AWS Load Balancer Controller |
| Containers | Docker multi-stage build, non-root image, Amazon ECR (immutable tags, scan on push, lifecycle policy), Helm |
| CI/CD | GitHub Actions, OIDC federation to IAM, Trivy image scan, flake8, pytest, helm lint |
| GitOps | Argo CD (automated sync, prune, self-heal) |
| Security | IAM least privilege, IRSA, Secrets Manager, encrypted RDS and S3, Checkov, tflint |
| Data | RDS for MySQL 8.0 (private, backups, managed master password) |
| Observability | CloudWatch Container Insights, CloudWatch alarms, SNS, AWS Budgets |
| Serverless / cost | Lambda (Python + boto3), EventBridge Scheduler, single NAT, night shutdown |

## Repository layout

```
app/                     Flask API + pytest tests
Dockerfile               multi-stage, non-root
helm/aws-devops-app/     Deployment, Service, Ingress (ALB), HPA, ServiceAccount (IRSA)
argocd/app-dev.yaml      Argo CD Application (GitOps)
lambda/                  node group scaler (Python)
terraform/bootstrap/     S3 state bucket + DynamoDB lock table
terraform/envs/dev/      VPC, EKS, ECR, RDS, IAM/OIDC/IRSA, add-ons, Lambda, CloudWatch
.github/workflows/       ci.yml (app) and terraform.yml (fmt, validate, tflint, Checkov)
```

## How to run it

Prerequisites: AWS account, AWS CLI v2 (`aws configure`), Terraform ≥ 1.6, kubectl, Helm.

```bash
# 1. State backend (once)
cd terraform/bootstrap
terraform init
terraform apply -var="bucket_name=<unique-bucket-name>"

# 2. Platform
cd ../envs/dev
cp backend.hcl.example backend.hcl            # put the bucket name in it
cp terraform.tfvars.example terraform.tfvars  # owner, optional alert_email / domain_name
terraform init -backend-config=backend.hcl
terraform plan -out tfplan
terraform apply tfplan                         # ~20 minutes (EKS + RDS)

# 3. Connect kubectl
$(terraform output -raw configure_kubectl)
kubectl get nodes

# 4. Fill helm/aws-devops-app/values-dev.yaml from `terraform output`
#    (ecr_repository_url, app_irsa_role_arn, rds_endpoint, db_secret_arn) and push to main.

# 5. GitHub: Settings → Secrets and variables → Actions → Variables
#    AWS_CI_ROLE_ARN = terraform output github_ci_role_arn

# 6. GitOps
kubectl apply -f ../../../argocd/app-dev.yaml
kubectl get ingress -n app          # ALB DNS name → open it in the browser (/ , /health, /db)
```

Every push to `main` that changes `app/` builds a new image, scans it, pushes it to ECR and updates the tag in Git; Argo CD deploys it within about 3 minutes.

## Cost and clean-up

EKS control plane (~$0.10/hour), NAT gateway (~$0.045/hour) and the nodes are charged by the hour. Destroy the platform after each practice session:

```bash
kubectl delete -f argocd/app-dev.yaml   # removes the app and its ALB first
cd terraform/envs/dev && terraform destroy
```

## Possible next steps
- Separate `uat` and `prod` environments with their own tfvars and Argo CD Applications
- HTTPS on the ALB with an ACM certificate
- Karpenter for node autoscaling, External Secrets Operator instead of the SDK call
