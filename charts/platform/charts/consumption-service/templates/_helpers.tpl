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
Return the database server kind, `mysql` or `mariadb`: it names both the JDBC URL scheme and the
Micronaut environment the consumption service runs its SQL for. The values schema already allows
only these two; the check here keeps a render with --skip-schema-validation from deploying another.
*/}}
{{- define "consumption-service.database.dialect" -}}
  {{- if has .Values.database.dialect (list "mysql" "mariadb") -}}
    {{- .Values.database.dialect -}}
  {{- else -}}
    {{- fail (printf "Unsupported database dialect: '%s'. Supported dialects are: 'mysql', 'mariadb'." (toString .Values.database.dialect)) -}}
  {{- end -}}
{{- end -}}

{{/*
Return the database name, which the consumption service also uses as its schema.
*/}}
{{- define "consumption-service.database.name" -}}
  {{- tpl (toString .Values.database.name) . -}}
{{- end -}}

{{/*
Return the JDBC URL of the database, in the format
jdbc:<dialect>://host:port/database?option1=value1&option2=value2. For MySQL the chart adds two
options. permitMysqlScheme=true, without which the MariaDB driver doesn't read a jdbc:mysql: URL.
And sslMode=trust, unless the connection options set an sslMode: over an unencrypted connection
MySQL 8 refuses the driver's login of a caching_sha2_password user whenever the server hasn't
cached that password, as after every server restart.
*/}}
{{- define "consumption-service.database.url" -}}
  {{- $dialect := include "consumption-service.database.dialect" . -}}
  {{- $baseUrl := printf "jdbc:%s://%s:%s/%s"
  $dialect
  (tpl .Values.database.host .)
  (toString .Values.database.port)
  (include "consumption-service.database.name" .) -}}
  {{- $options := list -}}
  {{- if eq $dialect "mysql" -}}
    {{- $options = append $options "permitMysqlScheme=true" -}}
    {{- $sslModeSet := false -}}
    {{- range .Values.database.connectionOptions -}}
      {{- if regexMatch "(?i)^sslmode=" (toString .) -}}
        {{- $sslModeSet = true -}}
      {{- end -}}
    {{- end -}}
    {{- if not $sslModeSet -}}
      {{- $options = append $options "sslMode=trust" -}}
    {{- end -}}
  {{- end -}}
  {{- $options = concat $options .Values.database.connectionOptions | uniq -}}
  {{- if $options -}}
    {{- printf "%s?%s" $baseUrl (join "&" $options) -}}
  {{- else -}}
    {{- $baseUrl -}}
  {{- end -}}
{{- end -}}

{{/*
Build the Micronaut environments list: the database's, `mysql` or `mariadb`, is always active.
*/}}
{{- define "consumption-service.micronautEnvs" -}}
  {{- $list := concat (list (include "consumption-service.database.dialect" .)) .Values.micronautEnvironments -}}
{{- uniq $list | join "," | quote -}}
{{- end -}}
