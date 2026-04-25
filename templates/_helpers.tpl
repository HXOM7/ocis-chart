{{/*
Expand the name of the chart, truncated to 63 characters.
*/}}
{{- define "ocis.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
If fullnameOverride is set, use it directly.
If nameOverride is set, combine release name + nameOverride.
Otherwise, combine release name + chart name.
Truncated to 63 characters (Kubernetes DNS label limit).
*/}}
{{- define "ocis.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart label value: "<chart-name>-<chart-version>", replacing "+" with "_"
to comply with Kubernetes label value constraints.
*/}}
{{- define "ocis.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels applied to all resources.
*/}}
{{- define "ocis.labels" -}}
helm.sh/chart: {{ include "ocis.chart" . }}
{{ include "ocis.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels used by Deployment matchLabels and Service selector.
*/}}
{{- define "ocis.selectorLabels" -}}
app.kubernetes.io/name: {{ include "ocis.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
ServiceAccount name resolution.
If serviceAccount.create is true, use the fullname (or the override if set).
Otherwise fall back to "default".
*/}}
{{- define "ocis.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "ocis.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Name of the Secret holding the admin password, empty if no admin password is
configured at all.
*/}}
{{- define "ocis.adminSecretName" -}}
{{- if .Values.ocis.existingSecret -}}
{{- .Values.ocis.existingSecret -}}
{{- else if .Values.ocis.adminPassword -}}
{{- printf "%s-admin" (include "ocis.fullname" .) -}}
{{- end -}}
{{- end }}

{{/*
Common env vars injected into BOTH the initContainer and the main container.
Shared so that `ocis init` and `ocis server` generate and read a coherent
configuration (URL, TLS, admin password, events endpoint).
*/}}
{{- define "ocis.env" -}}
- name: OCIS_URL
  value: {{ .Values.ocis.url | quote }}
- name: OCIS_CONFIG_DIR
  value: {{ .Values.ocis.configDir | quote }}
- name: OCIS_INSECURE
  value: {{ .Values.ocis.insecure | toString | quote }}
- name: OCIS_LOG_LEVEL
  value: {{ .Values.ocis.logLevel | quote }}
- name: PROXY_HTTP_ADDR
  value: {{ .Values.proxy.httpAddr | quote }}
- name: PROXY_TLS
  value: {{ .Values.proxy.tls | toString | quote }}
- name: PROXY_DEBUG_ADDR
  value: {{ .Values.proxy.debugAddr | quote }}
- name: IDM_CREATE_DEMO_USERS
  value: {{ .Values.ocis.demoUsers | toString | quote }}
- name: OCIS_EVENTS_ENDPOINT
  value: "127.0.0.1:9233"
- name: OCIS_EVENTS_ENABLE_TLS
  value: "false"
# Workaround upstream bug: the proxy's NATS reachability checker passes
# Events.Cluster as the dial target instead of Events.Endpoint (see
# services/proxy/pkg/server/debug/server.go → NewNatsCheck(Config.Events.Cluster)).
# We override the cluster ID with the real host:port so the check succeeds.
- name: OCIS_EVENTS_CLUSTER
  value: "127.0.0.1:9233"
{{- $secretName := include "ocis.adminSecretName" . }}
{{- if $secretName }}
- name: IDM_ADMIN_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ $secretName }}
      key: admin-password
{{- end }}
{{- with .Values.extraEnv }}
{{- toYaml . | nindent 0 }}
{{- end }}
{{- end }}
