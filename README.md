# Power BI Service Discovery

Raccolta di script PowerShell per assessment e discovery **locale** di un tenant Power BI Service. Gli script esportano inventari e metadati in CSV o JSON; non creano, modificano o eliminano report e workspace, né distribuiscono contenuti.

## Oggetti Power BI raccolti

| Oggetto | Che cos'è | Dove viene raccolto |
| --- | --- | --- |
| **Workspace** | Contenitore/collaborazione in cui sono organizzati contenuti Power BI. | [01_workspaces.ps1](./01_workspaces.ps1) |
| **Utenti e gruppi** | Principal (utenti e gruppi) a cui è stato assegnato accesso ai workspace. Lo script `06` non espande i membri dei gruppi Entra ID. | [02_users.ps1](./02_users.ps1), [06_groups.ps1](./06_groups.ps1) |
| **Report** | Contenuto interattivo con pagine e visualizzazioni; in genere usa un modello semantico. | [03_reports.ps1](./03_reports.ps1) |
| **Modello semantico (dataset)** | Modello dati interrogato dai report. Le API e i cmdlet usati in questi script mantengono il termine storico `Dataset`. | [04_datasets.ps1](./04_datasets.ps1) |
| **Datasource** | Informazioni sulla connessione usata da un modello semantico o da un dataflow, ad esempio tipo e dettagli della connessione. Può rivelare nomi di server, database o URL. | [05_datasets_datasources.ps1](./05_datasets_datasources.ps1), [10_dataflows_datasources.ps1](./10_dataflows_datasources.ps1) |
| **App** | Pacchetto di contenuti pubblicato da un workspace e distribuito ai destinatari. È distinta dall'appartenenza al workspace. | [07_apps.ps1](./07_apps.ps1) |
| **Dashboard** | Canvas a pagina singola composto da riquadri (*tiles*); non è la stessa cosa di un report multipagina. | [08_dashboards.ps1](./08_dashboards.ps1) |
| **Dataflow** | Preparazione e trasformazione dei dati con Power Query nel servizio, potenzialmente usata da modelli semantici. | [09_dataflows.ps1](./09_dataflows.ps1) |
| **Activity events** | Eventi di audit/attività del tenant, con informazioni come azione, utente e orario; l'API limita la finestra agli ultimi 28 giorni. | [11_activity_events.ps1](./11_activity_events.ps1) |
| **Global Scan** | Metadati su workspace e artefatti, incluse lineage, datasource e utenti degli artefatti. Non richiede schema o espressioni dei modelli semantici. | [99_GlobalScan.ps1](./99_GlobalScan.ps1) |

## Script e flusso di esecuzione

[00_main_DownloadObjects_Tenant_PBI.ps1](./00_main_DownloadObjects_Tenant_PBI.ps1) è l'orchestratore: apre una sessione interattiva, esegue in sequenza gli script standard `01`–`10` e chiude la sessione anche in caso di errore.

Gli script `11` e `99` sono opzionali:

- `11` divide gli activity events in richieste giornaliere UTC.
- `99` invia i workspace in batch da massimo 100 elementi, controlla lo stato del job asincrono e salva il risultato JSON.

Lo script `11` salva gli eventi di ogni giornata in un file JSON.

Gli script `05_datasets_datasources.ps1`, `06_groups.ps1` e `10_dataflows_datasources.ps1` leggono rispettivamente i risultati di `04`, `02` e `09`. Il main li esegue nell'ordine necessario.

## Versioni PowerShell e moduli

Il main richiede **`MicrosoftPowerBIMgmt` versione 1.3.84 o superiore** e controlla la versione prima di avviarsi.

I cmdlet usati provengono da questi moduli inclusi nel pacchetto `MicrosoftPowerBIMgmt`:

