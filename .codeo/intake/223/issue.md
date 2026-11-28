# Issue #223 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/223 |
| Branch | _none — intake_ |
| Updated | 2026-11-28 |

## Where this stands

Filed as #223 (labels `enhancement`, `priority: medium`; card in Backlog). Waiting for `/codeo:init`.

**Problem as understood:** a codeo container (the `home` container first of all) cannot tell which
physical machine, OS or network it is running on. Inside it, `hostname` prints the container's
own name (`codeo-home`, because `codeo-container.sh:118` runs `docker run --hostname "$name"`), and
the kernel is the Docker Desktop VM's (`7.0.14-linuxkit`, aarch64), not the host's. Nothing passes
the host's identity in at creation, by either launch path (`codeo` host command or VS Code's
`devcontainer.json`). The ask: the container records its host's identity at creation, and a new
skill, `/codeo:meta`, displays it.

## Questions

### Q1 — Which facts about the host should be recorded and shown?

**Why it matters:** sets the Key Requirements list, and some facts (network) change after the
container is created while others (machine name) do not.
**Options:** host machine name · host OS and version · host architecture / CPU / memory ·
Docker engine (Docker Desktop, OrbStack, Colima, Linux native) and version · host user ·
host network (LAN IP, Wi-Fi SSID, public IP / location) · the container's own facts (name,
image, codeo version, created time) · other.

**Answer:**
_(answered in conversation, see Notes)_

### Q2 — Is this for the `home` container only, or every codeo container and sbx sandbox?

**Why it matters:** home-only keeps the issue to one launch path; all of them means the issue
containers (`codeo-<N>`), the VS Code dev container and sbx sandboxes each have to carry it.

**Answer:**
_(answered in conversation, see Notes)_

### Q3 — Snapshot at creation, or live at the moment you ask?

**Why it matters:** a snapshot is captured when the host starts the container and can go stale
(laptop moves from home to office Wi-Fi; a volume restored on another machine). Live values need
the container to reach the host at query time, which a sealed container cannot do on its own.

**Answer:**
_(answered in conversation, see Notes)_

### Q4 — What is it for — display only, or also used by other skills?

**Why it matters:** if it's only for a human to read, the skill prints it and stops. If you want
it in the live-session signal, dossier log lines, session titles or `/codeo:doctor`, those
become requirements (or follow-up issues).

**Answer:**
_(answered in conversation, see Notes)_

### Q5 — Skill name and scope: `/codeo:meta`, or something else?

**Why it matters:** the name goes into the issue title and acceptance criteria.

**Answer:**
_(answered in conversation, see Notes)_

### Q6 — Anything sensitive that must not be recorded or shown?

**Why it matters:** public IP, SSID and host user name identify a person and place; dossiers and
the live-signal branch are pushed to GitHub.

**Answer:**
_(answered in conversation, see Notes)_

## Notes

**Answers the engineer gave in conversation:** Q1 my picks (machine name, host user, OS and
version, architecture, CPU and memory, engine and version, LAN IP and Wi-Fi name, plus the
container's own facts; public IP left out because it needs an outside service). Q2 all
containers if possible. Q3 captured at creation; report it later with a note that some facts may
be outdated. Q4 informative only. Q5 `/codeo:meta`. Q6 may be posted.

- Launch paths seen: `.devcontainer/codeo-container.sh:118` (`docker run`, host command) and
  `.devcontainer/devcontainer.json` (VS Code). Both would need to pass the host facts in.

## Outcome

Filed as #223: record the host a container runs on at creation and show it with `/codeo:meta`.
Informative only; snapshot at creation with a staleness note; all containers where the launch
path allows; public IP excluded.

## Log

- 2026-11-28 — Q1-Q6 raised
- 2026-11-28 — Q1-Q6 answered in conversation; draft approved
- 2026-11-28 — filed as #223
