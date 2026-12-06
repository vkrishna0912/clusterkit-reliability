{{/*
Shared pieces of every hub Application.

Each Application uses two sources: the upstream chart, plus this repo as
`$values`, so the static values live in gitops/values/hub/<name>.yaml and only
environment-specific settings sit inline in valuesObject.
*/}}

{{- define "hub.metadata" -}}
name: {{ .name }}
namespace: argocd
annotations:
  argocd.argoproj.io/sync-wave: {{ .wave | quote }}
finalizers:
  - resources-finalizer.argocd.argoproj.io
{{- end }}

{{- define "hub.valuesSource" -}}
- repoURL: {{ .Values.gitops.repoURL }}
  targetRevision: {{ .Values.gitops.revision }}
  ref: values
{{- end }}

{{- define "hub.syncPolicy" -}}
automated:
  prune: true
  selfHeal: true
syncOptions:
  - CreateNamespace=true
  # Large CRDs (Prometheus operator) exceed the client-side apply annotation limit.
  - ServerSideApply=true
retry:
  limit: 10
  backoff:
    duration: 30s
    factor: 2
    maxDuration: 5m
{{- end }}

{{- define "hub.acmeServer" -}}
{{- if .Values.letsencrypt.staging -}}
https://acme-staging-v02.api.letsencrypt.org/directory
{{- else -}}
https://acme-v02.api.letsencrypt.org/directory
{{- end -}}
{{- end }}
