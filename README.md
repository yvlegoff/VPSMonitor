# VPSMonitor

App macOS native (SwiftUI) pour surveiller un ou plusieurs VPS depuis la
barre de menus — CPU, RAM, disque, swap, services, conteneurs Docker,
certificats SSL, erreurs HTTP récentes. Popover compact façon Control Center,
dashboard détaillé, mise à jour automatique.

## Fonctionnalités

- Icône barre de menus avec indicateur d'état coloré (vert/orange/rouge)
- Popover compact : CPU/RAM/disque par serveur, sparklines, services
- Dashboard détaillé par serveur
- Détection de crash-loop (compteur de redémarrages systemd)
- Expiration des certificats SSL
- Erreurs HTTP 5xx récentes (logs nginx)
- Rafraîchissement automatique, cache local, mode dégradé si serveur injoignable
- Lancement au démarrage de macOS
- Aucune dépendance tierce — SwiftUI + AppKit uniquement

## Connexion aux serveurs

Deux méthodes, choisies par serveur dans les Réglages :

- **SSH avec clé dédiée verrouillée** (recommandé) — rien à installer en
  permanence côté serveur, aucun port ouvert. Voir [SETUP.md](SETUP.md).
- **Agent HTTP** — pour exposer les métriques à d'autres outils. Voir
  [agent/README.md](agent/README.md).

Les secrets (clés, tokens) ne sont jamais stockés dans l'app : SSH utilise
tes clés existantes (`~/.ssh`), et l'agent HTTP stocke son token dans le
Keychain macOS.

## Installer

### DMG (le plus simple)

[Télécharger la dernière version](https://github.com/yvlegoff/VPSMonitor/releases/latest) —
ouvre le `.dmg`, glisse VPSMonitor dans Applications. L'app n'est pas notariée
par Apple (pas de compte développeur payant) : au premier lancement, macOS
bloquera l'ouverture — fais **clic droit → Ouvrir** au lieu du double-clic.

### Depuis les sources

```bash
git clone <url-de-ce-repo>
cd VPSMonitor
./install.sh
```

Construit l'app et l'installe dans `/Applications`. Nécessite les outils de
développement Apple (`xcode-select --install` suffit, Xcode complet pas
obligatoire).

### DMG

```bash
./make-dmg.sh
```

Génère `VPSMonitor.dmg` — fenêtre d'installation classique glisser-déposer.

## Développement

```bash
swift build            # compile
./build-app.sh          # empaquette en .app (bundle nécessaire pour
                         # MenuBarExtra et les notifications macOS)
open build/VPSMonitor.app
```

Architecture : `AppState` (état + orchestration), `MetricsCollector` (polling
par serveur, providers interchangeables), `MetricsCache` (dernier snapshot par
serveur), UI en SwiftUI pilotée par AppKit (`AppDelegate` gère `NSStatusItem`
+ `NSPanel` custom pour des coins d'angle propres, impossible avec
`MenuBarExtra` seul).

## Licence

[PolyForm Noncommercial 1.0.0](LICENSE) — usage personnel, associatif,
éducatif et de recherche libre. **Usage commercial interdit** sans accord
préalable. Contacte-moi si tu veux l'utiliser dans un contexte commercial.
