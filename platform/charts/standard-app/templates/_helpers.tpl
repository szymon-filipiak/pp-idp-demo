{{/*
Expand the name of the chart.
*/}}
{{- define "standard-app.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "standard-app.fullname" -}}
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
Common labels
*/}}
{{- define "standard-app.labels" -}}
helm.sh/chart: {{ include "standard-app.name" . }}-{{ .Chart.Version | replace "+" "_" }}
{{ include "standard-app.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.tag | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.extraLabels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "standard-app.selectorLabels" -}}
app.kubernetes.io/name: {{ include "standard-app.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
ServiceAccount name
*/}}
{{- define "standard-app.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "standard-app.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Container port - defaults to service.port
*/}}
{{- define "standard-app.containerPort" -}}
{{- if .Values.service.containerPort }}
{{- .Values.service.containerPort }}
{{- else }}
{{- .Values.service.port }}
{{- end }}
{{- end }}

{{/*
Database port - auto-detect based on engine
*/}}
{{- define "standard-app.databasePort" -}}
{{- if .Values.database.port }}
{{- .Values.database.port }}
{{- else if eq .Values.database.engine "redis" }}
{{- 6379 }}
{{- else }}
{{- 5432 }}
{{- end }}
{{- end }}

{{/*
Database image
*/}}
{{- define "standard-app.databaseImage" -}}
{{- if eq .Values.database.engine "redis" }}
{{- printf "redis:%s" .Values.database.version }}
{{- else }}
{{- printf "postgres:%s" .Values.database.version }}
{{- end }}
{{- end }}
