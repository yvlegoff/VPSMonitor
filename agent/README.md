# VPSMonitor agent HTTP — déploiement (méthode alternative)

> **Pour la plupart des cas, préfère [SETUP.md](../SETUP.md) — SSH avec clé
> dédiée verrouillée.** Zéro port ouvert, zéro token à gérer, rien qui tourne
> en permanence côté serveur.
>
> Cette méthode HTTP reste utile si tu veux exposer les métriques à autre chose
> qu'à l'app (un dashboard web tiers, un autre outil) ou si SSH n'est pas
> praticable dans ton contexte.

Petit exporteur de métriques en JSON, sans dépendances (Python 3.7+, stdlib only).
Un fichier : `vps-agent.py`. À installer sur **chaque** VPS.

## 1. Copier l'agent

```bash
sudo mkdir -p /opt/vps-agent
sudo cp vps-agent.py /opt/vps-agent/
sudo chmod +x /opt/vps-agent/vps-agent.py
```

## 2. Générer un token (unique par VPS)

```bash
openssl rand -hex 32
```
Garde-le : tu le colleras dans l'app (stocké dans le Keychain macOS).

## 3. Service systemd

`/etc/systemd/system/vps-agent.service` :

```ini
[Unit]
Description=VPSMonitor agent
After=network.target

[Service]
Environment=AGENT_TOKEN=colle_ton_token_ici
Environment=AGENT_HOST=127.0.0.1
Environment=AGENT_PORT=9107
Environment=AGENT_DISK=/
Environment=AGENT_SERVICES=nginx,docker,postgresql,redis-server
ExecStart=/usr/bin/python3 /opt/vps-agent/vps-agent.py
Restart=always
User=root
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
```

> `User=root` seulement si tu veux lire l'état de `docker`/`systemctl` sans droits
> spéciaux. Sinon, mets un user dédié dans les groupes `docker` + accès systemctl.

Active :

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now vps-agent
sudo systemctl status vps-agent
```

## 4. Exposer via nginx + TLS (recommandé)

L'agent écoute sur `127.0.0.1:9107` — **jamais** exposé direct. nginx (que tu as
déjà, avec tes certs SSL) fait proxy TLS + garde le token de bout en bout.

Bloc serveur (adapte le domaine / sous-domaine) :

```nginx
location /vps-metrics {
    proxy_pass http://127.0.0.1:9107/metrics;
    proxy_set_header Authorization $http_authorization;
}
```

L'app appellera alors : `https://ton-domaine/vps-metrics`

### Alternative sans nginx : tunnel SSH

Si tu préfères ne rien exposer, tunnel depuis le Mac :

```bash
ssh -N -L 9107:127.0.0.1:9107 user@vps01
```
Et pointe l'app sur `http://127.0.0.1:9107/metrics` (un tunnel par VPS, ports différents).

## 5. Tester

```bash
curl -H "Authorization: Bearer TON_TOKEN" http://127.0.0.1:9107/metrics
```
Doit renvoyer un JSON avec `cpuPercent`, `ramUsedPercent`, `services`, `containers`, etc.

## Contrat JSON (pour info)

```json
{
  "cpuPercent": 12.3,
  "ramUsedPercent": 41.0,
  "diskUsedPercent": 67.0,
  "swapUsedPercent": 3.1,
  "cpuTempCelsius": 45.0,
  "nvmeTempCelsius": 65.8,
  "load": {"one": 0.4, "five": 0.3, "fifteen": 0.2},
  "uptimeSeconds": 864000,
  "services": [{"name": "nginx", "running": true, "detail": null}],
  "containers": [{"name": "app-web", "image": "app:latest", "state": "running", "cpuPercent": null, "ramMB": null}],
  "jobs": []
}
```

C'est exactement ce que `AgentHTTPProvider` (`AgentSnapshotDTO`) décode côté app.

`cpuTempCelsius` et `nvmeTempCelsius` valent `null` — ou sont carrément absents,
l'app décode les deux pareil — sur toute machine virtualisée : l'hyperviseur ne
présente aucun capteur à ses invités. Ils ne remontent que sur du matériel
physique, où `coretemp`/`k10temp` publie le paquet CPU et le contrôleur NVMe sa
température composite. L'app masque simplement les jauges correspondantes.
