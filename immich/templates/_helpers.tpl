{{/* vim: set filetype=mustache: */}}
{{/*
Expand the name of the chart.
*/}}
{{- define "app.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "app.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .Chart.Name .Values.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "app.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "app.formatUsers" -}}
{{- range $index, $user := .Values.tinyauth.USERS -}}
{{- if gt $index 0 }},{{ end -}}
{{ $user.username }}:{{ $user.password }}
{{- end -}}
{{- end -}}

{{/*
DB_PASSWORD source: immich.database.existingSecret when set, else apiserver.env.DB_PASSWORD.
*/}}
{{- define "immich.dbPasswordValue" -}}
{{- if .Values.immich.database.existingSecret.name -}}
valueFrom:
  secretKeyRef:
    name: {{ .Values.immich.database.existingSecret.name }}
    key: {{ .Values.immich.database.existingSecret.key }}
{{- else -}}
value: {{ .Values.immich.apiserver.env.DB_PASSWORD | quote }}
{{- end -}}
{{- end -}}

{{/*
Env of the server and workers: apiserver.env, with DB_PASSWORD read from the existing Secret when set.
*/}}
{{- define "immich.apiserverEnv" -}}
{{- $useSecret := .Values.immich.database.existingSecret.name -}}
{{- range $key, $value := .Values.immich.apiserver.env }}
{{- if not (and $useSecret (eq $key "DB_PASSWORD")) }}
- name: {{ $key }}
  value: {{ $value | quote }}
{{- else }}
- name: DB_PASSWORD
  {{- include "immich.dbPasswordValue" $ | nindent 2 }}
{{- end }}
{{- end }}
{{- end -}}

{{/*
Prometheus metrics of the server (API, port apiPort) and workers (microservices,
port microservicesPort). Renders nothing when immich.metrics.enabled is false.
*/}}
{{- define "immich.metricsEnv" -}}
{{- if .Values.immich.metrics.enabled }}
- name: IMMICH_TELEMETRY_INCLUDE
  value: {{ .Values.immich.metrics.include | quote }}
- name: IMMICH_API_METRICS_PORT
  value: {{ .Values.immich.metrics.apiPort | quote }}
- name: IMMICH_MICROSERVICES_METRICS_PORT
  value: {{ .Values.immich.metrics.microservicesPort | quote }}
{{- end }}
{{- end -}}
