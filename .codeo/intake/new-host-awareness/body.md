### Description
Every codeo container records, when it is created, the machine and network it runs on, and a new skill, `/codeo:meta`, displays that record. Today a session cannot say where it is actually running: `hostname` inside the `home` container prints the container's own name, and the kernel shown is Docker Desktop's VM, not the host's.

### Motivation / Context
An engineer with more than one machine, or a session resumed from another device, cannot tell from inside a container which host it is on. `.devcontainer/codeo-container.sh:118` starts containers with `--hostname "$name"`, and neither launch path (the `codeo` host command and `.devcontainer/devcontainer.json`) passes any host detail in. The information is informative only: nothing else depends on it.

### Key Requirements
- A container captures these host facts once, at creation: host machine name, host user, OS and version, architecture, CPU count and memory, container engine and its version, primary LAN IP address(es), and the Wi-Fi network name where the host exposes it. It also records its own facts: container name, image, codeo version, and the capture time.
- The public IP address is not captured; it needs a call to an outside service.
- Applies to every codeo container where the launch path allows it: the `home` container, the issue containers (`codeo-<N>`), the VS Code dev container and sbx sandboxes. Where a launch path cannot supply a fact, the skill says the fact is unknown rather than leaving it out.
- `/codeo:meta` prints the record, shows when it was captured, and states plainly that the record is a snapshot and the network facts in particular may be out of date (the container does not refresh it on restart).
- Read-only: the skill changes nothing and files nothing. It runs from any container, including `home`, without a workflow lock.
- Nothing in the record is secret, so it may appear in pushed files; the skill itself only displays it.

### Acceptance Criteria
- [ ] A container started by the `codeo` host command has the record, and `/codeo:meta` prints each captured fact and the capture time.
- [ ] A container started by the VS Code dev container and an sbx sandbox do the same, or `/codeo:meta` says which facts are unknown there and why.
- [ ] The output states that the record is a snapshot from creation and names the facts most likely to be stale.
- [ ] The public IP address does not appear in the record.
- [ ] `/codeo:meta` works in `home` with no issue and no lock.
- [ ] Tests cover the capture and the display, including a fact the host cannot supply.

### Out of Scope
Refreshing or live-querying the host; using the record in the live-session signal, dossier log lines, session titles or `/codeo:doctor`; public IP or location lookup; container ownership and naming (#199).

### Reference
Related: #199 (container ownership on a shared Docker host), #194 (several engineers at once). Code: `.devcontainer/codeo-container.sh:118`, `.devcontainer/devcontainer.json`.
