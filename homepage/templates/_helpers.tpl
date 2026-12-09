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

{{/*
Configuration files built from .Values.config, as a YAML map file name -> content.
Only the files that have a value are listed. A value can also be a string (the
file as is): use it when key order matters, toYaml sorts map keys (e.g. settings.layout).
*/}}
{{- define "homepage.configFiles" -}}
{{- $c := .Values.config -}}
{{- $files := dict -}}
{{- range $key, $file := dict "services" "services.yaml" "widgets" "widgets.yaml" "settings" "settings.yaml" "bookmarks" "bookmarks.yaml" "kubernetes" "kubernetes.yaml" "docker" "docker.yaml" "proxmox" "proxmox.yaml" }}
{{- $v := index $c $key }}
{{- if $v }}
{{- $_ := set $files $file (ternary $v (toYaml $v) (kindIs "string" $v)) }}
{{- end }}
{{- end }}
{{- if $c.customCss }}{{ $_ := set $files "custom.css" $c.customCss }}{{ end }}
{{- if $c.customJs }}{{ $_ := set $files "custom.js" $c.customJs }}{{ end }}
{{- toYaml $files -}}
{{- end -}}
