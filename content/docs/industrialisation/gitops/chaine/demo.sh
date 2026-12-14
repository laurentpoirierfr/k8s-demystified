#!/usr/bin/env bash
# Chapitre V.3.1 : de git à l'image, la chaîne d'intégration.
#   ./demo.sh          (gh connecté à GitHub ; podman ou skopeo)
#
# La boutique est construite par GitHub Actions
# (.github/workflows/boutique.yml). Sans rien relancer :
# 1. les dernières exécutions du workflow, et leur durée ;
# 2. les étapes de la publication de la 0.4.0 ;
# 3. l'image publiée sur GHCR : ses architectures, son empreinte.
set -euo pipefail
cd "$(dirname "$0")"

DEPOT=laurentpoirierfr/k8s-demystified
IMAGE=ghcr.io/laurentpoirierfr/boutique
titre() { printf '\n== %s\n' "$1"; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

titre "1. Les dernières exécutions du workflow boutique"
gh run list -R "$DEPOT" --workflow boutique.yml --limit 8 \
	--json headBranch,event,conclusion,createdAt,updatedAt | python3 -c '
import json, sys
from datetime import datetime
print("  %-17s %-8s %-9s %-11s %s" % ("RÉFÉRENCE", "QUOI", "RÉSULTAT", "LE", "DURÉE"))
for r in json.load(sys.stdin):
    d = lambda k: datetime.fromisoformat(r[k].replace("Z", "+00:00"))
    s = int((d("updatedAt") - d("createdAt")).total_seconds())
    quoi = "tag" if r["headBranch"].startswith("boutique-v") else "branche"
    print("  %-17s %-8s %-9s %-11s %d min %02d s" % (r["headBranch"], quoi, r["conclusion"],
          r["createdAt"][:10], s // 60, s % 60))'

titre "2. La publication de la 0.4.0, étape par étape"
id=$(gh run list -R "$DEPOT" --workflow boutique.yml --branch boutique-v0.4.0 --limit 1 \
	--json databaseId --jq '.[0].databaseId')
gh run view "$id" -R "$DEPOT" --json jobs | python3 -c '
import json, sys
from datetime import datetime
d = lambda t: datetime.fromisoformat(t.replace("Z", "+00:00"))
for j in json.load(sys.stdin)["jobs"]:
    s = int((d(j["completedAt"]) - d(j["startedAt"])).total_seconds())
    print("  tâche %-6s %s, %d s" % (j["name"], j["conclusion"], s))
    for e in j["steps"]:
        if e["name"].startswith(("Set up job", "Complete job", "Post ")):
            continue
        s = int((d(e["completedAt"]) - d(e["startedAt"])).total_seconds())
        print("    %-48s %4d s" % (e["name"][:48], s))'

titre "3. L'image publiée"
manifeste() {
	if command -v skopeo >/dev/null; then skopeo inspect --raw "docker://$1"
	else podman manifest inspect "$1"; fi
}
for t in 0.4.0 latest; do
	manifeste "$IMAGE:$t" >"$tmp/$t.json"
done
python3 - "$tmp/0.4.0.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
print("  boutique:0.4.0, une liste de manifestes (%s) :" % m["mediaType"].split(".")[-1])
for x in m["manifests"]:
    p = x["platform"]
    if p["architecture"] != "unknown":
        print("    %s/%-6s %s…" % (p["os"], p["architecture"], x["digest"][:19]))
PY
if cmp -s "$tmp/0.4.0.json" "$tmp/latest.json"; then
	echo "  latest : la même liste, au même moment (le dernier tag publié)"
else
	echo "  latest : une autre liste"
fi
