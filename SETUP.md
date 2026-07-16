# Brancher un VPS sur VPSMonitor

Méthode recommandée : **SSH avec une clé dédiée, verrouillée en lecture seule**.
Rien à installer en permanence côté serveur à part un seul script, aucun port
ouvert, aucun token à gérer — et même si la clé fuite un jour, elle ne peut
rien faire d'autre que lire des métriques.

## Vue d'ensemble

```
Ton Mac                              Le VPS
┌─────────────┐   ssh (clé dédiée)   ┌──────────────────────────┐
│  VPSMonitor │ ───────────────────▶ │ /usr/local/bin/           │
│             │ ◀─────────────────── │   vps-monitor-snapshot    │
└─────────────┘   JSON métriques     │ (verrouillé, lecture seule)│
                                      └──────────────────────────┘
```

L'app lance `ssh <destination>`. Sur le serveur, `authorized_keys` force
l'exécution d'**un seul script fixe** quelle que soit la commande envoyée —
la clé ne peut donc jamais ouvrir de shell, ni lire d'autres fichiers.

---

## Étape 1 — Générer une clé SSH dédiée (sur ton Mac)

Une clé **par usage**, jamais ta clé de déploiement/admin habituelle.

```bash
ssh-keygen -t ed25519 -f ~/.ssh/vps_monitor -N "" -C vps_monitor
```

`-N ""` = sans passphrase. C'est volontaire et sûr *parce que* la clé sera
verrouillée à l'étape 3 — même sans passphrase, elle ne peut rien faire
d'autre que lancer le collecteur.

## Étape 2 — Déposer le script collecteur sur le VPS

Le script est dans ce dépôt : [`agent/vps-monitor-snapshot`](agent/vps-monitor-snapshot).
Il ne dépend que de Python 3 (déjà présent sur ~tous les VPS Linux).

Avec **ta clé habituelle** (celle qui a déjà accès au serveur) :

```bash
scp -i ~/.ssh/TA_CLE_HABITUELLE agent/vps-monitor-snapshot user@IP_DU_VPS:/tmp/
ssh -i ~/.ssh/TA_CLE_HABITUELLE user@IP_DU_VPS
```

Puis, **sur le VPS** :

```bash
sudo mv /tmp/vps-monitor-snapshot /usr/local/bin/vps-monitor-snapshot
sudo chmod +x /usr/local/bin/vps-monitor-snapshot
/usr/local/bin/vps-monitor-snapshot     # doit imprimer un JSON
```

Si ça sort du JSON (`{"cpuPercent": ...}`), c'est bon.

### Personnaliser le script pour ton serveur

Édite les constantes en haut du fichier (`sudo nano /usr/local/bin/vps-monitor-snapshot`) :

```python
SERVICES = ["nginx", "ton-service"]     # unités systemd à surveiller
DOMAINS = ["ton-domaine.com"]           # domaines dont on vérifie le cert SSL
NGINX_ACCESS_LOG = "/var/log/nginx/access.log"
ERRORS_WINDOW_MINUTES = 15              # fenêtre de comptage des erreurs 5xx
BACKUP_DIR = "/home/ubuntu/backups"     # dossier des backups ("" = désactivé)
CERTBOT_TIMER = "certbot.timer"         # timer du renouvellement SSL ("" = désactivé)
```

Ce que le collecteur remonte (et les alertes correspondantes dans l'app) :

| Métrique | Alerte |
|---|---|
| CPU / RAM / disque / swap / load / uptime | disque > 80 %, RAM > 90 %, CPU > 90 % soutenu (3 relevés) |
| Services systemd + compteur de redémarrages | service arrêté ; compteur en hausse entre deux checks (crash-loop) |
| Erreurs 5xx nginx (fenêtre glissante) | plus de 5 sur la fenêtre |
| Âge du dernier backup (entrée la plus récente de `BACKUP_DIR`) | plus de 26 h |
| Timer certbot | inactif (renouvellement SSL auto cassé) |
| Expiration des certificats SSL (lue sur le port 443) | moins de 21 j orange, moins de 7 j rouge |

## Étape 3 — Verrouiller la clé dédiée sur le VPS

Toujours dans la session SSH ouverte avec ta clé habituelle :

```bash
echo 'command="/usr/local/bin/vps-monitor-snapshot",no-pty,no-port-forwarding,no-x11-forwarding,no-agent-forwarding CONTENU_DE_TA_CLE_PUBLIQUE' >> ~/.ssh/authorized_keys
exit
```

Le `CONTENU_DE_TA_CLE_PUBLIQUE` vient de :
```bash
cat ~/.ssh/vps_monitor.pub
```
(sur ton Mac — c'est le fichier `.pub`, **jamais** la clé privée sans l'extension).

`command="..."` = sshd ignore ce que l'app envoie et lance toujours ce script.
Les `no-*` interdisent shell, tunnels, transfert d'agent. La clé ne peut
**que** produire du JSON en lecture seule.

## Étape 4 — Alias SSH pratique (sur ton Mac)

Ajoute dans `~/.ssh/config` :

```
Host mon-alias
    HostName IP_DU_VPS
    User ubuntu
    IdentityFile ~/.ssh/vps_monitor
    IdentitiesOnly yes
```

Teste :
```bash
ssh mon-alias
```
→ doit sortir le JSON direct (l'erreur `PTY allocation request failed` est
normale — c'est `no-pty` qui interdit le shell, pas un problème).

## Étape 5 — Ajouter le serveur dans l'app

Icône barre de menus → **Réglages…** → **Ajouter un serveur** :

| Champ | Valeur |
|---|---|
| Nom | ce que tu veux (ex: "VPS Prod") |
| Source | **SSH (recommandé)** |
| Destination | `mon-alias` (l'alias de l'étape 4) |

**Ajouter**. Le VPS remplace les serveurs de démo dans le popover.

---

## Dépannage

**`ssh mon-alias` demande un mot de passe** → la clé n'est pas bien ajoutée
côté serveur, ou le mauvais alias/chemin de clé dans `~/.ssh/config`.

**L'app affiche "Injoignable"** → teste `ssh mon-alias` dans le Terminal
d'abord. Si ça marche en Terminal mais pas dans l'app : vérifie que la clé
est bien **sans passphrase** (`ssh-keygen -y -f ~/.ssh/vps_monitor` doit
fonctionner sans rien demander).

**JSON incomplet ou `null` sur des champs** → vérifie les permissions du
script (`chmod +x`) et que l'utilisateur SSH a les droits de lire
`/proc`, lancer `systemctl is-active`, et éventuellement les logs nginx
(`sudo usermod -aG adm TON_USER` puis reconnexion, pour les 5xx).

**Ajouter un 2e VPS** → répète les étapes 1 à 5 avec une nouvelle clé dédiée
par serveur (`~/.ssh/vps_monitor_02`, etc.) — évite de réutiliser la même
clé partout, pour pouvoir en révoquer une sans toucher aux autres.
