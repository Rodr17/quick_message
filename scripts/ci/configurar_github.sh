#!/usr/bin/env bash
# Configuración ÚNICA para que .github/workflows/release.yml publique versiones.
# Córrelo tú (necesita permisos de dueño en Google Cloud y en GitHub):
#
#   scripts/ci/configurar_github.sh
#
# Requiere: gcloud (con sesión de dueño de quick-message-dc139) y gh (GitHub CLI
# con sesión: `gh auth login`). Es idempotente: si algo ya existe, lo deja.
#
# Crea:
#   Google Cloud
#     - Cuenta de servicio github-publicador@ con permisos mínimos:
#         Storage (solo el bucket), Firestore (escribir config/app_version),
#         Crashlytics (símbolos).
#     - Workload Identity Federation: GitHub Actions de ESTE repo se autentica
#       sin llaves JSON.
#   GitHub
#     - Secrets: keystore y contraseñas (tomados de android/key.properties).
#     - Variables: GCP_WIF_PROVIDER, GCP_SA_EMAIL.
#     - Entorno "produccion" con tu aprobación obligatoria.
set -euo pipefail
cd "$(dirname "$0")/../.."

PROYECTO=quick-message-dc139
BUCKET=quick-message-dc139.firebasestorage.app
REPO=Rodr17/quick_message
SA_NOMBRE=github-publicador
SA="$SA_NOMBRE@$PROYECTO.iam.gserviceaccount.com"
POOL=github
PROVEEDOR=github-actions

NUMERO=$(gcloud projects describe "$PROYECTO" --format='value(projectNumber)')

echo "▶ Cuenta de servicio"
gcloud iam service-accounts describe "$SA" --project "$PROYECTO" >/dev/null 2>&1 \
  || gcloud iam service-accounts create "$SA_NOMBRE" --project "$PROYECTO" \
       --display-name "GitHub Actions: publicar versiones de la app"

echo "▶ Permisos mínimos"
gcloud storage buckets add-iam-policy-binding "gs://$BUCKET" \
  --member "serviceAccount:$SA" --role roles/storage.objectAdmin >/dev/null
for ROL in roles/datastore.user roles/firebasecrashlytics.admin roles/serviceusage.serviceUsageConsumer; do
  gcloud projects add-iam-policy-binding "$PROYECTO" --member "serviceAccount:$SA" --role "$ROL" \
    --condition=None >/dev/null
done

echo "▶ Workload Identity Federation (solo el repo $REPO)"
gcloud iam workload-identity-pools describe "$POOL" --project "$PROYECTO" --location global >/dev/null 2>&1 \
  || gcloud iam workload-identity-pools create "$POOL" --project "$PROYECTO" --location global \
       --display-name "GitHub Actions"
# Solo este repo, solo tags vX.Y.Z y solo el job del entorno "produccion" (el
# que tú apruebas) pueden pedir credenciales; cualquier otro workflow o rama, no.
CONDICION="assertion.repository == '$REPO' && assertion.ref.startsWith('refs/tags/v') && assertion.environment == 'produccion'"
if gcloud iam workload-identity-pools providers describe "$PROVEEDOR" --project "$PROYECTO" --location global \
  --workload-identity-pool "$POOL" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools providers update-oidc "$PROVEEDOR" --project "$PROYECTO" \
    --location global --workload-identity-pool "$POOL" --attribute-condition "$CONDICION" >/dev/null
else
  gcloud iam workload-identity-pools providers create-oidc "$PROVEEDOR" --project "$PROYECTO" \
    --location global --workload-identity-pool "$POOL" \
    --issuer-uri "https://token.actions.githubusercontent.com" \
    --attribute-mapping "google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.ref=assertion.ref" \
    --attribute-condition "$CONDICION"
fi
gcloud iam service-accounts add-iam-policy-binding "$SA" --project "$PROYECTO" \
  --role roles/iam.workloadIdentityUser \
  --member "principalSet://iam.googleapis.com/projects/$NUMERO/locations/global/workloadIdentityPools/$POOL/attribute.repository/$REPO" \
  >/dev/null
WIF="projects/$NUMERO/locations/global/workloadIdentityPools/$POOL/providers/$PROVEEDOR"

echo "▶ GitHub: variables y secrets"
prop() { grep -E "^$1=" android/key.properties | cut -d= -f2-; }
[ -f android/key.properties ] || { echo "❌ Falta android/key.properties"; exit 1; }
KEYSTORE=$(prop storeFile); KEYSTORE=${KEYSTORE/#\~/$HOME}
gh variable set GCP_WIF_PROVIDER --repo "$REPO" --body "$WIF"
gh variable set GCP_SA_EMAIL --repo "$REPO" --body "$SA"
base64 -w 0 "$KEYSTORE" | gh secret set RELEASE_KEYSTORE_BASE64 --repo "$REPO"
prop storePassword | gh secret set KEYSTORE_PASSWORD --repo "$REPO"
prop keyPassword | gh secret set KEY_PASSWORD --repo "$REPO"
prop keyAlias | gh secret set KEY_ALIAS --repo "$REPO"

echo "▶ GitHub: entorno 'produccion' con tu aprobación"
YO=$(gh api user -q .id)
gh api -X PUT "repos/$REPO/environments/produccion" --input - >/dev/null <<JSON
{"reviewers":[{"type":"User","id":$YO}],"prevent_self_review":false}
JSON

echo
echo "✅ Listo. Para publicar: sube la versión en pubspec.yaml, agrega sus novedades en"
echo "   CHANGELOG.md, haz push y luego: git tag vX.Y.Z && git push origin vX.Y.Z"
