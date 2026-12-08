# Agentic HOL Platform: architecture

One engine, many industry packs. An event installs the industries its customers come from into one account.

Images of each diagram: `docs/architecture/1-repos.png`, `2-install.png`, `3-app.png` (rendered from the Mermaid below with `npx @mermaid-js/mermaid-cli`).

## 1. Repos and how they publish

```mermaid
flowchart LR
  subgraph Engine["agentic_hol_platform (engine, private)"]
    FW["Framework: Lab Companion app, setup SQL, installer, multi-user, checks, skills"]
    PK["industries/ fs, rt, hc, mf, tc, tv, ps<br/>industry.json, modules, generate/, demo/, core/platform.json"]
    TL["tools: validate_pack.py, publish_industry.py, check_repo.py, rename_platform.py"]
  end
  DATA["agentic_hol_data (private)<br/>banking data files"]
  TL -->|"validate, then publish one pack + framework copy"| R

  subgraph R["Industry repos (private, generated, never hand-edited)"]
    direction TB
    B["agentic_hol_banking"]
    RT["agentic_hol_retail"]
    HC["agentic_hol_healthcare"]
    MF["agentic_hol_manufacturing"]
    TC["agentic_hol_telco"]
    TV["agentic_hol_travel"]
    PS["agentic_hol_public_sector"]
  end
  DATA -.-> B
```

## 2. What an install puts in an account

```mermaid
flowchart TB
  EV["Event or SE<br/>hol_event.py --industries --industry-repo<br/>or provision_account.sh, or INSTALL.sql"] --> CFG

  subgraph ACC["Snowflake account"]
    CFG["AIHOL.LAB.SETUP_CONFIG<br/>INDUSTRIES, INDUSTRY_REPOS"]
    subgraph GIT["AIHOL_SETUP.PUBLIC (Git repositories)"]
      HOL["HOL_REPO (engine)"]
      IND["IND_RT, IND_HC, IND_TV ... (one per pack repo)"]
      DREP["DATA_REPO (banking data)"]
    end
    PS2["LAB.PACK_SOURCE(id)<br/>own repo, else engine"]
    CFG --> PS2
    PS2 --> INST["LAB.INSTALL_INDUSTRIES<br/>one task per pack, side by side"]
    GIT --> INST
    INST --> LABDATA["AIHOL.&lt;pack schema&gt;<br/>tables, AI text, assets,<br/>semantic views, agents, models"]
    INST -->|"after install succeeds"| DEMO["INSTALL_INDUSTRY_DEMO<br/>AIHOL_DEMO.&lt;ID&gt; (read-only)"]
    LC["LAB.LOAD_CONTENT<br/>merges each pack's content"] --> CONT["AIHOL.CONTENT<br/>modules, steps, checks,<br/>industries doc, search"]
    GIT --> LC
    BANK["Banking provisioning<br/>(only when fs is chosen)"] -.-> DREP
  end
```

## 3. What attendees and leaders see

```mermaid
flowchart LR
  U1["Attendee (AIHOL_PARTICIPANT)"] --> APP
  U2["Facilitator (AIHOL_ADMIN)"] --> APP
  subgraph APP["Lab Companion (App Runtime service)"]
    HOME["Home: pick industry, role or use case<br/>persona shows its use cases"]
    MOD["Modules and steps<br/>Check my work, Fast-forward"]
    ARCH["Architecture: shared overview,<br/>then the industry diagram"]
    DM["Data map: lanes, tables, joins"]
    TOUR["/demo: bespoke banking tour,<br/>generic PackTour for the rest"]
  end
  CONT2["AIHOL.CONTENT"] --> HOME
  CONT2 --> MOD
  CONT2 --> ARCH
  CONT2 --> DM
  LABD["Pack schemas"] -->|"checks, run as the user"| MOD
  DEMO2["AIHOL_DEMO.&lt;ID&gt;"] -->|"one read-only SELECT per stop,<br/>LIMIT 500"| TOUR
  MOD --> FF["Fast-forward task<br/>runs the pack's catch-up"]
```

## How the pieces connect

- **Reading packs:** the installer, demo builder, Fast-forwards and content load ask `LAB.PACK_SOURCE` where a pack lives: its own repo when `INDUSTRY_REPOS` lists it, otherwise the engine's `industries/<id>/`.
- **Banking** provisions its data from `DATA_REPO` and its bespoke demo, only when `fs` is among the chosen industries.
- **Demo data** sits in `AIHOL_DEMO.<ID>`, apart from the lab schemas, so a demo rebuild never touches attendee work.
- Build and publish a pack with `docs/BUILD_AN_INDUSTRY.md` sections 6 and 7.
