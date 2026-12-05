# Quick Message D2D — App de conductores

App Flutter para conductores de visitas de cobranza domiciliaria (D2D). Backend en
Firebase (`quick-message-dc139` en producción). El panel web de administración está en
el repositorio hermano `quick_message_web`.

## Empezar

```bash
flutter pub get
flutter run -d <dispositivo>
```

## Documentación

| Archivo | Contenido |
|---|---|
| [CLAUDE.md](CLAUDE.md) | Guía del proyecto: entornos, comandos, arquitectura y decisiones abiertas (también la leen otros asistentes de IA vía `AGENTS.md` y `.github/copilot-instructions.md`) |
| [docs/PLANEACION_RUTAS.md](docs/PLANEACION_RUTAS.md) | Planeación de rutas en el servidor y navegación parada por parada |
| [docs/HALLAZGOS_PANEL_WEB.md](docs/HALLAZGOS_PANEL_WEB.md) | Problemas del panel web pendientes de corregir |
| [scripts/README.md](scripts/README.md) | Build de release y otros scripts |
