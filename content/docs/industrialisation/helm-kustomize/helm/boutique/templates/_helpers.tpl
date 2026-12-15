{{/* Les étiquettes communes, recommandées par Kubernetes. */}}
{{- define "boutique.etiquettes" -}}
app.kubernetes.io/name: boutique
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- /* « + » est interdit dans une étiquette ; Flux en met un (chapitre V.7) */}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 }}
{{- end }}

{{/* Le tag de l'image : celui des valeurs, sinon l'appVersion du chart. */}}
{{- define "boutique.image" -}}
{{- $tag := .Values.image.tag | default .Chart.AppVersion }}
{{- .Values.image.repository }}:{{ $tag }}
{{- end }}
