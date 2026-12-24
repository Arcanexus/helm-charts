{{- define "ntfy.selectorLabels" -}}
app.kubernetes.io/name: ntfy
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "ntfy.labels" -}}
{{ include "ntfy.selectorLabels" . }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" }}
{{- end -}}

{{- define "ntfy.config" -}}
{{- range $key := list "auth-users" "auth-tokens" }}
{{- if hasKey $.Values.config $key }}
{{- fail (printf "config.%s holds secrets: put it in existingSecret (keys users and tokens)" $key) }}
{{- end }}
{{- end }}
{{- toYaml (merge (dict "base-url" (printf "https://%s" .Values.host) "listen-http" ":8080" "cache-file" "/var/cache/ntfy/cache.db" "cache-duration" (toString .Values.retention) "auth-file" "/var/lib/ntfy/auth.db") .Values.config) }}
{{- end -}}