| Modulo | Versione richiesta | Cmdlet usati |
| --- | --- | --- |
| `MicrosoftPowerBIMgmt.Profile` | `>= 1.3.84` | `Connect-PowerBIServiceAccount`, `Disconnect-PowerBIServiceAccount`, `Invoke-PowerBIRestMethod` |
| `MicrosoftPowerBIMgmt.Workspaces` | `>= 1.3.84` | `Get-PowerBIWorkspace` |
| `MicrosoftPowerBIMgmt.Reports` | `>= 1.3.84` | `Get-PowerBIReport` |
| `MicrosoftPowerBIMgmt.Data` | `>= 1.3.84` | `Get-PowerBIDataset`, `Get-PowerBIDatasource` |
| `MicrosoftPowerBIMgmt.Admin` | `>= 1.3.84` | `Get-PowerBIActivityEvent` |

Installazione per l'utente corrente:

```powershell
Install-Module -Name MicrosoftPowerBIMgmt -MinimumVersion 1.3.84 -Scope CurrentUser
```

Aggiornamento del modulo:

```powershell
Update-Module -Name MicrosoftPowerBIMgmt
```

Elenco delle versioni installate:

```powershell
Get-Module -ListAvailable -Name MicrosoftPowerBIMgmt* |
    Sort-Object Name, Version -Descending |
    Select-Object Name, Version
```

Il pacchetto comprende anche altri moduli, ad esempio `MicrosoftPowerBIMgmt.Capacities`, che questi script non usano direttamente.

Ambienti PowerShell: Windows PowerShell 5.1 o PowerShell 7.

Il controllo della versione del modulo viene eseguito dal main. Gli script singoli presuppongono che il modulo sia installato e che la sessione Power BI sia già autenticata.

## Permessi e autenticazione

Il main esegue il login interattivo tramite `Connect-PowerBIServiceAccount`. Gli script singoli richiedono una sessione già autenticata con lo stesso cmdlet.

Le chiamate `Scope Organization` richiedono un amministratore del tenant Power BI; le API amministrative richiedono inoltre i permessi e le impostazioni tenant previsti per ciascun endpoint. Il main supporta il login interattivo di un account. La metadata scan accetta anche l'autenticazione tramite service principal, ma questo repository non configura tale modalità.

## Esecuzione

Raccolta standard (i risultati vengono salvati in `Output` accanto agli script):

```powershell
.\00_main_DownloadObjects_Tenant_PBI.ps1
```

Esecuzione con activity events e scansione globale:

```powershell
.\00_main_DownloadObjects_Tenant_PBI.ps1 -IncludeActivityEvents -IncludeGlobalScan
```

Gli script singoli si eseguono in una sessione autenticata con `Connect-PowerBIServiceAccount` e scrivono in `Output` accanto agli script. La cartella non è configurabile tramite parametri. Gli script `05`, `06` e `10` leggono i risultati rispettivamente dalle cartelle di `04`, `02` e `09`.

## Struttura delle cartelle

La struttura locale è separata dagli script:

```text
Input/                               # riservata a eventuali input locali
└── .gitkeep                         # gli script attuali non richiedono file in questa cartella

Output/                              # mantenuta con .gitkeep; i risultati generati sono ignorati da Git
└── Run_<data-ora>_<id>/             # una cartella nuova per ogni esecuzione del main
    ├── 01_workspaces/
    ├── 02_users/
    ├── 03_reports/
    ├── 04_datasets/
    ├── 05_datasets_datasources/
    ├── 06_groups/
    ├── 07_apps/
    ├── 08_dashboards/
    ├── 09_dataflows/
    ├── 10_dataflows_datasources/
    ├── 11_activity_events/          # se richiesto
    └── 99_GlobalScan/               # se richiesto
```

Il main usa sempre `Output` accanto agli script e crea al suo interno una sottocartella `Run_<data-ora>_<id>` per ogni esecuzione. Gli script singoli scrivono direttamente nelle sottocartelle numerate di `Output`. `Input/` è riservata a eventuali input locali; gli script attuali non leggono file da questa cartella.

Le regole di [.gitignore](./.gitignore) mantengono i placeholder `Input/.gitkeep` e `Output/.gitkeep`, ed escludono gli input locali, i risultati sotto `Output/` e i file di log.

