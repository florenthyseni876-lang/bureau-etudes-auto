#!/usr/bin/env python3
"""Relais UDP entre deux jeux sur cet ordinateur : chaque paquet est retardé, parfois perdu, parfois doublé par un autre.
Usage : relais_degrade.py PORT_ICI PORT_DE_L_HOTE [délai ms] [écart ms] [pertes %]   (dans chaque sens ; l'écart met les paquets en désordre)
À la fin (signal) ou toutes les 5 s, il écrit ses comptes : reçus, perdus, arrivés après un paquet parti plus tard."""
import heapq, random, select, socket, sys, time

ici, hote = int(sys.argv[1]), int(sys.argv[2])
delai, ecart, pertes = (float(x) for x in (sys.argv[3:6] + ["150", "50", "3"][len(sys.argv) - 3:]))
hasard = random.Random(7)
entree = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
entree.bind(("127.0.0.1", ici))
vers_hote = {}                     # adresse de l'invité → prise qui parle à l'hôte pour lui
file, n, dernier = [], 0, {}
recus = perdus = desordre = 0
bilan = time.monotonic() + 5
while True:
    maintenant = time.monotonic()
    attente = max(0.0, min(file[0][0] - maintenant, 0.5)) if file else 0.5
    prets, _, _ = select.select([entree] + list(vers_hote.values()), [], [], attente)
    for p in prets:
        try:
            octets, de = p.recvfrom(65535)
        except OSError:
            continue                # l'autre bout est fermé
        recus += 1
        if p is entree:
            if de not in vers_hote:
                s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                s.bind(("127.0.0.1", 0))
                vers_hote[de] = s
            sortie, a, sens = vers_hote[de], ("127.0.0.1", hote), 0
        else:
            a = next(k for k, v in vers_hote.items() if v is p)
            sortie, sens = entree, 1
        if hasard.random() * 100 < pertes:
            perdus += 1
            continue
        n += 1
        heapq.heappush(file, (time.monotonic() + max(0.0, delai + hasard.uniform(-ecart, ecart)) / 1000, n, octets, sortie, a, sens))
    while file and file[0][0] <= time.monotonic():
        _, k, octets, sortie, a, sens = heapq.heappop(file)
        if k < dernier.get(sens, 0):
            desordre += 1
        dernier[sens] = max(k, dernier.get(sens, 0))
        try:
            sortie.sendto(octets, a)
        except OSError:
            pass
    if time.monotonic() > bilan:
        bilan += 5
        print(f"RELAIS recus {recus} perdus {perdus} desordre {desordre}", flush=True)
