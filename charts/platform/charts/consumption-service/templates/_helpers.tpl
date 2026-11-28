{{/*
 Copyright (c) 2026 Seqera Labs
 All rights reserved.

 SPDX-License-Identifier: Apache-2.0

 Licensed under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License.
 You may obtain a copy of the License at

     http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software
 distributed under the License is distributed on an "AS IS" BASIS,
 WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 See the License for the specific language governing permissions and
 limitations under the License.
*/}}

{{/*
Create the name of the service account to use
*/}}
{{- define "consumption-service.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create -}}
{{- default (printf "%s-sa" (include "common.names.fullname" .)) .Values.serviceAccount.name -}}
  {{- else -}}
{{- default "default" .Values.serviceAccount.name -}}
  {{- end -}}
{{- end }}

{{/*
Return the name of the secret containing the database password.
*/}}
{{- define "consumption-service.database.existingSecret" -}}
  {{- printf "%s" (tpl .Values.database.existingSecretName .) -}}
{{- end -}}
{{- define "consumption-service.database.existingSecret.secretName" -}}
  {{- include "consumption-service.database.existingSecret" . | default (include "common.names.fullname" .) -}}
{{- end -}}

{{- define "consumption-service.database.existingSecret.secretKey" -}}
  {{- if (include "consumption-service.database.existingSecret" .) -}}
    {{- printf "%s" (tpl .Values.database.existingSecretKey .) | default "CONSUMPTION_DB_PASSWORD" -}}
  {{- else -}}
    {{- printf "CONSUMPTION_DB_PASSWORD" -}}
  {{- end -}}
{{- end -}}

{{/*
Return the JDBC URL of the PostgreSQL database.
*/}}
{{- define "consumption-service.database.url" -}}
  {{- printf "jdbc:postgresql://%s:%s/%s%s"
  (tpl .Values.database.host .)
  (toString .Values.database.port)
  (tpl .Values.database.name .)
  (ternary "?sslmode=require" "" (.Values.database.enableTls | toString | eq "true"))
  -}}
{{- end -}}

{{/*
Build the Micronaut environments list: `postgres` is always active.
*/}}
{{- define "consumption-service.micronautEnvs" -}}
  {{- $list := concat (list "postgres") .Values.micronautEnvironments -}}
{{- uniq $list | join "," | quote -}}
{{- end -}}
