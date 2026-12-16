{{- define "sap-b1-tenant.namespace" -}}
tenant-{{ .Values.tenant.name }}
{{- end -}}

{{- define "sap-b1-tenant.fullname" -}}
sap-b1-proxy-{{ .Values.tenant.name }}
{{- end -}}

{{- define "sap-b1-tenant.labels" -}}
app.kubernetes.io/name: sap-b1-proxy
app.kubernetes.io/instance: {{ .Values.tenant.name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
platform.sap-b1/tenant: {{ .Values.tenant.name }}
platform.sap-b1/region: {{ .Values.tenant.region }}
{{- end -}}

{{- define "sap-b1-tenant.selectorLabels" -}}
app.kubernetes.io/name: sap-b1-proxy
app.kubernetes.io/instance: {{ .Values.tenant.name }}
{{- end -}}

{{- define "sap-b1-tenant.fqdn" -}}
{{- if .Values.tenant.hostname -}}
{{ .Values.tenant.hostname }}.{{ .Values.tenant.domain }}
{{- else -}}
{{ .Values.tenant.domain }}
{{- end -}}
{{- end -}}
