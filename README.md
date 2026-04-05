# Azure Observability Stack

End-to-end observability pipeline for Azure environments — Prometheus, Grafana, Azure Monitor, Log Analytics, and alerting with SRE-driven SLI/SLO tracking.

## Architecture

```
├── terraform/
│   ├── main.tf                  # Log Analytics + Azure Monitor setup
│   ├── alerts.tf                # Azure Alert rules (metric & log-based)
│   ├── action-groups.tf         # Email, Teams, PagerDuty integrations
│   └── dashboard.tf             # Azure Dashboard definitions
├── dashboards/
│   ├── aks-cluster-health.json  # AKS cluster overview
│   ├── application-slis.json    # SLI/SLO tracking dashboard
│   ├── cost-monitoring.json     # FinOps cost dashboard
│   └── security-posture.json    # Security & compliance dashboard
├── alerts/
│   ├── prometheus-rules.yaml    # Prometheus alerting rules
│   ├── slo-burn-rate.yaml       # SLO burn rate alerts (SRE)
│   └── azure-alerts.tf          # Azure Monitor alert rules
├── scripts/
│   ├── install-prometheus.sh    # Prometheus + Grafana Helm install
│   ├── configure-exporters.sh   # Node, kube-state, custom exporters
│   └── setup-log-analytics.sh   # Azure Log Analytics workspace
└── README.md
```

## Features

- **Prometheus + Grafana** — Metrics collection and visualization for AKS
- **Azure Monitor Integration** — Native Azure metrics, Log Analytics, Application Insights
- **SRE SLI/SLO Tracking** — Error budgets, burn rate alerts, SLO compliance dashboards
- **FinOps Dashboard** — Real-time cost monitoring with budget alerts
- **Alert Pipeline** — Multi-channel alerts (Teams, Slack, PagerDuty, Email)
- **Custom Exporters** — Application-specific metrics for business KPIs
- **Infrastructure as Code** — All monitoring config managed via Terraform

## SLO Burn Rate Alerting

```yaml
# Multi-window burn rate alert (Google SRE model)
groups:
  - name: slo-burn-rate
    rules:
      - alert: HighErrorBurnRate
        expr: |
          (
            sum(rate(http_requests_total{status=~"5.."}[1h]))
            / sum(rate(http_requests_total[1h]))
          ) > (14.4 * 0.001)
          and
          (
            sum(rate(http_requests_total{status=~"5.."}[5m]))
            / sum(rate(http_requests_total[5m]))
          ) > (14.4 * 0.001)
        labels:
          severity: critical
        annotations:
          summary: "High error burn rate - SLO at risk"
```

## Quick Start

```bash
# Deploy monitoring infrastructure
cd terraform && terraform apply

# Install Prometheus + Grafana on AKS
./scripts/install-prometheus.sh

# Import Grafana dashboards
for dashboard in dashboards/*.json; do
  curl -X POST http://grafana:3000/api/dashboards/db \
    -H "Content-Type: application/json" \
    -d @$dashboard
done
```

## Author

**Kshitij Gholap** — Azure DevOps Engineer  
[LinkedIn](https://www.linkedin.com/in/kshitij-gholap-58803317a/) | [GitHub](https://github.com/kshitij02061999)
