# ADR 008: Staging project, Cloud Build pipeline and an on-call runbook

## Status
Proposed

Date: 2026-12-15

## Context
Five engineers will work on the platform. Nobody may try a change on the
platform shippers use, nothing in production may change by hand (Terraform
included), and anyone must be able to handle an alert at 3 a.m. Today one
person applies Terraform from Cloud Shell; the state is already in a bucket.

## Options considered
1. **Keep applying by hand, with a checklist:** no cost, but nothing stops a
   hand change, and nothing is tested first.
2. **GitHub Actions:** works well, but it is not a Google Cloud service and
   needs a key or identity federation into Google Cloud.
3. **Cloud Build triggers:** runs inside Google Cloud with its own service
   account, so no key leaves the project. Plan on every pull request; apply
   to staging on merge; apply to production after one approval.

## Decision
We chose **option 3**.

- Two projects: staging and prod, each with its own Terraform state prefix in
  the state bucket. Same Terraform, different terraform.tfvars.
- Only the Cloud Build service account can change prod. Engineers get read
  access, plus a break-glass role used only in an incident and logged.
- docs/runbook.md: one section per alert (what it means, what to check first,
  how to fix, who to call next). Alerts go to the on-call rota's channel.

## Consequences
- **Cost:** staging about $15 a month (generators run only when testing),
  Cloud Build about $2.
- **Freshness:** unchanged.
- **Complexity:** two environments to keep alike; the pipeline does it.
- **What gets harder:** a quick fix now takes a pull request and an approval,
  about 15 minutes. In an emergency, the break-glass role is the way out.