{{/* vim: set filetype=mustache: */}}

{{/*
Return the proper image name
*/}}
{{- define "netbox.image" -}}
{{- include "common.images.image" (dict "imageRoot" .Values.image "global" .Values.global "chart" .Chart) -}}
{{- end -}}

{{/*
Return the proper image name (for the init container image)
*/}}
{{- define "netbox.init.image" -}}
{{- include "common.images.image" (dict "imageRoot" .Values.init.image "global" .Values.global) -}}
{{- end -}}

{{/*
Return the proper image name (for the test container image)
*/}}
{{- define "netbox.test.image" -}}
{{- include "common.images.image" (dict "imageRoot" .Values.test.image "global" .Values.global) -}}
{{- end -}}

{{/*
Create the name of the service account to use
*/}}
{{- define "netbox.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "common.names.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Name of the key in Secret that contains the email password
*/}}
{{- define "netbox.email.secretKey" -}}
  {{- if .Values.email.existingSecretName -}}
    {{- .Values.email.existingSecretKey -}}
  {{- else -}}
    email_password
  {{- end -}}
{{- end }}

{{/*
Name of the Secret that contains the PostgreSQL password
*/}}
{{- define "netbox.postgresql.secret" -}}
  {{- if .Values.postgresql.enabled }}
    {{- include "postgresql.v1.secretName" .Subcharts.postgresql -}}
  {{- else }}
    {{- include "common.secrets.name" (dict "existingSecret" .Values.externalDatabase.existingSecretName "defaultNameSuffix" "postgresql" "context" $) }}
  {{- end }}
{{- end }}

{{/*
Name of the key in Secret that contains the PostgreSQL password
*/}}
{{- define "netbox.postgresql.secretKey" -}}
  {{- if .Values.postgresql.enabled -}}
    {{- include "postgresql.v1.userPasswordKey" .Subcharts.postgresql -}}
  {{- else if .Values.externalDatabase.existingSecretName -}}
    {{- .Values.externalDatabase.existingSecretKey -}}
  {{- else -}}
    db_password
  {{- end -}}
{{- end }}

{{/*
Name of the Secret that contains the Valkey tasks password
*/}}
{{- define "netbox.tasksDatabase.secret" -}}
  {{- if .Values.valkey.enabled }}
    {{- include "valkey.secretName" .Subcharts.valkey -}}
  {{- else }}
    {{- include "common.secrets.name" (dict "existingSecret" .Values.tasksDatabase.existingSecretName "defaultNameSuffix" "kv" "context" $) }}
  {{- end }}
{{- end }}

{{/*
Name of the key in Secret that contains the Valkey tasks password
*/}}
{{- define "netbox.tasksDatabase.secretKey" -}}
  {{- if .Values.valkey.enabled -}}
    {{- include "valkey.secretPasswordKey" .Subcharts.valkey -}}
  {{- else if .Values.tasksDatabase.existingSecretName -}}
    {{ .Values.tasksDatabase.existingSecretKey }}
  {{- else -}}
    tasks_password
  {{- end -}}
{{- end }}

{{/*
Name of the Secret that contains the Valkey cache password
*/}}
{{- define "netbox.cachingDatabase.secret" -}}
  {{- if .Values.valkey.enabled }}
    {{- include "valkey.secretName" .Subcharts.valkey -}}
  {{- else }}
    {{- include "common.secrets.name" (dict "existingSecret" .Values.cachingDatabase.existingSecretName "defaultNameSuffix" "kv" "context" $) }}
  {{- end }}
{{- end }}

{{/*
Name of the key in Secret that contains the Valkey cache password
*/}}
{{- define "netbox.cachingDatabase.secretKey" -}}
  {{- if .Values.valkey.enabled -}}
    {{- include "valkey.secretPasswordKey" .Subcharts.valkey -}}
  {{- else if .Values.cachingDatabase.existingSecretName -}}
    {{ .Values.cachingDatabase.existingSecretKey }}
  {{- else -}}
    cache_password
  {{- end -}}
{{- end }}

{{/*
Valkey Sentinels that would result from setting .Values.valkey.enabled=true and .Values.valkey.sentinel.enabled=true
*/}}
{{- define "netbox.valkey.managedSentinels" -}}
  {{- $sentinels := list }}
  {{- $fullname := include "common.names.fullname" .Subcharts.valkey }}
  {{- $headlessService := printf "%s-headless" (include "common.names.fullname" .Subcharts.valkey) }}
  {{- $sentinelPort := toString .Values.valkey.sentinel.service.ports.sentinel }}
  {{- range $i := until (int .Values.valkey.replica.replicaCount) }}
    {{- $sentinels = append $sentinels (printf "%s-node-%s.%s:%s" $fullname (toString $i) $headlessService $sentinelPort) }}
  {{- end }}
  {{- toJson $sentinels }}
{{- end -}}

