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
{{- define "sched.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create -}}
{{- default (printf "%s-sa" (include "common.names.fullname" .)) .Values.serviceAccount.name -}}
  {{- else -}}
{{- default "default" .Values.serviceAccount.name -}}
  {{- end -}}
{{- end }}

{{/*
Return the public URL of sched: Platform, task VMs and the Nextflow head job all call it.
*/}}
{{- define "sched.serverUrl" -}}
  {{- printf "https://%s" (tpl .Values.global.schedDomain .) -}}
{{- end -}}

{{/*
Return the name of the secret containing the database password.
*/}}
{{- define "sched.database.existingSecret" -}}
  {{- printf "%s" (tpl .Values.database.existingSecretName .) -}}
{{- end -}}
{{- define "sched.database.existingSecret.secretName" -}}
  {{- include "sched.database.existingSecret" . | default (include "common.names.fullname" .) -}}
{{- end -}}

{{- define "sched.database.existingSecret.secretKey" -}}
  {{- if (include "sched.database.existingSecret" .) -}}
    {{- printf "%s" (tpl .Values.database.existingSecretKey .) | default "SCHED_DB_PASSWORD" -}}
  {{- else -}}
    {{- printf "SCHED_DB_PASSWORD" -}}
  {{- end -}}
{{- end -}}

{{/*
Return the PostgreSQL URI.
*/}}
{{- define "sched.database.uri" -}}
  {{- printf "jdbc:postgresql://%s:%d/%s%s"
  (tpl .Values.database.host .)
  (.Values.database.port | int)
  (tpl .Values.database.name .)
  (ternary "?sslmode=require" "" (.Values.database.enableTls | toString | eq "true"))
  -}}
{{- end -}}

{{/*
Return the Redis URI.
*/}}
{{- define "sched.redis.uri" -}}
  {{- $uri := printf "%s://%s:%d"
  (ternary "rediss" "redis" (.Values.redis.enableTls | toString | eq "true"))
  (tpl .Values.redis.host .)
  (.Values.redis.port | int)
  -}}
  {{- $database := .Values.redis.database | default 0 | int -}}
  {{- if gt $database 0 -}}
    {{- printf "%s/%d" $uri $database -}}
  {{- else -}}
    {{- $uri -}}
  {{- end -}}
{{- end -}}

{{/*
Return the name of the secret containing the Redis password.
*/}}
{{- define "sched.redis.existingSecret" -}}
  {{- printf "%s" (tpl .Values.redis.existingSecretName .) -}}
{{- end -}}
{{- define "sched.redis.existingSecret.secretName" -}}
  {{- include "sched.redis.existingSecret" . | default (include "common.names.fullname" .) -}}
{{- end -}}

{{- define "sched.redis.existingSecret.secretKey" -}}
  {{- if (include "sched.redis.existingSecret" .) -}}
    {{- printf "%s" (tpl .Values.redis.existingSecretKey .) | default "REDIS_PASSWORD" -}}
  {{- else -}}
    {{- printf "REDIS_PASSWORD" -}}
  {{- end -}}
{{- end -}}

{{/*
Return the name of the secret containing the key sched signs its own session cookies with.
*/}}
{{- define "sched.jwt.existingSecret" -}}
  {{- printf "%s" (tpl .Values.jwt.existingSecretName .) -}}
{{- end -}}
{{- define "sched.jwt.existingSecret.secretName" -}}
  {{- include "sched.jwt.existingSecret" . | default (include "common.names.fullname" .) -}}
{{- end -}}

{{- define "sched.jwt.existingSecret.secretKey" -}}
  {{- if (include "sched.jwt.existingSecret" .) -}}
    {{- printf "%s" (tpl .Values.jwt.existingSecretKey .) | default "SCHED_SECURITY_JWT_SECRET" -}}
  {{- else -}}
    {{- printf "SCHED_SECURITY_JWT_SECRET" -}}
  {{- end -}}
{{- end -}}

{{/*
Build the sched micronaut envs list: always ensure required environments are present.
*/}}
{{- define "sched.micronautEnvs" -}}
  {{- $list := .Values.micronautEnvironments -}}
  {{/* Always make sure the required micronaut environments are added to the list */}}
  {{- $list = append $list "auth" -}}
  {{- $list = append $list "k8s" -}}
  {{- $list = append $list "redis" -}}
  {{- $list = append $list "self-hosted" -}}
  {{- uniq $list | join "," | quote -}}
{{- end -}}

{{/*
Return this chart's primary ingress hostname. See parent platform chart's `_helpers.tpl` for
usage notes — `'{{ include "seqera.ingress.host" . }}'` in `global.ingress.annotations` resolves
to each chart's own domain at render time.
*/}}
{{- define "seqera.ingress.host" -}}
{{- tpl .Values.global.schedDomain . -}}
{{- end -}}
