#!/usr/bin/env python3
"""Transforme la sortie brute d'un programme plein écran (k9s…) en image SVG.

    capture-terminal.py sortie.raw capture.svg [colonnes lignes]

La sortie brute est celle de `script` (util-linux). Un petit interpréteur
rejoue les séquences d'échappement utiles (positionnement du curseur,
couleurs, effacements) sur une grille de caractères, puis dessine le dernier
écran : un rectangle par plage de fond, un texte par plage de couleur.
Aucune dépendance hors de la bibliothèque standard.
"""
import html
import re
import sys
import unicodedata

PALETTE16 = [
    "#000000", "#cd3131", "#0dbc79", "#e5e510", "#2472c8", "#bc3fbc", "#11a8cd", "#e5e5e5",
    "#666666", "#f14c4c", "#23d18b", "#f5f543", "#3b8eea", "#d670d6", "#29b8db", "#ffffff",
]
FOND, TEXTE = "#1e1e2e", "#d4d4d4"


def couleur256(n):
    if n < 16:
        return PALETTE16[n]
    if n < 232:
        n -= 16
        niv = [0, 95, 135, 175, 215, 255]
        return "#%02x%02x%02x" % (niv[n // 36], niv[n // 6 % 6], niv[n % 6])
    g = 8 + (n - 232) * 10
    return "#%02x%02x%02x" % (g, g, g)


class Ecran:
    def __init__(self, cols, lignes):
        self.cols, self.lignes = cols, lignes
        self.x = self.y = 0
        self.style = self.neutre()
        self.grille = [[(" ", self.neutre()) for _ in range(cols)] for _ in range(lignes)]

    @staticmethod
    def neutre():
        return {"fg": None, "bg": None, "gras": False, "inverse": False}

    def efface(self, y0, x0, y1, x1):
        for y in range(y0, y1 + 1):
            for x in range(x0 if y == y0 else 0, (x1 if y == y1 else self.cols - 1) + 1):
                self.grille[y][x] = (" ", dict(self.style, gras=False))

    def ecrit(self, c):
        if self.x >= self.cols:
            self.x, self.y = 0, min(self.y + 1, self.lignes - 1)
        self.grille[self.y][self.x] = (c, dict(self.style))
        self.x += 1
        # emoji et idéogrammes occupent deux colonnes : la seconde reste vide
        if unicodedata.east_asian_width(c) in ("W", "F") and self.x < self.cols:
            self.grille[self.y][self.x] = ("", dict(self.style))
            self.x += 1

    def sgr(self, params):
        p = [int(v) if v else 0 for v in params.split(";")] if params else [0]
        i = 0
        while i < len(p):
            v = p[i]
            if v == 0:
                self.style = self.neutre()
            elif v == 1:
                self.style["gras"] = True
            elif v == 22:
                self.style["gras"] = False
            elif v == 7:
                self.style["inverse"] = True
            elif v == 27:
                self.style["inverse"] = False
            elif v in (38, 48):
                cle = "fg" if v == 38 else "bg"
                if p[i + 1:i + 2] == [2]:
                    self.style[cle] = "#%02x%02x%02x" % tuple(p[i + 2:i + 5])
                    i += 4
                elif p[i + 1:i + 2] == [5]:
                    self.style[cle] = couleur256(p[i + 2])
                    i += 2
            elif v == 39:
                self.style["fg"] = None
            elif v == 49:
                self.style["bg"] = None
            elif 30 <= v <= 37 or 90 <= v <= 97:
                self.style["fg"] = PALETTE16[v - 30 if v < 90 else v - 82]
            elif 40 <= v <= 47 or 100 <= v <= 107:
                self.style["bg"] = PALETTE16[v - 40 if v < 100 else v - 92]
            i += 1

    def rejoue(self, flux):
        jeton = re.compile(r"\x1b\[([0-9;?]*)([A-Za-z@])|\x1b[()][0-9A-Za-z]|\x1b[=>78DME]|([\r\n\b\t])|([^\x1b\r\n\b\t\x00-\x08\x0b-\x1f])")
        for m in jeton.finditer(flux):
            params, final, ctrl, car = m.group(1), m.group(2), m.group(3), m.group(4)
            if car:
                self.ecrit(car)
            elif ctrl == "\r":
                self.x = 0
            elif ctrl == "\n":
                self.y = min(self.y + 1, self.lignes - 1)
            elif ctrl == "\b":
                self.x = max(self.x - 1, 0)
            elif final:
                n = [int(v) if v.isdigit() else 0 for v in params.lstrip("?").split(";")] if params else []
                un = (n[0] if n and n[0] else 1)
                if final == "H" or final == "f":
                    self.y = min(max((n[0] if n and n[0] else 1) - 1, 0), self.lignes - 1)
                    self.x = min(max((n[1] if len(n) > 1 and n[1] else 1) - 1, 0), self.cols - 1)
                elif final == "m":
                    self.sgr(params)
                elif final == "J":
                    mode = n[0] if n else 0
                    if mode == 0:
                        self.efface(self.y, self.x, self.lignes - 1, self.cols - 1)
                    elif mode == 1:
                        self.efface(0, 0, self.y, self.x)
                    else:
                        self.efface(0, 0, self.lignes - 1, self.cols - 1)
                elif final == "K":
                    mode = n[0] if n else 0
                    if mode == 0:
                        self.efface(self.y, self.x, self.y, self.cols - 1)
                    elif mode == 1:
                        self.efface(self.y, 0, self.y, self.x)
                    else:
                        self.efface(self.y, 0, self.y, self.cols - 1)
                elif final == "A":
                    self.y = max(self.y - un, 0)
                elif final == "B":
                    self.y = min(self.y + un, self.lignes - 1)
                elif final == "C":
                    self.x = min(self.x + un, self.cols - 1)
                elif final == "D":
                    self.x = max(self.x - un, 0)
                elif final == "G":
                    self.x = min(un - 1, self.cols - 1)
                elif final == "d":
                    self.y = min(un - 1, self.lignes - 1)
                # les modes (h, l) et le reste n'affectent pas l'image

    def svg(self, titre):
        global FOND
        # le fond de la fenêtre : le fond le plus fréquent de l'écran
        fonds = [s["bg"] for ligne in self.grille for _, s in ligne if s["bg"] and not s["inverse"]]
        if fonds:
            FOND = max(set(fonds), key=fonds.count)
        cw, ch, haut = 8.4, 18, 30  # cellule, et barre de fenêtre
        w, h = round(self.cols * cw + 24), round(self.lignes * ch + haut + 14)
        out = [
            f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img" aria-labelledby="titre">',
            f'  <title id="titre">{html.escape(titre)}</title>',
            '  <style>text{font-family:ui-monospace,"SFMono-Regular","DejaVu Sans Mono",Menlo,Consolas,monospace;font-size:13.5px;white-space:pre}</style>',
            f'  <rect width="{w}" height="{h}" rx="8" fill="{FOND}"/>',
            '  <circle cx="18" cy="15" r="5.5" fill="#ff5f57"/><circle cx="36" cy="15" r="5.5" fill="#febc2e"/><circle cx="54" cy="15" r="5.5" fill="#28c840"/>',
        ]
        for y, ligne in enumerate(self.grille):
            ty = haut + y * ch
            x = 0
            while x < self.cols:  # fonds
                c, s = ligne[x]
                bg = (s["fg"] or TEXTE) if s["inverse"] else s["bg"]
                x0 = x
                while x < self.cols and ((ligne[x][1]["fg"] or TEXTE) if ligne[x][1]["inverse"] else ligne[x][1]["bg"]) == bg:
                    x += 1
                if bg:
                    out.append(f'  <rect x="{12 + x0 * cw:.1f}" y="{ty}" width="{(x - x0) * cw:.1f}" height="{ch}" fill="{bg}"/>')
            x = 0
            while x < self.cols:  # textes
                c, s = ligne[x]
                fg = (s["bg"] or FOND) if s["inverse"] else (s["fg"] or TEXTE)
                cle = (fg, s["gras"])
                x0, morceau = x, ""
                while x < self.cols and (((ligne[x][1]["bg"] or FOND) if ligne[x][1]["inverse"] else (ligne[x][1]["fg"] or TEXTE)), ligne[x][1]["gras"]) == cle:
                    morceau += ligne[x][0]
                    x += 1
                if morceau.strip():
                    gras = ' font-weight="bold"' if s["gras"] else ""
                    out.append(f'  <text x="{12 + x0 * cw:.1f}" y="{ty + 13.5}" fill="{fg}"{gras} textLength="{(x - x0) * cw:.1f}" lengthAdjust="spacingAndGlyphs">{html.escape(morceau)}</text>')
        out.append("</svg>")
        return "\n".join(out) + "\n"


def main():
    brut, svg = sys.argv[1], sys.argv[2]
    cols = int(sys.argv[3]) if len(sys.argv) > 3 else 130
    lignes = int(sys.argv[4]) if len(sys.argv) > 4 else 30
    titre = sys.argv[5] if len(sys.argv) > 5 else "Capture d'écran d'un terminal"
    flux = open(brut, "rb").read().decode("utf-8", "replace")
    flux = flux.split("\n", 1)[1] if flux.startswith("Script ") else flux  # en-tête de script
    fin = flux.rfind("\nScript ")  # ligne de fin de script
    if fin != -1 and len(flux) - fin < 300:
        flux = flux[:fin]
    e = Ecran(cols, lignes)
    e.rejoue(flux)
    open(svg, "w", encoding="utf-8").write(e.svg(titre))


if __name__ == "__main__":
    main()