{{/*
Tasks Sentinel: use .Values.tasksDatabase.sentinels if defined. When using embedded Valkey Sentinel feature, fallback to generated sentinels
*/}}
{{- define "netbox.tasksDatabase.sentinels" -}}
  {{- if .Values.tasksDatabase.sentinels }}
    {{- toJson .Values.tasksDatabase.sentinels }}
  {{- else if and .Values.valkey.enabled .Values.valkey.sentinel.enabled }}
    {{- include "netbox.valkey.managedSentinels" . }}
  {{- end }}
{{- end -}}

{{/*
Caching Sentinel: use .Values.cachingDatabase.sentinels if defined. When using embedded Valkey Sentinel feature, fallback to generated sentinels
*/}}
{{- define "netbox.cachingDatabase.sentinels" -}}
  {{- if .Values.cachingDatabase.sentinels }}
    {{- toJson .Values.cachingDatabase.sentinels }}
  {{- else if and .Values.valkey.enabled .Values.valkey.sentinel.enabled }}
    {{- include "netbox.valkey.managedSentinels" . }}
  {{- end }}
{{- end -}}

{{/*
Volumes that need to be mounted for .Values.extraConfig entries
*/}}
{{- define "netbox.extraConfig.volumes" -}}
{{- range $index, $config := .Values.extraConfig }}
- name: {{ printf "extra-config-%d" $index | quote }}
  {{- if $config.values }}
  configMap:
    name: {{ include "common.names.fullname" $ }}
    items:
    - key: {{ printf "extra-%d.yaml" $index | quote }}
      path: {{ printf "extra-%d.yaml" $index | quote }}
  {{- else if $config.configMap }}
  configMap:
    {{- include "common.tplvalues.render" (dict "value" $config.configMap "context" $) | nindent 4 }}
  {{- else if $config.secret }}
  secret:
    {{- include "common.tplvalues.render" (dict "value" $config.secret "context" $) | nindent 4 }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Volume mounts for .Values.extraConfig entries
*/}}
{{- define "netbox.extraConfig.volumeMounts" -}}
{{- range $index, $config := .Values.extraConfig }}
- name: {{ printf "extra-config-%d" $index | quote }}
  mountPath: /run/config/extra/{{ $index }}
  readOnly: true
{{- end }}
{{- end }}

{{/*
Generate the api_token_peppers secret value.
Returns a base64-encoded, quoted JSON object.

Priority:
  1. User-provided apiTokenPeppers from values.yaml (always wins for rotation)
  2. Existing secret value (preserved across upgrades via lookup)
  3. Auto-generated single pepper {"1": "<random 50 chars>"}
*/}}
{{- define "netbox.apiTokenPeppers.secret" -}}
{{- if not (empty .Values.apiTokenPeppers) -}}
  {{- .Values.apiTokenPeppers | toJson | b64enc | quote }}
{{- else -}}
  {{- $secretName := include "common.secrets.name" (dict "defaultNameSuffix" "config" "context" $) -}}
  {{- $existingSecret := (lookup "v1" "Secret" (include "common.names.namespace" .) $secretName).data -}}
  {{- if and $existingSecret (hasKey $existingSecret "api_token_peppers") -}}
    {{- index $existingSecret "api_token_peppers" | quote }}
  {{- else -}}
    {{- $pepper := randAlphaNum 50 -}}
    {{- dict "1" $pepper | toJson | b64enc | quote }}
  {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Compile all warnings into a single message.
*/}}
{{- define "netbox.validateValues" -}}
{{- $messages := list -}}
{{- $messages := append $messages (include "netbox.validateValues.postgresql" .) -}}
{{- $messages := append $messages (include "netbox.validateValues.ldap" .) -}}
{{- $messages := without $messages "" -}}
{{- $message := join "\n" $messages -}}
{{- if $message -}}
{{-   printf "\nVALUES VALIDATION:\n%s" $message | fail -}}
{{- end -}}
{{- end -}}

{{/*
Validate values of Netbox Chart - PostgreSQL
*/}}
{{- define "netbox.validateValues.postgresql" -}}
{{- if and (not .Values.postgresql.enabled) (or (empty .Values.externalDatabase.host) (empty .Values.externalDatabase.port) (empty .Values.externalDatabase.database)) -}}
netbox: postgresql
    PostgreSQL installation has been disabled but without the required parameters
    to use an external database. To use an external database, please ensure you provide
    (at least) the following values:
        externalDatabase.host=DB_SERVER_HOST
        externalDatabase.database=DB_NAME
        externalDatabase.port=DB_SERVER_PORT
{{- end -}}
{{- end -}}

{{/*
Validate values of Netbox Chart - LDAP
*/}}
{{- define "netbox.validateValues.ldap" -}}
{{- if and (has "netbox.authentication.LDAPBackend" .Values.remoteAuth.backends) (empty .Values.remoteAuth.ldap.serverUri) -}}
netbox: remoteAuth.ldap
    When LDAP backend is activated, you must provide all the necessary parameters.
    Review the values under `remoteAuth.ldap`.
{{- end -}}
{{- end -}}
