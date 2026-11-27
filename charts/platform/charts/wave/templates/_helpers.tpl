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
{{- define "wave.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create -}}
{{- default (printf "%s-sa" (include "common.names.fullname" .)) .Values.serviceAccount.name -}}
  {{- else -}}
{{- default "default" .Values.serviceAccount.name -}}
  {{- end -}}
{{- end }}

{{/*
Return the namespace where build, scan and mirror pods run.
*/}}
{{- define "wave.build.namespace" -}}
{{- tpl .Values.build.namespace . -}}
{{- end -}}

{{/*
Return the name of the ServiceAccount used by build, scan and mirror pods.
*/}}
{{- define "wave.build.serviceAccountName" -}}
{{- default (printf "%s-build-sa" (include "common.names.fullname" .)) (tpl .Values.build.serviceAccountName .) -}}
{{- end -}}

{{/*
Return the path where the build workspace is mounted in the Wave pod. Wave and its build pods must
see the workspace at the same path.
*/}}
{{- define "wave.build.workspacePath" -}}
/efs/wave/build
{{- end -}}

{{/*
Return the name of an S3 bucket, given its name or its URI: a leading `s3://` and surrounding slashes
are removed.
*/}}
{{- define "wave.s3.bucketName" -}}
  {{- trimAll "/" (trimPrefix "s3://" .) -}}
{{- end -}}

{{/*
Return the S3 URI of a Wave object folder, given a dict with the `name` of the folder and the root
`context`: s3://<bucket>/<prefix>/<name>.
*/}}
{{- define "wave.build.s3Path" -}}
  {{- $prefix := trimAll "/" (default "" .context.Values.build.s3.prefix) -}}
  {{- printf "s3://%s/%s" (include "wave.s3.bucketName" .context.Values.build.s3.bucket) (join "/" (compact (list $prefix .name))) -}}
{{- end -}}

{{/*
Return the location of the build logs and lock files, which can be overridden with build.logsPath
and build.locksPath.
*/}}
{{- define "wave.build.logsPath" -}}
  {{- default (include "wave.build.s3Path" (dict "name" "build-logs" "context" .)) (tpl .Values.build.logsPath .) -}}
{{- end -}}
{{- define "wave.build.locksPath" -}}
  {{- default (include "wave.build.s3Path" (dict "name" "build-locks" "context" .)) (tpl .Values.build.locksPath .) -}}
{{- end -}}

{{/*
Return the location of the scan reports, which can be overridden with scan.reportsPath.
*/}}
{{- define "wave.scan.reportsPath" -}}
  {{- default (include "wave.build.s3Path" (dict "name" "scan-reports" "context" .)) (tpl .Values.scan.reportsPath .) -}}
{{- end -}}

{{/*
Return the prefix of the environment variables holding the credentials of a registry, given its
position (starting at 0) in the registry hosts sorted alphabetically: REGISTRY_<position>. The
variables are only referenced from MICRONAUT_APPLICATION_JSON, so they are named by position and
never by host, which can't collide.
*/}}
{{- define "wave.build.registryEnvPrefix" -}}
  {{- printf "REGISTRY_%d" (. | int) -}}
{{- end -}}

{{/*
Return the JSON given to Wave in MICRONAUT_APPLICATION_JSON, or nothing when there is none: the build
node selectors, whose keys (e.g. linux/amd64) can't be part of an environment variable name, and the
credentials of the registries. Wave looks the credentials of a registry up in `wave.registries` by
splitting its host on the dots into nested keys, which environment variables can't express for hosts
with a hyphen (e.g. an ECR host of the eu-west-2 region), so they are nested JSON keys here. The
values reference the registry environment variables with `$(VAR)`, expanded by Kubernetes, so the
credentials stay out of the manifest: the variables must be defined before MICRONAUT_APPLICATION_JSON.
*/}}
{{- define "wave.build.applicationJson" -}}
  {{- $wave := dict -}}
  {{- with .Values.build.nodeSelector -}}
    {{- $_ := set $wave "build" (dict "k8s" (dict "node-selector" .)) -}}
  {{- end -}}
  {{- $registries := dict -}}
  {{- range $index, $host := keys .Values.build.registries | sortAlpha -}}
    {{- $prefix := include "wave.build.registryEnvPrefix" $index -}}
    {{- $node := dict "username" (printf "$(%s_USERNAME)" $prefix) "password" (printf "$(%s_PASSWORD)" $prefix) -}}
    {{- range $part := splitList "." (lower $host) | reverse -}}
      {{- $node = dict $part $node -}}
    {{- end -}}
    {{- $registries = merge $registries $node -}}
  {{- end -}}
  {{- if $registries -}}
    {{- $_ := set $wave "registries" $registries -}}
  {{- end -}}
  {{- if $wave -}}
    {{- dict "wave" $wave | toJson -}}
  {{- end -}}
{{- end -}}

{{/*
Return the name of the Secret holding the credentials of a registry, given a dict with the registry
`config` and the root `context`: the existing Secret when set, the chart Secret otherwise.
*/}}
{{- define "wave.build.registrySecretName" -}}
  {{- if .config.existingSecretName -}}
    {{- tpl .config.existingSecretName .context -}}
  {{- else -}}
    {{- include "common.names.fullname" .context -}}
  {{- end -}}
{{- end -}}

{{/*
Return the name of the Secret holding the blob cache credentials, and the keys of the access key and
of the secret key in it. The chart Secret is used unless an existing Secret is set.
*/}}
{{- define "wave.blobCache.secretName" -}}
  {{- if .Values.blobCache.existingSecretName -}}
    {{- tpl .Values.blobCache.existingSecretName . -}}
  {{- else -}}
    {{- include "common.names.fullname" . -}}
  {{- end -}}
{{- end -}}
{{- define "wave.blobCache.accessKeyKey" -}}
  {{- if .Values.blobCache.existingSecretName -}}
    {{- default "accessKey" .Values.blobCache.existingSecretAccessKeyKey -}}
  {{- else -}}
    WAVE_BLOB_CACHE_STORAGE_ACCESS_KEY
  {{- end -}}
{{- end -}}
{{- define "wave.blobCache.secretKeyKey" -}}
  {{- if .Values.blobCache.existingSecretName -}}
    {{- default "secretKey" .Values.blobCache.existingSecretSecretKeyKey -}}
  {{- else -}}
    WAVE_BLOB_CACHE_STORAGE_SECRET_KEY
  {{- end -}}
{{- end -}}

{{/*
Return the AWS EFS file system id backing the build workspace. It is required when build is enabled.
*/}}
{{- define "wave.build.efsId" -}}
{{- required "build.awsEfsId is required when build.enabled is true" .Values.build.awsEfsId -}}
{{- end -}}

{{/*
Return the CSI volume handle of the build workspace: the EFS file system id, followed by the access
point id when one is set (`<file system id>::<access point id>`).
*/}}
{{- define "wave.build.efsVolumeHandle" -}}
  {{- with .Values.build.awsEfsAccessPointId -}}
    {{- printf "%s::%s" (include "wave.build.efsId" $) . -}}
  {{- else -}}
    {{- include "wave.build.efsId" . -}}
  {{- end -}}
{{- end -}}

{{/*
Return the name of the StorageClass of the build workspace. StorageClasses and PersistentVolumes are
cluster scoped, so the release namespace is part of their names: this lets the same release name be
installed in several namespaces of one cluster.
*/}}
{{- define "wave.build.storageClassName" -}}
  {{- printf "%s-%s-efs" (include "common.names.namespace" .) (include "common.names.fullname" .) -}}
{{- end -}}

{{/*
Return the name of a PersistentVolume of the build workspace, given a dict with the `index` of the
namespace it serves and the root `context`. Cluster scoped, see `wave.build.storageClassName`.
*/}}
{{- define "wave.build.persistentVolumeName" -}}
  {{- printf "%s-%s-build" (include "common.names.namespace" .context) (include "common.names.fullname" .context) -}}
  {{- if .index -}}-{{ .index }}{{- end -}}
{{- end -}}

{{/*
Return the name of the PersistentVolumeClaim of the build workspace. It is the same in every
namespace, because Wave takes a single claim name that is used in both the Wave and the build
namespaces.
*/}}
{{- define "wave.build.pvcName" -}}
  {{- printf "%s-build" (include "common.names.fullname" .) -}}
{{- end -}}

{{/*
Return the name of the secret containing the database password.
*/}}
{{- define "wave.database.existingSecret" -}}
  {{- printf "%s" (tpl .Values.database.existingSecretName .) -}}
{{- end -}}
{{- define "wave.database.existingSecret.secretName" -}}
  {{- include "wave.database.existingSecret" . | default (include "common.names.fullname" .) -}}
{{- end -}}

{{- define "wave.database.existingSecret.secretKey" -}}
  {{- if (include "wave.database.existingSecret" .) -}}
    {{- printf "%s" (tpl .Values.database.existingSecretKey .) | default "WAVE_DB_PASSWORD" -}}
  {{- else -}}
    {{- printf "WAVE_DB_PASSWORD" -}}
  {{- end -}}
{{- end -}}

{{/*
Return the PostgreSQL URI.
*/}}
{{- define "wave.database.uri" -}}
  {{- $options := list -}}
  {{- range .Values.database.connectionOptions -}}
    {{- $options = append $options (tpl . $) -}}
  {{- end -}}
  {{- /* enableTls requires TLS, unless the user chooses an sslmode */ -}}
  {{- $hasSslmode := false -}}
  {{- range $options -}}
    {{- if hasPrefix "sslmode=" . -}}{{- $hasSslmode = true -}}{{- end -}}
  {{- end -}}
  {{- if and (.Values.database.enableTls | toString | eq "true") (not $hasSslmode) -}}
    {{- $options = prepend $options "sslmode=require" -}}
  {{- end -}}
  {{- printf "jdbc:postgresql://%s:%d/%s%s"
  (tpl .Values.database.host .)
  (.Values.database.port | int)
  (tpl .Values.database.name .)
  (ternary (printf "?%s" (join "&" $options)) "" (gt (len $options) 0))
  -}}
{{- end -}}

{{/*
Return the Redis URI for the wait-for-redis init container.
*/}}
{{- define "wave.redis.uri" -}}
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
{{- define "wave.redis.existingSecret" -}}
  {{- printf "%s" (tpl .Values.redis.existingSecretName .) -}}
{{- end -}}
{{- define "wave.redis.existingSecret.secretName" -}}
  {{- include "wave.redis.existingSecret" . | default (include "common.names.fullname" .) -}}
{{- end -}}

{{/*
Build the Wave micronaut envs list: always ensure required environments are present.
*/}}
{{- define "wave.micronautEnvs" -}}
  {{- $list := .Values.micronautEnvironments -}}
  {{/* Always make sure the required micronaut environments are added to the list */}}
  {{- $list = append $list "postgres" -}}
  {{- $list = append $list "redis" -}}

  {{/* The build features replace the "lite" environment, and need "k8s" for the in-cluster build client */}}
  {{- if .Values.build.enabled -}}
    {{- $list = without $list "lite" -}}
    {{- $list = concat $list (list "k8s" "rate-limit") -}}
  {{- end -}}

  {{- uniq $list | join "," | quote -}}
{{- end -}}

{{- define "wave.redis.existingSecret.secretKey" -}}
  {{- if (include "wave.redis.existingSecret" .) -}}
    {{- printf "%s" (tpl .Values.redis.existingSecretKey .) | default "REDIS_PASSWORD" -}}
  {{- else -}}
    {{- printf "REDIS_PASSWORD" -}}
  {{- end -}}
{{- end -}}

{{/*
Return this chart's primary ingress hostname. See parent platform chart's `_helpers.tpl` for
usage notes — `'{{ include "seqera.ingress.host" . }}'` in `global.ingress.annotations` resolves
to each chart's own domain at render time.
*/}}
{{- define "seqera.ingress.host" -}}
{{- tpl .Values.global.waveDomain . -}}
{{- end -}}
