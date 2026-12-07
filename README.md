# ia-cortex

Cerebro local para Claude Code y OpenCode.

## 🇪🇸 Español

ia-cortex crea una memoria compartida en Markdown que usan Claude Code y OpenCode. En lugar de empezar de cero en cada sesión, la IA consulta un índice corto con lo que ya sabe de tu equipo, tus proyectos y los problemas resueltos, y solo abre las notas detalladas cuando las necesita. Así gasta menos tokens.

**Qué hace el instalador**
- Crea la carpeta del cortex (por defecto `/mnt/work/ia-cortex`, se puede cambiar).
- Conecta el cortex a Claude Code (`~/.claude/CLAUDE.md`) y a OpenCode (`opencode.json`) sin tocar el resto de tu configuración.
- Guarda una copia de tu configuración actual en `backup-configs/` antes de cambiar nada.
- Te enseña el plan y espera tu confirmación.
- Opcional: lo convierte en repo git y lo sube a GitHub como privado para sincronizarlo entre equipos.

**Uso**
```bash
./instalar-ia-cortex.sh      # instalar o cambiar de ruta
./desinstalar-ia-cortex.sh   # desconectar (no borra tus notas)
```

Nunca guarda credenciales, tokens ni conversaciones.

## 🇬🇧 English

ia-cortex creates a shared Markdown memory used by Claude Code and OpenCode. Instead of starting from scratch every session, the AI checks a short index of what it already knows about your machine, your projects and the problems you've already solved, and only opens detailed notes when it needs them. That keeps token usage low.

**What the installer does**
- Creates the cortex folder (default `/mnt/work/ia-cortex`, configurable).
- Connects the cortex to Claude Code (`~/.claude/CLAUDE.md`) and OpenCode (`opencode.json`) without touching the rest of your configuration.
- Backs up your current configuration to `backup-configs/` before changing anything.
- Shows you the plan and waits for your confirmation.
- Optional: turns it into a git repo and pushes it to GitHub as private, so you can sync it across machines.

**Usage**
```bash
./instalar-ia-cortex.sh      # install or change location
./desinstalar-ia-cortex.sh   # disconnect (your notes are kept)
```

It never stores credentials, tokens or conversations.
