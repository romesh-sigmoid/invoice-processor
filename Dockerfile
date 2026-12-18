# syntax=docker/dockerfile:1
# Invoice processor: Azure Functions (Python v2 model) packaged for Azure Container Apps.
# Runtime config (storage account, approval rules, webhook secret) comes from Container Apps
# env vars / Key Vault references at runtime. Nothing secret is baked into the image.

# Build stage: install the deployed dependencies only (requirements.txt, not -dev).
FROM mcr.microsoft.com/azure-functions/python:4-python3.11 AS build
WORKDIR /build
COPY requirements.txt .
RUN pip install --no-cache-dir --target /build/packages -r requirements.txt

# Runtime stage
FROM mcr.microsoft.com/azure-functions/python:4-python3.11

ENV AzureWebJobsScriptRoot=/home/site/wwwroot \
    AzureFunctionsJobHost__Logging__Console__IsEnabled=true \
    FUNCTIONS_WORKER_RUNTIME=python \
    # Non-root users cannot bind :80, so the host listens on 8080 (matches Container Apps ingress targetPort)
    ASPNETCORE_URLS=http://+:8080 \
    PYTHONPATH=/home/site/wwwroot/.python_packages/lib/site-packages \
    PYTHONDONTWRITEBYTECODE=1

# Dedicated non-root user; it owns only the app folder.
RUN groupadd --system --gid 10001 app \
 && useradd --system --uid 10001 --gid app --home-dir /home/app --create-home app

COPY --from=build --chown=app:app /build/packages /home/site/wwwroot/.python_packages/lib/site-packages
COPY --chown=app:app host.json function_app.py /home/site/wwwroot/
COPY --chown=app:app invoices/ /home/site/wwwroot/invoices/

USER app
EXPOSE 8080
# No HEALTHCHECK: Container Apps probes GET /api/health (configured in Terraform).
