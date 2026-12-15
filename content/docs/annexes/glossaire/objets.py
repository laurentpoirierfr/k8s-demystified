"""Annexe A : met en forme `kubectl api-resources` (lu sur l'entrée) pour
les types demandés. Appelé par objets.sh."""
import sys

lignes = sys.stdin.read().splitlines()
tete = lignes[0]
cols = [tete.index(c) for c in ("NAME", "SHORTNAMES", "APIVERSION", "NAMESPACED", "KIND")]


def champs(ligne):
    bornes = cols + [len(ligne) + 1]
    return [ligne[bornes[i]:bornes[i + 1]].strip() for i in range(5)]


types = {}
for ligne in lignes[1:]:
    _, court, version, ns, kind = champs(ligne)
    groupe = version.rsplit("/", 1)[0] if "/" in version else ""
    types.setdefault(kind, []).append((groupe, court, version, ns))

print("  %-24s %-8s %-32s %s" % ("OBJET", "COURT", "API", "ESPACE"))
for demande in sys.argv[1:]:
    kind, _, groupe = demande.partition(":")
    choix = [t for t in types.get(kind, []) if not groupe or t[0] == groupe]
    if not choix:
        print("  %-24s absent du cluster" % kind)
        continue
    _, court, version, ns = choix[0]
    court = court.split(",")[0] or "-"
    print("  %-24s %-8s %-32s %s" % (kind, court, version, "oui" if ns == "true" else "non"))
